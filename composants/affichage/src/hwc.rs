//! hwcomposer.halk.so : assemble les fenetres avec le processeur (interface HWC2).
//! Ne recalcule que les zones modifiees. Ce qui n'est pas gere (rotation, coins arrondis)
//! est rendu a SurfaceFlinger, qui le dessine dans la « cible client ».
use crate::{abi::*, kms::{Ecran, Toile}, pixels, scene::{self, Element, Entete, Scene}};
use libc::{c_char, c_int, c_void};
use std::{collections::HashMap, ptr, sync::{mpsc::SyncSender, Arc, Condvar, Mutex, MutexGuard}, time::Instant};

#[repr(C)]
#[derive(Clone, Copy, Debug, Default, PartialEq)]
pub struct Rect { pub gauche: i32, pub haut: i32, pub droite: i32, pub bas: i32 }
#[repr(C)]
#[derive(Clone, Copy, Debug, Default, PartialEq)]
pub struct RectF { pub g: f32, pub h: f32, pub d: f32, pub b: f32 }
#[repr(C)]
#[derive(Clone, Copy)]
pub struct Region { n: usize, r: *const Rect }

impl Rect {
    pub fn vide(&self) -> bool { self.droite <= self.gauche || self.bas <= self.haut }
    pub fn inter(&self, o: &Rect) -> Rect { Rect { gauche: self.gauche.max(o.gauche), haut: self.haut.max(o.haut), droite: self.droite.min(o.droite), bas: self.bas.min(o.bas) } }
    pub fn union(&self, o: &Rect) -> Rect { if self.vide() { *o } else if o.vide() { *self } else { Rect { gauche: self.gauche.min(o.gauche), haut: self.haut.min(o.haut), droite: self.droite.max(o.droite), bas: self.bas.max(o.bas) } } }
    pub fn contient(&self, o: &Rect) -> bool { self.gauche <= o.gauche && self.haut <= o.haut && self.droite >= o.droite && self.bas >= o.bas }
    fn aire(&self) -> i64 { if self.vide() { 0 } else { (self.droite - self.gauche) as i64 * (self.bas - self.haut) as i64 } }
}
/// Fusionne les zones qui se recouvrent et borne leur nombre a 6.
pub fn reduire(l: &mut Vec<Rect>) {
    l.retain(|r| !r.vide());
    loop {
        let mut fusion = None;
        'x: for i in 0..l.len() {
            for j in i + 1..l.len() {
                let u = l[i].union(&l[j]);
                if u.aire() <= l[i].aire() + l[j].aire() || l.len() > 6 { fusion = Some((i, j, u)); break 'x; }
            }
        }
        match fusion { Some((i, j, u)) => { l.swap_remove(j); l[i] = u; } None => break }
    }
}

const CLIENT: i32 = 1;
const DEVICE: i32 = 2;
const UNI: i32 = 3;

struct Carte { base: *const u8, taille: usize, vu: u64 }
/// Image lisible : adresse, pas en octets, dimensions, format.
#[derive(Clone, Copy, PartialEq, Debug)]
pub struct Image { pub base: *const u8, pub pas: usize, pub w: i32, pub h: i32, pub format: i32 }

#[derive(Clone, PartialEq, Debug)]
pub struct Geo { pub cadre: Rect, pub crop: RectF, pub z: u32, pub melange: i32, pub alpha: f32, pub transfo: i32, pub genre: i32, pub couleur: [u8; 4] }
#[derive(Clone)]
struct Couche { /** Image entierement transparente : fenetre qui ne fait que recevoir les clics. */ vide: bool, geo: Geo, image: Option<Image>, barriere: i32, neuf: bool, degats: Vec<Rect>, degats_complets: bool, demande: i32,
    /// Partie entierement opaque de l'image (dans ses propres coordonnees), cherchee une seule fois par image.
    plein: Option<Rect>, a_chercher: bool,
    /// Panneau en verre de l'interface HALK, reconnu a sa marque.
    special: Option<Entete> }
impl Default for Couche {
    fn default() -> Self { Couche { geo: Geo { cadre: Rect::default(), crop: RectF::default(), z: 0, melange: 1, alpha: 1.0, transfo: 0, genre: CLIENT, couleur: [0; 4] }, image: None, barriere: -1, neuf: false, degats: vec![], degats_complets: true, demande: CLIENT, plein: None, a_chercher: true, special: None, vide: false } }
}
#[derive(Default)]
struct Mesures { images: u64, client: u64, ns: u64, pixels: u64, vides: u64, pire: u64, longues: u64 }
pub struct Etat {
    ecran: Option<Sortie>,
    w: i32,
    h: i32,
    /// Ecran des essais ; vide quand il y a un vrai ecran.
    image: Vec<u32>,
    couches: HashMap<u64, Couche>,
    suivant: u64,
    cible: Couche,
    avant: Vec<(u64, Geo)>,
    /// Panneaux qui glissent : la scene suit elle-meme leur arrivee, leur contenu et leur depart.
    glissent: Vec<u64>,
    tout: bool,
    matrice: bool,
    valide: bool,
    cartes: HashMap<u64, Carte>,
    tour: u64,
    mesures: Mesures,
    bande: Vec<u32>,
    #[cfg(test)]
    vues: Vec<Rect>,
}
unsafe impl Send for Etat {}

fn proche(a: f32) -> bool { (a - a.round()).abs() < 0.01 }
impl Etat {
    fn nouveau(ecran: Option<Sortie>, w: i32, h: i32) -> Etat {
        let image = if ecran.is_none() { vec![0xFF00_0000; (w * h) as usize] } else { vec![] };
        Etat { ecran, w, h, image, couches: HashMap::new(), suivant: 1, cible: Couche::default(), avant: vec![], glissent: vec![], tout: true, matrice: false, valide: false, cartes: HashMap::new(), tour: 0, mesures: Mesures::default(), bande: vec![], #[cfg(test)] vues: vec![] }
    }
    unsafe fn image(&mut self, h: *const Poignee) -> Option<Image> {
        let p = Poignee::lire(h)?;
        let bpp = match p.format { RGBA_8888 | RGBX_8888 | BGRA_8888 | 0x22 => 4, RGB_888 => 3, RGB_565 => 2, _ => return None };
        let (id, taille, tour) = (p.numero(), p.taille as usize, self.tour);
        let c = match self.cartes.entry(id) {
            std::collections::hash_map::Entry::Occupied(e) => e.into_mut(),
            std::collections::hash_map::Entry::Vacant(e) => {
                let b = libc::mmap(ptr::null_mut(), taille, libc::PROT_READ, libc::MAP_SHARED, p.fd, 0);
                if b == libc::MAP_FAILED { return None; }
                e.insert(Carte { base: b as *const u8, taille, vu: 0 })
            }
        };
        c.vu = tour;
        Some(Image { base: c.base, pas: p.pas as usize * bpp, w: p.largeur, h: p.hauteur, format: p.format })
    }
    /// Libere les images que plus aucune couche n'utilise depuis 120 affichages.
    fn menage(&mut self) {
        self.tour += 1;
        if self.tour % 60 != 0 { return; }
        let t = self.tour;
        let vus: Vec<*const u8> = self.couches.values().chain([&self.cible]).filter_map(|c| c.image.map(|i| i.base)).collect();
        self.cartes.retain(|_, c| { let garde = c.vu + 120 > t || vus.contains(&c.base); if !garde { unsafe { libc::munmap(c.base as *mut c_void, c.taille) }; } garde });
    }
    fn faisable(&self, c: &Couche) -> bool {
        if self.matrice || c.geo.transfo != 0 { return false; }
        match c.demande { UNI => true, DEVICE | 4 => c.image.is_some(), _ => false }
    }
    fn ordre(&self) -> Vec<u64> {
        let mut l: Vec<u64> = self.couches.keys().copied().collect();
        l.sort_by_key(|i| (self.couches[i].geo.z, *i));
        l
    }
    /// Choisit qui dessine quoi ; rend les couches dont le genre change.
    fn valider(&mut self) -> Vec<(u64, i32)> {
        let l = self.ordre();
        let non: Vec<usize> = (0..l.len()).filter(|i| !self.faisable(&self.couches[&l[*i]])).collect();
        let plage = non.first().map(|a| *a..=*non.last().unwrap());
        let mut ch = vec![];
        for (i, id) in l.iter().enumerate() {
            let c = self.couches.get_mut(id).unwrap();
            // les couches rendues a SurfaceFlinger doivent se suivre
            let g = if plage.as_ref().is_some_and(|p| p.contains(&i)) { CLIENT } else if c.demande == 4 { DEVICE } else { c.demande };
            c.geo.genre = g;
            if g != c.demande { ch.push((*id, g)); }
        }
        self.valide = true;
        ch
    }
    fn zones(&mut self, l: &[u64]) -> Vec<Rect> {
        let ecran = Rect { gauche: 0, haut: 0, droite: self.w, bas: self.h };
        let apres: Vec<(u64, Geo)> = l.iter().map(|i| (*i, self.couches[i].geo.clone())).collect();
        let glissent: Vec<u64> = if self.ecran.is_none() { vec![] } else { l.iter().filter(|i| { let c = &self.couches[i]; c.geo.genre == DEVICE && c.geo.melange == 2 && c.special.is_some() }).copied().collect() };
        let mut z = vec![];
        let ordre = |v: &[(u64, Geo)], o: &[(u64, Geo)]| -> Vec<u64> { v.iter().filter(|x| o.iter().any(|y| y.0 == x.0)).map(|x| x.0).collect() };
        if self.tout || ordre(&self.avant, &apres) != ordre(&apres, &self.avant) { z.push(ecran); } else {
            for (i, g) in &self.avant { if !apres.iter().any(|a| a.0 == *i) && !self.glissent.contains(i) { z.push(g.cadre); } }
            for (i, g) in &apres {
                match self.avant.iter().find(|a| a.0 == *i) {
                    None => if !glissent.contains(i) { z.push(g.cadre) },
                    Some((_, v)) => {
                        let mut v = v.clone();
                        v.z = g.z;
                        if v != *g { z.push(v.cadre); z.push(g.cadre); continue; }
                        let c = &self.couches[i];
                        if g.genre == CLIENT || !c.neuf || glissent.contains(i) && self.glissent.contains(i) { continue; }
                        let echelle = !Self::simple(g);
                        if c.degats_complets || echelle { z.push(g.cadre); } else {
                            let (dx, dy) = (g.cadre.gauche - g.crop.g.round() as i32, g.cadre.haut - g.crop.h.round() as i32);
                            z.extend(c.degats.iter().map(|r| Rect { gauche: r.gauche + dx, haut: r.haut + dy, droite: r.droite + dx, bas: r.bas + dy }.inter(&g.cadre)));
                        }
                    }
                }
            }
            if self.cible.neuf && apres.iter().any(|a| a.1.genre == CLIENT) {
                if self.cible.degats_complets { z.push(ecran); } else { z.extend(self.cible.degats.iter().copied()); }
            }
        }
        for r in &mut z { *r = r.inter(&ecran); }
        reduire(&mut z);
        self.avant = apres;
        self.glissent = glissent;
        self.tout = false;
        z
    }
    pub fn simple(g: &Geo) -> bool {
        proche(g.crop.g) && proche(g.crop.h) && (g.crop.d - g.crop.g - (g.cadre.droite - g.cadre.gauche) as f32).abs() < 0.01 && (g.crop.b - g.crop.h - (g.cadre.bas - g.cadre.haut) as f32).abs() < 0.01
    }
    /// Ce qu'il faut dessiner, du fond vers le dessus, avec la partie opaque a l'ecran ; la cible client prend la place de ses couches.
    #[cfg(test)]
    fn liste(&self, l: &[u64]) -> (Vec<Dessin>, bool) { let (e, c) = self.elements(l); (e.into_iter().map(|x| x.d).collect(), c) }
    fn elements(&self, l: &[u64]) -> (Vec<Element>, bool) {
        let (mut d, mut client) = (vec![], false);
        for i in l {
            let c = &self.couches[i];
            if c.geo.genre == CLIENT {
                if !client {
                    client = true;
                    if let Some(im) = self.cible.image {
                        let r = Rect { gauche: 0, haut: 0, droite: self.w, bas: self.h };
                        d.push(Element { id: 0, d: (Geo { cadre: r, crop: RectF { g: 0.0, h: 0.0, d: self.w as f32, b: self.h as f32 }, z: 0, melange: 2, alpha: 1.0, transfo: 0, genre: DEVICE, couleur: [0; 4] }, Some(im), None), neuf: self.cible.neuf, special: None });
                    }
                }
            } else {
                let g = &c.geo;
                let p = c.plein.filter(|_| g.alpha >= 0.999 && g.melange == 2 && Self::simple(g)).map(|p| {
                    let (dx, dy) = (g.cadre.gauche - g.crop.g.round() as i32, g.cadre.haut - g.crop.h.round() as i32);
                    Rect { gauche: p.gauche + dx, haut: p.haut + dy, droite: p.droite + dx, bas: p.bas + dy }.inter(&g.cadre)
                }).filter(|p| !p.vide());
                d.push(Element { id: *i, d: (g.clone(), c.image, p), neuf: c.neuf, special: c.special.filter(|_| g.genre == DEVICE && g.melange == 2) });
            }
        }
        (d, client)
    }
    fn presenter(&mut self) {
        let t = Instant::now();
        let l = self.ordre();
        for c in self.couches.values_mut().chain([&mut self.cible]) { attendre(&mut c.barriere); }
        for c in self.couches.values_mut() { if c.neuf { c.special = scene::special(&c.image); c.vide = c.special.is_none() && c.geo.melange == 2 && c.image.is_some_and(|i| i.format == RGBA_8888 && i.w as i64 * i.h as i64 >= ASSEZ_GRAND && unsafe { transparente(&i) }); } }
        let l: Vec<u64> = l.into_iter().filter(|i| { let c = &self.couches[i]; !c.special.is_some_and(|s| s.repli) && !(c.vide && c.geo.genre == DEVICE) }).collect();
        let z = self.zones(&l);
        if !z.is_empty() { for c in self.couches.values_mut() {
            // une image qui change a chaque fois n'est pas examinee ; une image que l'on deplace l'est une fois
            if c.neuf { c.plein = None; c.a_chercher = true; } else if c.a_chercher { c.a_chercher = false; c.plein = c.image.filter(|i| c.geo.genre == DEVICE && c.geo.melange == 2 && i.format == RGBA_8888 && i.w as i64 * i.h as i64 >= ASSEZ_GRAND).and_then(|i| unsafe { partie_opaque(&i) }); }
        } }
        #[cfg(test)]
        { self.vues = z.clone(); }
        let (d, client) = self.elements(&l);
        for c in self.couches.values_mut().chain([&mut self.cible]) { c.neuf = false; }
        match &self.ecran {
            // le dessin se fait sur un autre fil, pendant qu'Android prepare l'image suivante
            Some(e) => e.confier(&z, d),
            None => { let d: Vec<Dessin> = d.into_iter().map(|x| x.d).collect(); self.mesures.pixels += unsafe { rendre(self.image.as_mut_ptr(), self.w as usize, false, &z, &d, &mut self.bande) }; }
        }
        let duree = t.elapsed().as_nanos() as u64;
        self.menage();
        let m = &mut self.mesures;
        m.images += 1;
        m.client += client as u64;
        m.vides += z.is_empty() as u64;
        m.ns += duree; m.pire = m.pire.max(duree); m.longues += (duree > 12_000_000) as u64;
        if m.images % 1000 == 0 { trace(&self.resume()); }
    }
    fn resume(&self) -> String {
        let m = &self.mesures;
        let n = m.images.max(1);
        format!("halk-hwc : {} images, {} avec aide de SurfaceFlinger, {} sans changement, {:.2} ms par image, {} pixels par image, {} tampons, {} couches, pire {:.1} ms, {} au-dela de 12 ms, {}", m.images, m.client, m.vides, m.ns as f64 / n as f64 / 1e6, m.pixels / n, self.cartes.len(), self.couches.len(), m.pire as f64 / 1e6, m.longues, self.ecran.as_ref().map_or(String::new(), |e| e.journal()))
    }
}
fn attendre(f: &mut i32) {
    if *f >= 0 {
        let mut p = libc::pollfd { fd: *f, events: libc::POLLIN, revents: 0 };
        unsafe { libc::poll(&mut p, 1, 1000); libc::close(*f); }
        *f = -1;
    }
}

pub type Dessin = (Geo, Option<Image>, Option<Rect>);
const ASSEZ_GRAND: i64 = if cfg!(test) { 1000 } else { 40_000 };
/// Vrai si l'image n'a pas un seul point visible. Une image ordinaire est ecartee des son premier point visible.
unsafe fn transparente(i: &Image) -> bool { (0..i.h as usize).all(|y| std::slice::from_raw_parts(i.base.add(y * i.pas) as *const u32, i.w as usize).chunks(64).all(|c| c.iter().fold(0, |a, p| a | p) == 0)) }
/// Plus grand rectangle opaque autour du centre de l'image. Une image transparente au centre est ecartee aussitot.
unsafe fn partie_opaque(i: &Image) -> Option<Rect> {
    if i.w < 8 || i.h < 8 { return None; }
    let ligne = |y: i32| std::slice::from_raw_parts(i.base.add(y as usize * i.pas) as *const u32, i.w as usize);
    let (cx, cy) = (i.w as usize / 2, i.h / 2);
    let l = ligne(cy);
    if l[cx] >> 24 != 255 { return None; }
    let g = l[..cx].iter().rposition(|p| p >> 24 != 255).map_or(0, |x| x + 1);
    let d = l[cx..].iter().position(|p| p >> 24 != 255).map_or(l.len(), |x| x + cx);
    if (d - g) * 2 < l.len() { return None; }
    let ok = |y: &i32| ligne(*y)[g..d].iter().fold(!0u32, |a, p| a & p) >> 24 == 255;
    let haut = (0..cy).rev().take_while(ok).last().unwrap_or(cy);
    let bas = (cy..i.h).take_while(ok).last().unwrap_or(cy) + 1;
    Some(Rect { gauche: g as i32, haut, droite: d as i32, bas })
}
/// Coupe la zone `r` pour isoler ce qu'une couche opaque recouvre entierement : dessous, rien n'est plus dessine.
fn decouper(r: Rect, pleins: &[Rect], s: &mut Vec<Rect>) {
    if r.vide() { return; }
    let p = pleins.iter().map(|p| p.inter(&r)).filter(|p| p.aire() >= ASSEZ_GRAND / 4 && *p != r).max_by_key(|p| p.aire());
    let Some(p) = p else { s.push(r); return };
    s.push(p);
    decouper(Rect { bas: p.haut, ..r }, pleins, s);
    decouper(Rect { haut: p.bas, ..r }, pleins, s);
    decouper(Rect { haut: p.haut, bas: p.bas, droite: p.gauche, ..r }, pleins, s);
    decouper(Rect { haut: p.haut, bas: p.bas, gauche: p.droite, ..r }, pleins, s);
}
/// Etat a dessiner. Les adresses restent valables : Android ne reprend une image qu'apres l'affichage suivant,
/// et celui-ci attend la fin du dessin en cours ; le dessin d'apres part toujours du dernier etat confie.
struct Travail { zones: Vec<Rect>, l: Vec<Element>, arrivee: i64 }
/// Image dessinee, a afficher, avec son rang dans un mouvement de l'interface ; ou allumage de l'ecran, avec sa reponse.
enum Envoi { Image(Toile, Vec<Rect>, i64, u32, [i64; 5]), Marche(bool, SyncSender<()>) }
unsafe impl Send for Envoi {}
unsafe impl Send for Travail {}
#[derive(Default)]
struct Poste { travail: Option<Travail>, dessin: bool, occupe: bool, marche: Option<bool>, journal: String }
/// Fil qui dessine et envoie les images a l'ecran.
pub struct Sortie { poste: Arc<(Mutex<Poste>, Condvar)>, periode: i64, mm: (i32, i32) }
impl Sortie {
    fn lancer(mut e: Ecran) -> Sortie {
        let s = Sortie { poste: Arc::default(), periode: e.periode, mm: e.mm };
        let q = s.poste.clone();
        let mut peintre = e.peintre(); let (w, h, per) = (e.largeur, e.hauteur, e.periode);
        let (tx, rx) = std::sync::mpsc::sync_channel::<Envoi>(4);
        let cadence = Arc::new(Mutex::new(String::new())); let cadence2 = cadence.clone();
        // fil qui affiche, au rythme de l'ecran
        std::thread::spawn(move || { prioritaire("ecran", 4); let mut n = 0u64; let mut apres: Option<Envoi> = None; while let Some(m) = apres.take().or_else(|| rx.recv().ok()) { match m { Envoi::Image(t, z, a, k, q) => {
            // un mouvement ne part que si sa deuxieme image est prete, ou si elle le sera a coup sur au battement suivant (elle demande au plus deux fois et demie le temps de la premiere) : aucune image n'est perdue, et une machine assez rapide n'attend rien.
            if k == 1 { let (m, dessin) = (maintenant(), q[3] - q[1]); let v = e.prochain_battement(m); let recoit = |d: i64| rx.recv_timeout(std::time::Duration::from_nanos(d.max(0) as u64)).ok();
                apres = recoit(v - per / 16 - m); if apres.is_none() && dessin * 5 / 2 > v - m + per * 4 / 5 { apres = recoit(per); }
                let f = maintenant(); let deux = match &apres { Some(Envoi::Image(_, _, _, 2, r)) => (r[3] - r[1]) / 1000, _ => -1 }; trace(&format!("depart : etat {} us, attente {} us, dessins {} (preparation {}, calcul {}, {} k points) et {deux} us, image 2 attendue {} us", (q[1] - a) / 1000, (m - q[3]) / 1000, dessin / 1000, (q[2] - q[1]) / 1000, q[4] / 1000, z.iter().map(|r| r.aire()).sum::<i64>() / 1000, (f - m) / 1000)); }
            e.envoyer(&t, &z, a, k, &q); n += 1; if n % 50 == 0 { *verrou(&cadence2) = e.cadence(); } } Envoi::Marche(v, r) => { e.alimenter(v); let _ = r.send(()); } } } });
        // fil qui dessine
        std::thread::spawn(move || {
            prioritaire("dessin", 1);
            let (m, c) = &*q;
            let (mut bande, mut n, mut ns, mut pire, mut longues, mut pixels) = (vec![], 0u64, 0u64, 0u64, 0u64, 0u64);
            let essai = propriete(c"hwc.essai.depart") == "1"; let mut rapide = 1; let mut repos: Option<i64> = None; let (mut sc, mut rang, mut arrivee, mut suite) = (Scene::nouvelle(w, h, per), 0u32, 0i64, 0i64);
            loop {
                let mut p = verrou(m);
                p.occupe = false; c.notify_all();
                while p.travail.is_none() && p.marche.is_none() && !sc.anime() {
                    // au repos : le verre du prochain menu est prepare par petits morceaux
                    let t = match (sc.a_preparer(), repos) { (Some(a), Some(b)) => a.min(b), (a, b) => match a.or(b) { Some(t) => t, None => { p = c.wait(p).unwrap_or_else(|e| e.into_inner()); continue } } };
                    let d = t - maintenant();
                    if d > 0 { p = c.wait_timeout(p, std::time::Duration::from_nanos(d as u64)).unwrap_or_else(|e| e.into_inner()).0; continue; }
                    p.dessin = true; drop(p);
                    // les images d'ecran en attente sont aussi remises a jour, pour que la premiere image d'un mouvement soit legere
                    if repos.is_some_and(|r| r <= t) { match peintre.en_retard() { Some(i) => { let o = peintre.toile(i, &[]); unsafe { rendre(o.base, o.pas, o.echange, &o.zones, &sc.liste(), &mut bande) }; peintre.rendre(i); } None => repos = None } } else { sc.preparer(); }
                    p = verrou(m); p.dessin = false; c.notify_all();
                }
                p.occupe = true;
                if let (None, Some(v)) = (&p.travail, p.marche) { drop(p); sc.finir(); let (a, b) = std::sync::mpsc::sync_channel(1); let _ = tx.send(Envoi::Marche(v, a)); let _ = b.recv(); verrou(m).marche = None; continue; }
                drop(p);
                // d'abord une image libre, ensuite l'etat le plus recent : rien n'est lu pendant l'attente
                let t0 = maintenant(); let libre = peintre.prendre();
                if peintre.direct() && sc.anime() { suite = suite.max(maintenant()); dormir(suite); suite += per; }
                let mut p = verrou(m);
                let t = p.travail.take(); p.dessin = true; drop(p);
                let r = if t.as_ref().map_or(sc.anime(), |t| sc.pressant(&t.l)) { 3 } else { 1 }; if r != rapide { rapide = r; prioritaire("dessin", r); }
                let (debut, t1, c1) = (Instant::now(), maintenant(), calcul());
                let mut seul = false; if let Some(t) = t { seul = t.zones.iter().all(|z| z.vide()); let avant = sc.anime(); arrivee = t.arrivee; sc.adopter(t.l, &t.zones); if sc.anime() && !avant { rang = 0; if essai { trace(&format!("depart : {} lignes changees dans les panneaux", sc.refaites)); } } }
                if sc.anime() { sc.avancer(); rang += 1; } else { rang = 0; }
                let mut z = std::mem::take(&mut sc.sales);
                for r in &mut z { *r = r.inter(&Rect { gauche: 0, haut: 0, droite: w, bas: h }); } reduire(&mut z);
                let t2 = maintenant();
                let toile = match libre { Some(i) if !z.is_empty() => Some(peintre.toile(i, &z)), Some(i) => { peintre.rendre(i); None } None => { sc.finir(); sc.sales.clear(); None } };
                if let Some(o) = &toile { pixels += unsafe { rendre(o.base, o.pas, o.echange, &o.zones, &sc.liste(), &mut bande) }; }
                let d = debut.elapsed().as_nanos() as u64;
                if toile.is_some() { n += 1; ns += d; pire = pire.max(d); longues += (d > 12_000_000) as u64; }
                let mut p = verrou(m);
                p.dessin = false;
                if n % 50 == 0 && n > 0 { p.journal = format!("dessin {:.2} ms par image, {} pixels, pire {:.1} ms, {longues} au-dela de 12 ms, {}, {}", ns as f64 / n as f64 / 1e6, pixels / n, pire as f64 / 1e6, verrou(&cadence), sc.journal()); }
                c.notify_all(); drop(p);
                if toile.is_some() { repos = Some(maintenant() + 50_000_000); }
                if let Some(o) = toile { let _ = tx.send(Envoi::Image(o, z, arrivee, if seul && rang == 0 { super::kms::REPONSE } else { rang }, [t0, t1, t2, maintenant(), calcul() - c1])); }
            }
        });
        s
    }
    /// Attend que tout ce qui est confie soit dessine (pas forcement affiche).
    fn dessine(&self) { let (m, c) = &*self.poste; let mut p = verrou(m); while p.travail.is_some() || p.dessin { p = c.wait(p).unwrap_or_else(|e| e.into_inner()); } }
    /// Au retour, plus aucun dessin ne lit les images de l'etat precedent.
    fn confier(&self, zones: &[Rect], mut l: Vec<Element>) {
        let (m, c) = &*self.poste; let mut p = verrou(m);
        while p.dessin { p = c.wait(p).unwrap_or_else(|e| e.into_inner()); }
        let mut z = zones.to_vec();
        if let Some(t) = p.travail.take() { z.extend(t.zones); reduire(&mut z); for x in &mut l { x.neuf |= t.l.iter().any(|y| y.id == x.id && y.neuf); } }
        p.travail = Some(Travail { zones: z, l, arrivee: maintenant() }); c.notify_all();
    }
    /// Allume ou eteint l'ecran, une fois tout le reste fini.
    fn alimenter(&self, marche: bool) { self.dessine(); let (m, c) = &*self.poste; let mut p = verrou(m); p.marche = Some(marche); c.notify_all(); while p.marche.is_some() || p.occupe { p = c.wait(p).unwrap_or_else(|e| e.into_inner()); } }
    fn journal(&self) -> String { verrou(&self.poste.0).journal.clone() }
}
/// Temps de calcul de ce fil.
fn calcul() -> i64 { let mut n = libc::timespec { tv_sec: 0, tv_nsec: 0 }; unsafe { libc::clock_gettime(libc::CLOCK_THREAD_CPUTIME_ID, &mut n) }; n.tv_sec as i64 * 1_000_000_000 + n.tv_nsec as i64 }
pub fn maintenant() -> i64 { let mut n = libc::timespec { tv_sec: 0, tv_nsec: 0 }; unsafe { libc::clock_gettime(libc::CLOCK_MONOTONIC, &mut n) }; n.tv_sec as i64 * 1_000_000_000 + n.tv_nsec as i64 }
pub fn dormir(t: i64) { let a = libc::timespec { tv_sec: (t / 1_000_000_000) as _, tv_nsec: (t % 1_000_000_000) as _ }; while unsafe { libc::clock_nanosleep(libc::CLOCK_MONOTONIC, libc::TIMER_ABSTIME, &a, ptr::null_mut()) } == libc::EINTR {} }
pub fn verrou<T>(m: &Mutex<T>) -> MutexGuard<'_, T> { m.lock().unwrap_or_else(|e| e.into_inner()) }
/// Jamais retarde par un calcul ordinaire. Android assemble au rang 2 : le battement et l'envoi, tres courts, passent avant (4) ; le dessin passe apres (1), sauf pendant un mouvement de l'interface (3).
fn prioritaire(quoi: &str, rang: i32) { unsafe { let p = libc::sched_param { sched_priority: rang }; if libc::sched_setscheduler(0, libc::SCHED_FIFO, &p) != 0 { trace(&format!("{quoi} : priorite refusee")); } } }
/// Dessine les zones dans l'image `base`. Ce qui est opaque est copie tel quel ; le reste est assemble par bandes
/// qui tiennent dans le cache du processeur, puis ecrit une seule fois : l'image de l'ecran n'est jamais relue.
pub unsafe fn rendre(base: *mut u32, pas: usize, echange: bool, zones: &[Rect], d: &[Dessin], bande: &mut Vec<u32>) -> u64 {
    let pleins: Vec<Rect> = d.iter().filter_map(|x| x.2).collect();
    let (mut m, mut n) = (vec![], 0);
    for r in zones { decouper(*r, &pleins, &mut m); }
    for r in m.iter().filter(|r| !r.vide()) {
        n += r.aire() as u64;
        let l = (r.droite - r.gauche) as usize;
        let ecrit = |y: i32, s: &[u32]| pixels::vers_ecran(std::slice::from_raw_parts_mut(base.add(y as usize * pas + r.gauche as usize), l), s, echange);
        let utiles: Vec<Dessin> = d.iter().filter(|x| !x.0.cadre.inter(r).vide()).cloned().collect();
        if let Some((g, Some(i), p)) = utiles.last() {
            let (sx, sy) = (g.crop.g.round() as i32 + r.gauche - g.cadre.gauche, g.crop.h.round() as i32 - g.cadre.haut);
            if g.genre != UNI && p.is_some_and(|p| p.contient(r)) && i.format == RGBA_8888 && sx >= 0 && sx + l as i32 <= i.w && sy + r.haut >= 0 && sy + r.bas <= i.h {
                for y in r.haut..r.bas { ecrit(y, std::slice::from_raw_parts((i.base.add((sy + y) as usize * i.pas) as *const u32).add(sx as usize), l)); }
                continue;
            }
        }
        let pas_y = if utiles.iter().all(|x| x.0.genre == UNI || Etat::simple(&x.0)) { (4096 / l as i32).clamp(1, 16) } else { 64 };
        bande.resize(bande.len().max(l * pas_y as usize), 0);
        let mut y = r.haut;
        while y < r.bas {
            let z = Rect { haut: y, bas: (y + pas_y).min(r.bas), ..*r };
            composer(bande, l as i32, (r.gauche, y), &z, &utiles);
            for k in z.haut..z.bas { ecrit(k, &bande[(k - y) as usize * l..][..l]); }
            y = z.bas;
        }
    }
    n
}
/// Dessine les couches `d` (du fond vers le dessus) dans la zone `z`.
pub fn composer(dst: &mut [u32], w: i32, (ox, oy): (i32, i32), z: &Rect, d: &[Dessin]) {
    let opaque = |g: &Geo, i: &Option<Image>| g.alpha >= 0.999 && (g.genre != UNI || g.couleur[3] == 255) && (g.genre == UNI || g.melange == 1 || i.is_some_and(|i| matches!(i.format, RGBX_8888 | RGB_565 | RGB_888)));
    let couvre = |p: &Option<Rect>| p.is_some_and(|p| p.contient(z));
    let fond = d.iter().rposition(|(g, i, p)| couvre(p) || g.cadre.contient(z) && opaque(g, i));
    if fond.is_none() { for y in z.haut..z.bas { let o = ((y - oy) * w + z.gauche - ox) as usize; dst[o..o + (z.droite - z.gauche) as usize].fill(0xFF00_0000); } }
    let mut tmp = vec![0u32; (z.droite - z.gauche).max(0) as usize];
    for (g, im, p) in &d[fond.unwrap_or(0)..] {
        let c = g.cadre.inter(z);
        if c.vide() { continue; }
        let n = (c.droite - c.gauche) as usize;
        let pa = (g.alpha.clamp(0.0, 1.0) * 255.0).round() as u32;
        let op = opaque(g, im) || couvre(p);
        if g.genre == UNI {
            let [r, v, b, a] = g.couleur.map(u32::from);
            let mut p = [r | v << 8 | b << 16 | a << 24];
            pixels::premultiplie(&mut p);
            tmp[..n].fill(p[0]);
            for y in c.haut..c.bas {
                let o = ((y - oy) * w + c.gauche - ox) as usize;
                if op { dst[o..o + n].fill(p[0]); } else { pixels::melange(&mut dst[o..o + n], &tmp[..n], pa); }
            }
            continue;
        }
        let Some(im) = im else { continue };
        let simple = Etat::simple(g);
        // bornes : la source ne doit jamais etre lue hors du tampon
        let (sx, sy) = (g.crop.g.round() as i32 + c.gauche - g.cadre.gauche, g.crop.h.round() as i32 - g.cadre.haut);
        let direct = simple && sx >= 0 && sx + n as i32 <= im.w && sy + c.haut >= 0 && sy + c.bas <= im.h;
        let (fx, fy) = ((g.crop.d - g.crop.g) / (g.cadre.droite - g.cadre.gauche) as f32, (g.crop.b - g.crop.h) / (g.cadre.bas - g.cadre.haut) as f32);
        let (mut la, mut lb, mut colonnes) = ((-1, vec![]), (-1, vec![]), Vec::<(u32, u32)>::new());
        for y in c.haut..c.bas {
            let o = ((y - oy) * w + c.gauche - ox) as usize;
            let ligne = &mut dst[o..o + n];
            unsafe {
                if direct {
                    let s = im.base.add((sy + y) as usize * im.pas);
                    let quad = matches!(im.format, RGBA_8888 | RGBX_8888 | 0x22);
                    if quad && op {
                        ptr::copy_nonoverlapping((s as *const u32).add(sx as usize), ligne.as_mut_ptr(), n);
                        continue;
                    }
                    if im.format == RGBA_8888 && g.melange == 2 {
                        pixels::melange(ligne, std::slice::from_raw_parts((s as *const u32).add(sx as usize), n), pa);
                        continue;
                    }
                    for (x, t) in tmp[..n].iter_mut().enumerate() { *t = pixels::pixel(s, sx as usize + x, im.format); }
                } else {
                    // mise a l'echelle bilineaire
                    let v = (g.crop.h + (y - g.cadre.haut) as f32 * fy + fy * 0.5 - 0.5).clamp(0.0, (im.h - 1) as f32);
                    let (y0, vy) = (v as i32, ((v - v.floor()) * 256.0) as u32);
                    let y1 = (y0 + 1).min(im.h - 1);
                    if colonnes.is_empty() {
                        colonnes.extend((0..n as i32).map(|x| {
                            let u = (g.crop.g + (c.gauche - g.cadre.gauche + x) as f32 * fx + fx * 0.5 - 0.5).clamp(0.0, (im.w - 1) as f32);
                            (u as u32, ((u - u.floor()) * 256.0) as u32)
                        }));
                    }
                    // chaque ligne source n'est interpolee qu'une fois
                    let etirer = |l: &mut (i32, Vec<u32>), ys: i32| {
                        if l.0 == ys { return; }
                        let s = im.base.add(ys as usize * im.pas);
                        l.0 = ys;
                        l.1.clear();
                        l.1.extend(colonnes.iter().map(|&(x0, ux)| {
                            let p = pixels::pixel(s, x0 as usize, im.format);
                            if ux == 0 { p } else { pixels::entre(p, pixels::pixel(s, (x0 as usize + 1).min(im.w as usize - 1), im.format), ux) }
                        }));
                    };
                    if lb.0 == y0 { std::mem::swap(&mut la, &mut lb); }
                    etirer(&mut la, y0);
                    if vy > 0 { etirer(&mut lb, y1); pixels::entre_lignes(&mut tmp[..n], &la.1, &lb.1, vy); } else { tmp[..n].copy_from_slice(&la.1); }
                }
            }
            if g.melange == 1 { for t in &mut tmp[..n] { *t |= 0xFF00_0000; } }
            if g.melange == 3 { pixels::premultiplie(&mut tmp[..n]); }
            if op { ligne.copy_from_slice(&tmp[..n]); } else { pixels::melange(ligne, &tmp[..n], pa); }
        }
    }
}

// ---------------------------------------------------------------- interface C
type D = *mut Hwc;
#[repr(C)]
pub struct Hwc {
    commun: Appareil,
    capacites: unsafe extern "C" fn(D, *mut u32, *mut i32),
    fonction: unsafe extern "C" fn(D, i32) -> *const c_void,
}
#[derive(Default, Clone, Copy)]
struct Rappel { donnee: usize, f: usize }
#[derive(Default)]
struct Sync { actif: bool, rappel: Rappel, periode: i64 }
static ETAT: Mutex<Option<Etat>> = Mutex::new(None);
static SYNC: Mutex<Sync> = Mutex::new(Sync { actif: false, rappel: Rappel { donnee: 0, f: 0 }, periode: 16_666_666 });
static REVEIL: Condvar = Condvar::new();

fn etat() -> MutexGuard<'static, Option<Etat>> { ETAT.lock().unwrap_or_else(|e| e.into_inner()) }
const BON: i32 = 0;
const MAUVAIS_ECRAN: i32 = 2;
const MAUVAISE_COUCHE: i32 = 3;
fn avec(d: u64, f: impl FnOnce(&mut Etat) -> i32) -> i32 { if d != 0 { return MAUVAIS_ECRAN; } match etat().as_mut() { Some(e) => f(e), None => MAUVAIS_ECRAN } }
fn couche(d: u64, l: u64, f: impl FnOnce(&mut Couche)) -> i32 { avec(d, |e| { e.valide = false; match e.couches.get_mut(&l) { Some(c) => { f(c); BON } None => MAUVAISE_COUCHE } }) }

fn metronome() {
    prioritaire("battement", 4);
    let mut t = 0i64;
    loop {
        let (r, per) = { let mut s = SYNC.lock().unwrap_or_else(|e| e.into_inner()); while !s.actif || s.rappel.f == 0 { s = REVEIL.wait(s).unwrap_or_else(|e| e.into_inner()); t = 0; } (s.rappel, s.periode) };
        unsafe {
            let mut n = libc::timespec { tv_sec: 0, tv_nsec: 0 };
            libc::clock_gettime(libc::CLOCK_MONOTONIC, &mut n);
            let m = n.tv_sec as i64 * 1_000_000_000 + n.tv_nsec as i64;
            t = if t + per > m { t + per } else { m - m % per + per };
            let a = libc::timespec { tv_sec: (t / 1_000_000_000) as _, tv_nsec: (t % 1_000_000_000) as _ };
            while libc::clock_nanosleep(libc::CLOCK_MONOTONIC, libc::TIMER_ABSTIME, &a, ptr::null_mut()) == libc::EINTR {}
            let f: unsafe extern "C" fn(*mut c_void, u64, i64) = std::mem::transmute(r.f);
            if SYNC.lock().unwrap_or_else(|e| e.into_inner()).actif { f(r.donnee as *mut c_void, 0, t); }
        }
    }
}
unsafe extern "C" fn capacites(_: D, n: *mut u32, l: *mut i32) {
    // SKIP_VALIDATE : Android peut demander l'affichage directement ; un seul aller-retour par image au lieu de deux
    if !l.is_null() && *n >= 1 { *l = 4; }
    *n = 1;
}

unsafe extern "C" fn accepter(_: D, d: u64) -> i32 { avec(d, |e| if e.valide { for c in e.couches.values_mut() { c.demande = c.geo.genre; } BON } else { 7 }) }
unsafe extern "C" fn creer_couche(_: D, d: u64, o: *mut u64) -> i32 { avec(d, |e| { let i = e.suivant; e.suivant += 1; e.couches.insert(i, Couche::default()); e.valide = false; *o = i; BON }) }
unsafe extern "C" fn detruire_couche(_: D, d: u64, l: u64) -> i32 { avec(d, |e| { e.valide = false; match e.couches.remove(&l) { Some(mut c) => { attendre(&mut c.barriere); BON } None => MAUVAISE_COUCHE } }) }
unsafe extern "C" fn virtuel(_: D, _w: u32, _h: u32, _f: *mut i32, _o: *mut u64) -> i32 { 6 }
unsafe extern "C" fn refus_ecran(_: D, _d: u64) -> i32 { MAUVAIS_ECRAN }
unsafe extern "C" fn journal(_: D, n: *mut u32, t: *mut c_char) {
    let s = etat().as_ref().map(|e| e.resume()).unwrap_or_default() + "\n";
    if t.is_null() { *n = s.len() as u32 + 64; } else { let k = s.len().min(*n as usize); ptr::copy_nonoverlapping(s.as_ptr(), t as *mut u8, k); *n = k as u32; }
}
unsafe extern "C" fn config_active(_: D, d: u64, o: *mut u32) -> i32 { avec(d, |_| { *o = 0; BON }) }
unsafe extern "C" fn changements(_: D, d: u64, n: *mut u32, l: *mut u64, g: *mut i32) -> i32 {
    avec(d, |e| {
        if !e.valide { return 7; }
        let ch: Vec<_> = e.ordre().into_iter().filter(|i| e.couches[i].geo.genre != e.couches[i].demande).collect();
        if l.is_null() || g.is_null() { *n = ch.len() as u32; return BON; }
        let k = ch.len().min(*n as usize);
        for (j, i) in ch.iter().take(k).enumerate() { *l.add(j) = *i; *g.add(j) = e.couches[i].geo.genre; }
        *n = k as u32;
        BON
    })
}
unsafe extern "C" fn cible_possible(_: D, d: u64, w: u32, h: u32, f: i32, _ds: i32) -> i32 { avec(d, |e| if w as i32 == e.w && h as i32 == e.h && matches!(f, RGBA_8888 | RGBX_8888 | BGRA_8888 | RGB_565) { BON } else { 8 }) }
unsafe extern "C" fn modes_couleur(_: D, d: u64, n: *mut u32, l: *mut i32) -> i32 { avec(d, |_| { if !l.is_null() && *n > 0 { *l = 0; } *n = 1; BON }) }
unsafe extern "C" fn attribut(_: D, d: u64, c: u32, a: i32, o: *mut i32) -> i32 {
    avec(d, |e| {
        if c != 0 { return 1; }
        let dpi = |px: i32, mm: i32| if mm > 0 { (px as i64 * 25400 / mm as i64) as i32 } else { -1 };
        let mm = e.ecran.as_ref().map_or((0, 0), |s| s.mm);
        *o = match a { 1 => e.w, 2 => e.h, 3 => e.ecran.as_ref().map_or(16_666_666, |s| s.periode) as i32, 4 => dpi(e.w, mm.0), 5 => dpi(e.h, mm.1), 7 => 0, _ => { *o = -1; return 4; } };
        BON
    })
}
unsafe extern "C" fn configs(_: D, d: u64, n: *mut u32, l: *mut u32) -> i32 { avec(d, |_| { if !l.is_null() && *n > 0 { *l = 0; } *n = 1; BON }) }
unsafe extern "C" fn nom(_: D, d: u64, n: *mut u32, t: *mut c_char) -> i32 { avec(d, |_| { let s = b"HALK"; if !t.is_null() { ptr::copy_nonoverlapping(s.as_ptr(), t as *mut u8, s.len().min(*n as usize)); } *n = s.len() as u32; BON }) }
unsafe extern "C" fn demandes(_: D, d: u64, r: *mut i32, n: *mut u32, _l: *mut u64, _q: *mut i32) -> i32 { avec(d, |_| { *r = 0; *n = 0; BON }) }
unsafe extern "C" fn genre_ecran(_: D, d: u64, o: *mut i32) -> i32 { avec(d, |_| { *o = 1; BON }) }
unsafe extern "C" fn somnolence(_: D, d: u64, o: *mut i32) -> i32 { avec(d, |_| { *o = 0; BON }) }
unsafe extern "C" fn hdr(_: D, d: u64, n: *mut u32, _t: *mut i32, a: *mut f32, b: *mut f32, c: *mut f32) -> i32 { avec(d, |_| { *n = 0; for p in [a, b, c] { if !p.is_null() { *p = 0.0; } } BON }) }
unsafe extern "C" fn max_virtuels(_: D) -> u32 { 0 }
unsafe extern "C" fn liberations(_: D, d: u64, n: *mut u32, _l: *mut u64, _f: *mut i32) -> i32 { avec(d, |_| { *n = 0; BON }) }
unsafe extern "C" fn presenter(_: D, d: u64, f: *mut i32) -> i32 { avec(d, |e| { *f = -1; if !e.valide && !e.valider().is_empty() { e.valide = false; return 7; } e.presenter(); BON }) }
unsafe extern "C" fn rappels(_: D, q: i32, donnee: *mut c_void, f: *const c_void) -> i32 {
    match q {
        1 => if !f.is_null() && etat().is_some() { let g: unsafe extern "C" fn(*mut c_void, u64, i32) = std::mem::transmute(f); g(donnee, 0, 1); },
        3 => { SYNC.lock().unwrap_or_else(|e| e.into_inner()).rappel = Rappel { donnee: donnee as usize, f: f as usize }; REVEIL.notify_all(); }
        2 => {}
        _ => return 4,
    }
    BON
}
unsafe extern "C" fn choisir_config(_: D, d: u64, c: u32) -> i32 { avec(d, |_| if c == 0 { BON } else { 1 }) }
unsafe fn poser(e: &mut Etat, h: *const Poignee) -> Option<Image> { if h.is_null() { None } else { e.image(h) } }
unsafe fn region(r: Region) -> (Vec<Rect>, bool) { if r.n == 0 || r.r.is_null() { (vec![], true) } else { (std::slice::from_raw_parts(r.r, r.n).to_vec(), false) } }
unsafe extern "C" fn cible(_: D, d: u64, h: *const Poignee, f: i32, _ds: i32, r: Region) -> i32 {
    avec(d, |e| { let i = poser(e, h); attendre(&mut e.cible.barriere); e.cible.image = i; e.cible.barriere = f; e.cible.neuf = true; (e.cible.degats, e.cible.degats_complets) = region(r); if i.is_none() && !h.is_null() { 4 } else { BON } })
}
unsafe extern "C" fn mode_couleur(_: D, d: u64, _m: i32) -> i32 { avec(d, |_| BON) }
unsafe extern "C" fn matrice(_: D, d: u64, _m: *const f32, q: i32) -> i32 { avec(d, |e| { let m = q != 0; if m != e.matrice { e.matrice = m; e.tout = true; e.valide = false; } BON }) }
unsafe extern "C" fn curseur(_: D, d: u64, l: u64, x: i32, y: i32) -> i32 { couche(d, l, |c| { let r = c.geo.cadre; c.geo.cadre = Rect { gauche: x, haut: y, droite: x + r.droite - r.gauche, bas: y + r.bas - r.haut }; }) }
unsafe extern "C" fn c_melange(_: D, d: u64, l: u64, m: i32) -> i32 { couche(d, l, |c| c.geo.melange = m) }
unsafe extern "C" fn c_tampon(_: D, d: u64, l: u64, h: *const Poignee, f: i32) -> i32 {
    avec(d, |e| { let i = poser(e, h); e.valide = false; match e.couches.get_mut(&l) { Some(c) => { attendre(&mut c.barriere); c.image = i; c.barriere = f; c.neuf = true; BON } None => { let mut f = f; attendre(&mut f); MAUVAISE_COUCHE } } })
}
#[repr(C)]
pub struct Couleur { r: u8, v: u8, b: u8, a: u8 }
unsafe extern "C" fn c_couleur(_: D, d: u64, l: u64, c: Couleur) -> i32 { couche(d, l, |k| k.geo.couleur = [c.r, c.v, c.b, c.a]) }
unsafe extern "C" fn c_genre(_: D, d: u64, l: u64, g: i32) -> i32 { couche(d, l, |c| c.demande = g) }
unsafe extern "C" fn c_espace(_: D, d: u64, l: u64, _s: i32) -> i32 { couche(d, l, |_| ()) }
unsafe extern "C" fn c_cadre(_: D, d: u64, l: u64, r: Rect) -> i32 { couche(d, l, |c| c.geo.cadre = r) }
unsafe extern "C" fn c_alpha(_: D, d: u64, l: u64, a: f32) -> i32 { couche(d, l, |c| c.geo.alpha = a) }
unsafe extern "C" fn c_flux(_: D, _d: u64, _l: u64, _s: *const c_void) -> i32 { 8 }
unsafe extern "C" fn c_crop(_: D, d: u64, l: u64, r: RectF) -> i32 { couche(d, l, |c| c.geo.crop = r) }
unsafe extern "C" fn c_degats(_: D, d: u64, l: u64, r: Region) -> i32 { let (v, t) = region(r); couche(d, l, |c| { c.degats = v; c.degats_complets = t; }) }
unsafe extern "C" fn c_transfo(_: D, d: u64, l: u64, t: i32) -> i32 { couche(d, l, |c| c.geo.transfo = t) }
unsafe extern "C" fn c_visible(_: D, d: u64, l: u64, _r: Region) -> i32 { couche(d, l, |_| ()) }
unsafe extern "C" fn c_z(_: D, d: u64, l: u64, z: u32) -> i32 { couche(d, l, |c| c.geo.z = z) }
unsafe extern "C" fn sortie(_: D, _d: u64, _h: *const Poignee, f: i32) -> i32 { let mut f = f; attendre(&mut f); 8 }
unsafe extern "C" fn alimentation(_: D, d: u64, m: i32) -> i32 { avec(d, |e| { if !(0..=3).contains(&m) { return 4; } if m == 1 || m == 3 { return 8; } if let Some(s) = &e.ecran { s.alimenter(m == 2); } e.tout = true; BON }) }
unsafe extern "C" fn synchro(_: D, d: u64, a: i32) -> i32 { if d != 0 { return MAUVAIS_ECRAN; } SYNC.lock().unwrap_or_else(|e| e.into_inner()).actif = a == 1; REVEIL.notify_all(); BON }
unsafe extern "C" fn valider(_: D, d: u64, n: *mut u32, r: *mut u32) -> i32 { avec(d, |e| { let c = e.valider(); *n = c.len() as u32; *r = 0; if c.is_empty() { BON } else { 5 } }) }

unsafe extern "C" fn fonction(_: D, i: i32) -> *const c_void {
    match i {
        1 => accepter as *const c_void, 2 => creer_couche as _, 3 => virtuel as _, 4 => detruire_couche as _, 5 => refus_ecran as _, 6 => journal as _, 7 => config_active as _, 8 => changements as _, 9 => cible_possible as _,
        10 => modes_couleur as _, 11 => attribut as _, 12 => configs as _, 13 => nom as _, 14 => demandes as _, 15 => genre_ecran as _, 16 => somnolence as _, 17 => hdr as _, 18 => max_virtuels as _, 19 => liberations as _,
        20 => presenter as _, 21 => rappels as _, 22 => choisir_config as _, 23 => cible as _, 24 => mode_couleur as _, 25 => matrice as _, 26 => curseur as _, 27 => c_melange as _, 28 => c_tampon as _, 29 => c_couleur as _,
        30 => c_genre as _, 31 => c_espace as _, 32 => c_cadre as _, 33 => c_alpha as _, 34 => c_flux as _, 35 => c_crop as _, 36 => c_degats as _, 37 => c_transfo as _, 38 => c_visible as _, 39 => c_z as _,
        40 => sortie as _, 41 => alimentation as _, 42 => synchro as _, 43 => valider as _,
        _ => ptr::null(),
    }
}
/// Tire le secret de ce demarrage et le donne a l'interface HALK par une propriete que SELinux reserve aux applications du systeme.
unsafe fn secret() {
    let mut j = [0u32; 3]; if libc::getrandom(j.as_mut_ptr() as *mut c_void, 12, 0) != 12 { trace("halk-hwc : pas de secret, verre desactive"); return; }
    #[cfg(target_os = "android")]
    { let t = std::ffi::CString::new(format!("{:08x}{:08x}{:08x}", j[0], j[1], j[2])).unwrap(); if libc::__system_property_set(c"vendor.halk.jeton".as_ptr(), t.as_ptr()) != 0 { trace("halk-hwc : secret refuse, verre desactive"); return; } }
    let _ = scene::JETON.set(j);
}
unsafe extern "C" fn fermer(a: *mut Appareil) -> c_int { drop(Box::from_raw(a as D)); 0 }
unsafe extern "C" fn ouvrir(m: *const Module, n: *const c_char, o: *mut *mut Appareil) -> c_int {
    if libc::strcmp(n, c"composer".as_ptr()) != 0 { return -libc::EINVAL; }
    let mut g = etat();
    if g.is_none() {
        // simpledrm peut ceder sa place au vrai pilote pendant le demarrage
        let e = (0..50).find_map(|i| { if i > 0 { std::thread::sleep(std::time::Duration::from_millis(200)); } Ecran::ouvrir() });
        let Some(e) = e else { trace("halk-hwc : aucun ecran utilisable"); return -libc::ENODEV };
        SYNC.lock().unwrap_or_else(|e| e.into_inner()).periode = e.periode;
        let (w, h) = (e.largeur, e.hauteur);
        secret();
        *g = Some(Etat::nouveau(Some(Sortie::lancer(e)), w, h));
        std::thread::spawn(metronome);
    }
    *o = Box::into_raw(Box::new(Hwc { commun: Appareil { tag: HARDWARE_DEVICE_TAG, version: 0x0200_0000, module: m, reserved: [0; 12], close: fermer }, capacites, fonction })) as *mut Appareil;
    0
}
static METHODES: Methodes = Methodes { open: ouvrir };
#[cfg_attr(feature = "hwc", export_name = "HMI")]
pub static mut MODULE_HWC: Module = Module { tag: HARDWARE_MODULE_TAG, module_api_version: 0x0200, hal_api_version: 0, id: c"hwcomposer".as_ptr(), name: c"HALK hwc".as_ptr(), author: c"HALK".as_ptr(), methods: &METHODES, dso: ptr::null_mut(), reserved: [0; 25] };

#[cfg(test)]
mod tests {
    use super::*;
    fn alea(g: &mut u64) -> u32 { *g ^= *g << 13; *g ^= *g >> 7; *g ^= *g << 17; (*g >> 20) as u32 }
    fn cree(e: &mut Etat, z: u32, r: Rect, px: &[u32], w: i32, h: i32, melange: i32) -> u64 {
        let i = e.suivant; e.suivant += 1;
        let mut c = Couche { image: Some(Image { base: px.as_ptr() as *const u8, pas: w as usize * 4, w, h, format: RGBA_8888 }), neuf: true, demande: DEVICE, ..Default::default() };
        c.geo.cadre = r; c.geo.z = z; c.geo.melange = melange;
        c.geo.crop = RectF { g: 0.0, h: 0.0, d: (r.droite - r.gauche) as f32, b: (r.bas - r.haut) as f32 };
        e.couches.insert(i, c); i
    }
    fn r(g: i32, h: i32, d: i32, b: i32) -> Rect { Rect { gauche: g, haut: h, droite: d, bas: b } }
    /// La fenetre vide qui recoit les clics pendant qu'un panneau est ouvert ne fait rien redessiner.
    #[test]
    fn fenetre_vide_gratuite() {
        let (w, h) = (300, 200); let fond = vec![0xFF10_2030u32; (w * h) as usize]; let mut v = vec![0u32; (w * h) as usize]; let mut e = Etat::nouveau(None, w, h); cree(&mut e, 0, r(0, 0, w, h), &fond, w, h, 1); e.valider(); e.presenter(); let avant = e.image.clone();
        let i = cree(&mut e, 5, r(0, 0, w, h), &v, w, h, 2); e.valider(); e.presenter(); assert!(e.vues.is_empty()); assert!(avant == e.image);
        v[4000] = 0xFFFF_FFFF; e.couches.get_mut(&i).unwrap().neuf = true; e.valider(); e.presenter(); assert_eq!(e.image[4000], 0xFFFF_FFFF);
    }
    /// Mouvements au hasard : le calcul partiel doit donner la meme image que le calcul complet.
    #[test]
    fn partiel_egal_complet() {
        let mut g = 0xABCD_EF12_3456_7891u64;
        let (w, h) = (160, 100);
        let fond: Vec<u32> = (0..w * h).map(|_| alea(&mut g) | 0xFF00_0000).collect();
        let mut fen: Vec<Vec<u32>> = (0..4).map(|_| (0..64 * 48).map(|_| { let a = alea(&mut g) >> 24; a << 24 | (a / 2) << 8 | a / 3 }).collect()).collect();
        for f in &mut fen[..3] { for y in 3..45 { for x in 5..60 { f[y * 64 + x] |= 0xFF00_0000; } } }
        let mut coupes = 0;
        let mut deux = [vec![0u32; (w * h) as usize], vec![0u32; (w * h) as usize]]; let mut retard = [vec![r(0, 0, w, h)], vec![r(0, 0, w, h)]];
        let mut e = Etat::nouveau(None, w, h);
        cree(&mut e, 0, r(0, 0, w, h), &fond, w, h, 1);
        let ids: Vec<u64> = (0..4).map(|k| cree(&mut e, k as u32 + 1, r(k * 20, k * 10, k * 20 + 64, k * 10 + 48), &fen[k as usize], 64, 48, 2)).collect();
        for tour in 0..4000 {
            let k = (alea(&mut g) % 4) as usize;
            match alea(&mut g) % 40 { 39 if tour > 500 => { fen[k].fill(0); let c = e.couches.get_mut(&ids[k]).unwrap(); c.neuf = true; c.degats_complets = true; } q => match q % 6 {
                0 => { let (x, y) = ((alea(&mut g) % 200) as i32 - 40, (alea(&mut g) % 140) as i32 - 30); e.couches.get_mut(&ids[k]).unwrap().geo.cadre = r(x, y, x + 64, y + 48); }
                1 => { let (x, y) = ((alea(&mut g) % 60) as usize, (alea(&mut g) % 44) as usize); for j in y..y + 4 { for i in x..x + 4 { fen[k][j * 64 + i] = 0xFF00_00FF; } } let c = e.couches.get_mut(&ids[k]).unwrap(); c.neuf = true; c.degats_complets = false; c.degats = vec![r(x as i32, y as i32, x as i32 + 4, y as i32 + 4)]; }
                2 => e.couches.get_mut(&ids[k]).unwrap().geo.alpha = (alea(&mut g) % 100) as f32 / 99.0,
                3 => e.couches.get_mut(&ids[k]).unwrap().geo.z = alea(&mut g) % 9 + 1,
                4 => { let c = e.couches.get_mut(&ids[k]).unwrap(); let f = (alea(&mut g) % 90) as i32 + 10; c.geo.cadre.droite = c.geo.cadre.gauche + f; c.geo.crop = RectF { g: 0.0, h: 0.0, d: 64.0, b: 48.0 }; }
                _ => { let g = &mut e.couches.get_mut(&ids[k]).unwrap().geo; g.alpha = 1.0; g.cadre = r(g.cadre.gauche, g.cadre.haut, g.cadre.gauche + 64, g.cadre.haut + 48); }
            } }
            assert!(e.valider().is_empty());
            e.presenter();
            let zt = e.vues.clone();
            let partiel = e.image.clone();
            e.tout = true; e.presenter();
            assert!(partiel == e.image, "ecart au tour {tour}");
            let l = e.ordre(); let mut d = e.liste(&l).0; coupes += d.iter().filter(|x| x.2.is_some()).count(); for x in &mut d { x.2 = None; }
            let mut naif = vec![0; (w * h) as usize]; composer(&mut naif, w, (0, 0), &r(0, 0, w, h), &d);
            // deux images affichees tour a tour, comme sur un vrai ecran : chacune rattrape les zones de l'autre
            let z = zt; let k = tour as usize % 2; let mut a = std::mem::take(&mut retard[k]); a.extend_from_slice(&z); reduire(&mut a); retard[1 - k].extend_from_slice(&z); reduire(&mut retard[1 - k]);
            let d2 = e.liste(&e.ordre()).0; let mut bande = vec![]; unsafe { rendre(deux[k].as_mut_ptr(), w as usize, false, &a, &d2, &mut bande); }
            assert!(naif == deux[k], "image {k} fausse au tour {tour}");
            assert!(naif == e.image, "ecart avec le dessin complet au tour {tour}");
        }
        assert!(e.mesures.pixels / e.mesures.images < (w * h) as u64);
        assert!(coupes > 300, "raccourci peu employe : {coupes}");
    }
    #[test]
    fn couches_client_contigues() {
        let px = vec![0xFF11_2233u32; 100 * 100];
        let mut e = Etat::nouveau(None, 100, 100);
        let l: Vec<u64> = (0..5).map(|z| cree(&mut e, z, r(0, 0, 100, 100), &px, 100, 100, 2)).collect();
        e.couches.get_mut(&l[1]).unwrap().geo.transfo = 4;
        e.couches.get_mut(&l[3]).unwrap().demande = CLIENT;
        let ch = e.valider();
        assert_eq!(ch, vec![(l[1], CLIENT), (l[2], CLIENT)]);
        assert_eq!(e.couches[&l[0]].geo.genre, DEVICE);
        assert_eq!(e.couches[&l[4]].geo.genre, DEVICE);
    }
    /// Un menu a coeur opaque que l'on deplace sur le fond d'ecran.
    #[test]
    fn vitesse_menu() {
        let (w, h, l, k) = (1024, 600, 616, 350);
        let a = vec![0xFF10_2030u32; (w * h) as usize];
        let m: Vec<u32> = (0..l * k).map(|i| { let (x, y) = (i % l, i / l); if (8..568).contains(&x) && y >= 32 && y < 342 { 0xFF40_5060 } else { 0x3000_0000 } }).collect();
        for raccourci in [false, true] {
            let mut e = Etat::nouveau(None, w, h);
            cree(&mut e, 0, r(0, 0, w, h), &a, w, h, 1);
            let i = cree(&mut e, 1, r(0, 190, l, 540), &m, l, k, 2);
            e.valider(); e.presenter();
            let t = Instant::now();
            for n in 0..200 { let y = 190 + n % 20; let c = e.couches.get_mut(&i).unwrap(); c.geo.cadre = r(0, y, l, 540); c.geo.crop.b = (540 - y) as f32; if !raccourci { c.a_chercher = false; c.plein = None; } e.valider(); e.presenter(); }
            eprintln!("menu deplace, raccourci {raccourci} : {:.3} ms par image", t.elapsed().as_secs_f64() * 5.0);
        }
    }
    #[test]
    fn vitesse() {
        let (w, h) = (1024, 600);
        let a = vec![0xFF10_2030u32; (w * h) as usize];
        let b = vec![0x8010_1010u32; (w * 40) as usize];
        let mut e = Etat::nouveau(None, w, h);
        let f = cree(&mut e, 0, r(0, 0, w, h), &a, w, h, 1);
        cree(&mut e, 1, r(0, 0, w, 40), &b, w, 40, 2);
        let t = Instant::now();
        for _ in 0..200 { e.couches.get_mut(&f).unwrap().neuf = true; e.valider(); e.presenter(); }
        eprintln!("{:.3} ms par image complete 1024x600", t.elapsed().as_secs_f64() * 5.0);
        e.couches.get_mut(&f).unwrap().geo.crop = RectF { g: 0.0, h: 0.0, d: 700.0, b: 400.0 };
        let t = Instant::now();
        for _ in 0..200 { e.couches.get_mut(&f).unwrap().neuf = true; e.valider(); e.presenter(); }
        eprintln!("{:.3} ms avec mise a l'echelle", t.elapsed().as_secs_f64() * 5.0);
    }
}
