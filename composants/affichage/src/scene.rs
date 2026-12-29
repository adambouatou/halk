//! Ce qui est a l'ecran, avec les panneaux en verre de l'interface HALK : leur verre et leur mouvement sont faits ici.
//! Android donne seulement l'etat final (« le menu est la » ou « le menu n'est plus la »). L'image de l'ecran ne sort jamais d'ici.
use super::abi::RGBA_8888;
use super::hwc::{composer, Dessin, Geo, Image, Rect};
use halkverre::{Aspect, Panneau, CLAIR, NUIT};
fn aspect(e: &Entete) -> &'static Aspect { if e.clair { &CLAIR } else { &NUIT } }
use std::collections::HashMap;

/// Marque ecrite dans les 64 premiers points de l'image (noirs, opacite 1/255, dans la marge de l'ombre) :
/// jeton secret sur 96 bits, genre, theme, numero de version, panneau, somme de controle.
/// `repli` : panneau uni, seulement pour les captures faites par d'autres ; il n'est jamais dessine a l'ecran.
#[derive(Clone, Copy, PartialEq, Eq, Hash, Debug)]
pub struct Entete { pub repli: bool, pub clair: bool, pub epoque: u8, pub x: u16, pub y: u16, pub pl: u16, pub ph: u16 }
pub const POINTS: usize = 64;
/// Secret tire a chaque demarrage. Seule l'interface HALK peut le lire (SELinux) : sans lui, une image n'est qu'une image.
pub static JETON: std::sync::OnceLock<[u32; 3]> = std::sync::OnceLock::new();
pub fn lire(p: &[u32], w: i32, h: i32, jeton: &[u32; 3]) -> Option<Entete> {
    let mut b = [0u8; 24];
    for (i, q) in p.get(..POINTS)?.iter().enumerate() { if q & 0xFFFE_FEFE != 0x0100_0000 { return None; } let v = q & 1 | q >> 7 & 2 | q >> 14 & 4; for k in 0..3 { let n = i * 3 + k; b[n / 8] |= ((v >> k & 1) as u8) << (n % 8); } }
    if (0..12).fold(0, |d, i| d | b[i] ^ jeton[i / 4].to_le_bytes()[i % 4]) != 0 || b[..23].iter().fold(0, |a, x| a ^ x) != b[23] { return None; }
    let m = |i: usize| u16::from_le_bytes([b[i], b[i + 1]]);
    let e = Entete { repli: match b[12] { 1 => false, 2 => true, _ => return None }, clair: match b[13] { 0 => false, 1 => true, _ => return None }, epoque: b[14], x: m(15), y: m(17), pl: m(19), ph: m(21) };
    let (x, y, l, k) = (e.x as i32, e.y as i32, e.pl as i32, e.ph as i32);
    (w >= POINTS as i32 && y >= 1 && l >= 32 && k >= 32 && x + l <= w && y + k <= h && w <= 4096 && h <= 4096 && w as i64 * h as i64 <= 4 << 20).then_some(e)
}
unsafe fn marque(i: &Image) -> Option<Entete> { if i.format != RGBA_8888 || i.w < POINTS as i32 || i.h < 34 { return None; } lire(std::slice::from_raw_parts(i.base as *const u32, POINTS), i.w, i.h, JETON.get()?) }
pub fn special(i: &Option<Image>) -> Option<Entete> { i.as_ref().and_then(|i| unsafe { marque(i) }) }

/// Ce qui est derriere un panneau : couches, places, images et numero de leur derniere modification. Si rien de cela n'a change, le verre non plus.
type Dessous = Vec<(u64, Geo, usize, u64)>;
/// `sale` : lignes de `fini` a recomposer ; elles ne le sont qu'au moment ou elles deviennent visibles. `dessus` : couches au-dessus du panneau.
struct Special { e: Entete, p: Panneau, fini: Vec<u32>, l: i32, h: i32, sale: Vec<bool>, fond: Option<Dessous>, g: Geo, dessus: Vec<u64> }
/// Verre d'un panneau ferme, prepare peu a peu quand l'ecran est au repos.
struct Prepa { e: Entete, fond: Dessous, s: Vec<[u32; 3]>, j: usize, pret: i64 }
struct Anim { id: u64, ouvre: bool, k: i32, v: i32, g: Geo }
pub struct Element { pub id: u64, pub d: Dessin, pub neuf: bool, pub special: Option<Entete> }
#[derive(Default)]
pub struct Scene { pub w: i32, pub h: i32, pub periode: i64, l: Vec<Element>, spec: HashMap<u64, Special>, anims: Vec<Anim>, pub sales: Vec<Rect>, bande: Vec<u32>, versions: HashMap<u64, u64>, gardes: Vec<Special>, prepa: Option<Prepa>, prets: u64, pub refaites: u32, verres: u64, ns: u64, pire: u64 }

/// Partie du menu cachee, de 0 a 1, a l'image `k` : courbes d'entree (0, 0, 0, 1) en 200 ms et de sortie (1, 0, 1, 1) en 100 ms.
fn cache(ouvre: bool, k: i32, periode: i64) -> f64 {
    let f = (k as f64 * periode as f64 / if ouvre { 2e8 } else { 1e8 }).clamp(0.0, 1.0);
    let c = |t: f64| 3.0 * t * t - 2.0 * t * t * t;
    if ouvre { 1.0 - c(f.cbrt()) } else { c(1.0 - (1.0 - f).cbrt()) }
}
fn visible(ouvre: bool, k: i32, periode: i64, h: i32) -> i32 { let c = cache(ouvre, k, periode); if !ouvre && c > 0.9999 { 0 } else { h - (c * (h - 1) as f64).round() as i32 } }

impl Scene {
    pub fn nouvelle(w: i32, h: i32, periode: i64) -> Scene { Scene { w, h, periode, ..Default::default() } }
    pub fn journal(&self) -> String { format!("{} verres de {:.3} ms, pire {:.1} ms, {} deja prets", self.verres, self.ns as f64 / self.verres.max(1) as f64 / 1e6, self.pire as f64 / 1e6, self.prets) }
    pub fn anime(&self) -> bool { !self.anims.is_empty() }
    /// Vrai si cet etat ouvre, ferme ou change un panneau : il faut alors aller vite.
    pub fn pressant(&self, l: &[Element]) -> bool { self.anime() || l.iter().any(|x| x.special.is_some() && (x.neuf || !self.spec.contains_key(&x.id))) || self.spec.keys().any(|id| !l.iter().any(|x| x.id == *id)) }
    /// Nouvel etat donne par Android. Les images des couches doivent rester lisibles jusqu'au prochain appel.
    /// `zones` : ce qui change, sauf l'arrivee, le depart et le contenu des panneaux qui glissent, suivis ici ligne par ligne.
    pub fn adopter(&mut self, l: Vec<Element>, zones: &[Rect]) {
        self.sales.extend_from_slice(zones);
        for x in &l { if x.neuf || !self.versions.contains_key(&x.id) { *self.versions.entry(x.id).or_default() += 1; } }
        self.versions.retain(|i, _| l.iter().any(|x| x.id == *i));
        let avant = std::mem::replace(&mut self.l, l);
        // panneaux disparus : ils se referment, d'apres leur derniere image, gardee ici
        for (i, a) in avant.iter().enumerate() {
            if self.l.iter().any(|n| n.id == a.id) { continue; }
            let Some(s) = self.spec.get_mut(&a.id) else { continue };
            s.g = a.d.0.clone(); s.dessus = avant[i + 1..].iter().map(|x| x.id).collect(); let mut v = a.d.0.cadre.bas - a.d.0.cadre.haut; let h = v;
            if let Some(p) = self.anims.iter().position(|x| x.id == a.id) { v = self.anims.remove(p).v; }
            let k = (0..100).find(|k| visible(false, k + 1, self.periode, h) < v).unwrap_or(0);
            self.anims.push(Anim { id: a.id, ouvre: false, k, v, g: a.d.0.clone() });
        }
        for i in 0..self.l.len() {
            let (id, neuf) = (self.l[i].id, self.l[i].neuf);
            let (Some(e), Some(im)) = (self.l[i].special, self.l[i].d.1) else { if self.spec.remove(&id).is_some() { self.anims.retain(|a| a.id != id); self.sales.push(self.l[i].d.0.cadre); } continue };
            let g = self.l[i].d.0.clone();
            let connu = self.spec.get(&id).is_some_and(|s| s.e == e && s.l == im.w && s.h == im.h);
            let t0 = std::time::Instant::now();
            if !connu {
                // panneau ouvert dont la taille ou le theme change : il change sur place, sans mouvement
                let mut ancien = self.spec.remove(&id); let place = ancien.is_some(); if place { self.anims.retain(|a| a.id != id); self.sales.push(g.cadre); }
                // rouvert pendant qu'il se refermait : il repart d'ou il est
                let mut v = 0;
                if let Some(p) = self.anims.iter().position(|a| !a.ouvre && a.g.cadre == g.cadre) { let a = self.anims.remove(p); v = a.v; ancien = self.spec.remove(&a.id); }
                if ancien.as_ref().is_none_or(|s| s.e != e || s.l != im.w || s.h != im.h) { ancien = self.gardes.iter().position(|s| s.e == e && s.l == im.w && s.h == im.h).map(|p| self.gardes.remove(p)); }
                let Some(mut s) = ancien.or_else(|| Special::nouveau(e, &im, &g)) else { self.l[i].special = None; self.sales.push(g.cadre); continue };
                let fond = self.dessous(i, &g, &e);
                if s.fond.as_ref() != Some(&fond) {
                    let mut q = vec![]; let n = s.p.grille().1; self.derriere(i, &g, &e, s.p.grille(), 0..n, &mut q);
                    s.p.fond(&q, aspect(&e)); s.sale.fill(true); s.fond = Some(fond);
                } else { self.prets += 1; }
                self.spec.insert(id, s); self.prepa = None;
                if !place { let k = (0..100).find(|k| visible(true, k + 1, self.periode, g.cadre.bas - g.cadre.haut) > v).unwrap_or(0); self.anims.push(Anim { id, ouvre: true, k, v, g: g.clone() }); }
            }
            let bouge = self.anims.iter().any(|a| a.id == id);
            let s = self.spec.get_mut(&id).unwrap();
            if !connu || neuf {
                let pas = im.pas / 4;
                let px = unsafe { std::slice::from_raw_parts(im.base as *const u32, pas * (im.h as usize - 1) + im.w as usize) };
                let (sale, mut a, mut b) = (&mut s.sale, i32::MAX, 0);
                let refaites = &mut self.refaites; *refaites = 0; s.p.change(px, pas, |y| { *refaites += 1; sale[y] = true; a = a.min(y as i32); b = y as i32 + 1; });
                if !bouge && a < b { self.sales.push(if super::hwc::Etat::simple(&g) { let d = g.cadre.haut - g.crop.h.round() as i32; Rect { haut: a + d, bas: b + d, ..g.cadre }.inter(&g.cadre) } else { g.cadre }); }
                if !bouge { s.finit(0..s.h as usize); }
                let d = t0.elapsed().as_nanos() as u64; self.verres += 1; self.ns += d; self.pire = self.pire.max(d);
            }
            if let Some(a) = self.anims.iter_mut().find(|a| a.id == id) { a.g = g; }
        }
        self.prevoir();
    }
    fn zone(g: &Geo, e: &Entete) -> Rect { let (x, y) = (g.cadre.gauche + e.x as i32, g.cadre.haut + e.y as i32); Rect { gauche: x, haut: y, droite: x + (e.pl as i32 + 7) / 8 * 8, bas: y + (e.ph as i32 + 7) / 8 * 8 } }
    /// Ce qui est derriere le panneau numero `i`.
    fn dessous(&self, i: usize, g: &Geo, e: &Entete) -> Dessous {
        let z = Self::zone(g, e);
        self.l[..i].iter().filter(|x| x.special.is_none() && !x.d.0.cadre.inter(&z).vide()).map(|x| (x.id, Geo { z: 0, ..x.d.0.clone() }, x.d.1.map_or(0, |i| i.base as usize), self.versions[&x.id])).collect()
    }
    /// Somme des points de chaque case de 8 x 8 derriere le panneau numero `i`, pour les rangees `rangs`.
    fn derriere(&mut self, i: usize, g: &Geo, e: &Entete, (cl, ch): (usize, usize), rangs: std::ops::Range<usize>, s: &mut Vec<[u32; 3]>) {
        let q = Self::zone(g, e); let (x0, y0) = (q.gauche, q.haut);
        let d: Vec<Dessin> = self.l[..i].iter().filter(|x| x.special.is_none() && !x.d.0.cadre.inter(&q).vide()).map(|x| self.dessin(x)).collect();
        s.resize(cl * ch, [0; 3]);
        let r = Rect { gauche: x0.max(0), haut: y0.max(0), droite: (x0 + cl as i32 * 8).min(self.w), bas: (y0 + ch as i32 * 8).min(self.h) };
        if r.vide() { return; }
        let l = (r.droite - r.gauche) as usize;
        self.bande.resize(self.bande.len().max(l * 8), 0);
        let col = |x: usize| (x0 + x as i32).clamp(r.gauche, r.droite - 1) as usize - r.gauche as usize;
        let entier = x0 >= 0 && l == cl * 8;
        for j in rangs {
            // hors de l'ecran, la derniere ligne visible est repetee
            let y = (y0 + j as i32 * 8).clamp(r.haut, r.bas - 1); let z = Rect { haut: y, bas: (y + 8).min(r.bas), ..r };
            composer(&mut self.bande, l as i32, (r.gauche, y), &z, &d);
            for t in 0..8 {
                let q = &self.bande[t.min((z.bas - z.haut) as usize - 1) * l..][..l];
                for (c, o) in s[j * cl..][..cl].iter_mut().enumerate() {
                    let (mut a, mut b) = (0u32, 0u32);
                    if entier { for p in &q[c * 8..c * 8 + 8] { a += p & 0xFF00FF; b += p >> 8 & 0xFF; } } else { for x in 0..8 { let p = q[col(c * 8 + x)]; a += p & 0xFF00FF; b += p >> 8 & 0xFF; } }
                    o[0] += a & 0xFFFF; o[1] += b; o[2] += a >> 16;
                }
            }
        }
    }
    /// Le dernier panneau ferme servira sans doute encore : son verre est refait des que ce qui est derriere ne bouge plus.
    fn prevoir(&mut self) {
        let pret = |s: &Special| { let i = self.l.iter().position(|x| s.dessus.contains(&x.id)).unwrap_or(self.l.len()); s.fond.as_ref() == Some(&self.dessous(i, &s.g, &s.e)) && !s.sale.iter().any(|x| *x) };
        let Some(s) = self.gardes.iter().rev().find(|s| !pret(s)) else { self.prepa = None; return };
        let i = self.l.iter().position(|x| s.dessus.contains(&x.id)).unwrap_or(self.l.len()); let fond = self.dessous(i, &s.g, &s.e);
        if s.fond.as_ref() == Some(&fond) { self.prepa = s.sale.iter().any(|x| *x).then(|| Prepa { e: s.e, fond, s: vec![], j: usize::MAX, pret: 0 }); return; }
        if self.prepa.as_ref().is_some_and(|p| p.fond == fond && p.e == s.e) { return; }
        self.prepa = Some(Prepa { e: s.e, fond, s: vec![], j: 0, pret: super::hwc::maintenant() + 60_000_000 });
    }
    /// Heure de la prochaine preparation.
    pub fn a_preparer(&self) -> Option<i64> { if self.anime() { None } else { self.prepa.as_ref().map(|p| p.pret) } }
    /// Un petit morceau de la preparation, pour ne jamais retenir Android.
    pub fn preparer(&mut self) {
        let Some(mut p) = self.prepa.take() else { return }; let Some(n) = self.gardes.iter().position(|s| s.e == p.e) else { return }; let mut s = self.gardes.remove(n); let mut suite = false;
        {
            let (cl, ch) = s.p.grille(); let mut fini = false;
            if p.j < ch {
                let i = self.l.iter().position(|x| s.dessus.contains(&x.id)).unwrap_or(self.l.len()); let n = (p.j + 4).min(ch);
                self.derriere(i, &s.g, &s.e, (cl, ch), p.j..n, &mut p.s); p.j = n;
            } else if p.j == ch { s.p.fond(&p.s, aspect(&s.e)); s.sale.fill(true); s.fond = Some(p.fond.clone()); p.j = usize::MAX; }
            else if let Some(y) = s.sale.iter().position(|x| *x) { s.finit(y..y + 32); } else { fini = true; }
            if !fini { self.prepa = Some(p); } else { suite = true; }
        }
        self.gardes.insert(n, s); if suite { self.prevoir(); }
    }
    fn dessin(&self, x: &Element) -> Dessin { match self.spec.get(&x.id) { Some(s) => s.dessin(&x.d.0, None), None => x.d.clone() } }
    /// Passe a l'image suivante du mouvement.
    pub fn avancer(&mut self) {
        let per = self.periode;
        let mut i = 0;
        while i < self.anims.len() {
            let a = &mut self.anims[i];
            let h = a.g.cadre.bas - a.g.cadre.haut;
            a.k += 1;
            let v = visible(a.ouvre, a.k, per, h).clamp(0, h);
            self.sales.push(Rect { haut: a.g.cadre.bas - v.max(a.v), ..a.g.cadre });
            a.v = v;
            if a.k as i64 * per + per / 2 >= if a.ouvre { 200_000_000 } else { 100_000_000 } { let a = self.anims.remove(i); if let (false, Some(s)) = (a.ouvre, if a.ouvre { None } else { self.spec.remove(&a.id) }) { self.gardes.retain(|g| g.e != s.e); if self.gardes.len() > 3 { self.gardes.remove(0); } self.gardes.push(s); self.prevoir(); } else if let Some(s) = self.spec.get_mut(&a.id) { s.finit(0..s.h as usize); } } else { if let Some(s) = self.spec.get_mut(&a.id) { s.finit(0..v as usize + s.g.crop.h.max(0.0).ceil() as usize); } i += 1; }
        }
    }
    /// Termine tout mouvement d'un coup (ecran eteint).
    pub fn finir(&mut self) { while self.anime() { self.avancer(); } }
    /// Ce qu'il faut dessiner maintenant, du fond vers le dessus.
    pub fn liste(&self) -> Vec<Dessin> {
        let mut o: Vec<(usize, Dessin)> = self.l.iter().enumerate().map(|(i, x)| (i * 2 + 1, match (self.spec.get(&x.id), self.anims.iter().find(|a| a.id == x.id)) { (Some(s), Some(a)) => s.dessin(&a.g, Some(a.v)), _ => self.dessin(x) })).collect();
        for a in self.anims.iter().filter(|a| !a.ouvre) { if let Some(s) = self.spec.get(&a.id) { let i = self.l.iter().position(|x| s.dessus.contains(&x.id)).unwrap_or(self.l.len()); o.push((i * 2, s.dessin(&a.g, Some(a.v)))); } }
        o.sort_by_key(|x| x.0);
        o.into_iter().map(|x| x.1).collect()
    }
}
impl Special {
    fn nouveau(e: Entete, im: &Image, g: &Geo) -> Option<Special> { Some(Special { e, p: Panneau::nouveau(im.w as usize, im.h as usize, e.x as usize, e.y as usize, e.pl as usize, e.ph as usize)?, fini: vec![0; (im.w * im.h) as usize], l: im.w, h: im.h, sale: vec![true; im.h as usize], fond: None, g: g.clone(), dessus: vec![] }) }
    /// Compose les lignes demandees qui ne sont pas a jour.
    fn finit(&mut self, r: std::ops::Range<usize>) { let sale = &mut self.sale; self.p.compose_lignes(&mut self.fini, self.l as usize, aspect(&self.e), r, |y| std::mem::take(&mut sale[y])); }
    /// `v` : hauteur visible pendant un mouvement ; le panneau sort du bas de son cadre.
    fn dessin(&self, g: &Geo, v: Option<i32>) -> Dessin {
        let mut g = g.clone();
        if let Some(v) = v { g.cadre.haut = g.cadre.bas - v; g.crop.b = g.crop.h + v as f32; }
        let (dx, dy) = (g.cadre.gauche - g.crop.g.round() as i32, g.cadre.haut - g.crop.h.round() as i32); let e = &self.e;
        let r = Rect { gauche: e.x as i32 + dx, haut: e.y as i32 + 12 + dy, droite: (e.x + e.pl) as i32 + dx, bas: (e.y + e.ph) as i32 - 12 + dy }.inter(&g.cadre);
        let i = Image { base: self.fini.as_ptr() as *const u8, pas: self.l as usize * 4, w: self.l, h: self.h, format: RGBA_8888 };
        let p = (!r.vide() && g.alpha >= 0.999 && super::hwc::Etat::simple(&g)).then_some(r);
        (g, Some(i), p)
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use super::super::hwc::{reduire, rendre, RectF};
    const J: [u32; 3] = [0x89AB_CDEF, 0x0123_4567, 0xDEAD_BEEF];
    pub fn ecrire(e: &Entete) -> [u32; POINTS] {
        let mut b = [0u8; 24]; for i in 0..3 { b[i * 4..i * 4 + 4].copy_from_slice(&J[i].to_le_bytes()); }
        b[12] = 1 + e.repli as u8; b[13] = e.clair as u8; b[14] = e.epoque; for (i, v) in [e.x, e.y, e.pl, e.ph].into_iter().enumerate() { b[15 + i * 2..17 + i * 2].copy_from_slice(&v.to_le_bytes()); }
        b[23] = b[..23].iter().fold(0, |a, x| a ^ x);
        std::array::from_fn(|i| (0..3).fold(0x0100_0000, |v, k| { let n = i * 3 + k; v | ((b[n / 8] >> (n % 8) & 1) as u32) << (8 * k) }))
    }
    fn alea(g: &mut u64) -> i32 { *g ^= *g << 13; *g ^= *g >> 7; *g ^= *g << 17; (*g >> 20) as i32 & 0xFFFFF }
    fn geo(x: i32, y: i32, l: i32, h: i32, z: u32) -> Geo { Geo { cadre: Rect { gauche: x, haut: y, droite: x + l, bas: y + h }, crop: RectF { g: 0.0, h: 0.0, d: l as f32, b: h as f32 }, z, melange: 2, alpha: 1.0, transfo: 0, genre: 2, couleur: [0; 4] } }
    fn image(v: &[u32], l: i32, h: i32) -> Option<Image> { Some(Image { base: v.as_ptr() as _, pas: l as usize * 4, w: l, h, format: RGBA_8888 }) }
    #[test]
    fn marque_verifiee() {
        let e = Entete { repli: false, clair: false, epoque: 5, x: 8, y: 32, pl: 560, ph: 310 }; let m = ecrire(&e); let lire = |p: &[u32], w, h| lire(p, w, h, &J);
        assert_eq!(lire(&m, 616, 350), Some(e)); assert_eq!(lire(&m, 500, 350), None); assert_eq!(lire(&m[..63], 616, 350), None);
        assert_eq!(super::lire(&m, 616, 350, &[1, 2, 3]), None); let c = Entete { clair: true, repli: true, epoque: 200, ..e }; assert_eq!(lire(&ecrire(&c), 616, 350), Some(c));
        for i in 0..64 { for b in 0..32 { let mut f = m; f[i] ^= 1 << b; assert_eq!(lire(&f, 616, 350), None, "point {i}, bit {b}"); } }
    }
    /// Un petit bureau : fond, fenetre qui bouge, barre et menu en verre, ouverts et refermes au hasard, meme en plein mouvement.
    /// Trois images d'ecran prises tour a tour ne recoivent que les zones changees : elles doivent rester egales au dessin complet.
    #[test]
    fn mouvements_exacts() {
        let _ = JETON.set(J); let (w, h, per) = (400i32, 260i32, 16_666_666i64); let mut g = 0x9E37_79B9_7F4A_7C15u64;
        let fond: Vec<u32> = (0..w * h).map(|i| 0xFF00_0000 | (i as u32).wrapping_mul(2654435761) >> 8).collect();
        let fen: Vec<u32> = (0..90 * 70).map(|i| 0xFF00_0000 | (i as u32).wrapping_mul(40503)).collect();
        let panneau = |l: i32, k: i32| { let e = Entete { repli: false, clair: false, epoque: 0, x: 8, y: 16, pl: l as u16 - 24, ph: k as u16 - 16 }; let mut v: Vec<u32> = (0..l * k).map(|i| if i % 7 == 0 { 0x8040_2010 } else { 0x0300_0000 }).collect(); v[..64].copy_from_slice(&ecrire(&e)); v };
        let (mut menu, barre) = (panneau(240, 180), vec![0x8020_1008u32; 400 * 48]);
        let mut s = Scene::nouvelle(w, h, per); let mut ecrans = vec![vec![0u32; (w * h) as usize]; 3]; let tout = Rect { gauche: 0, haut: 0, droite: w, bas: h }; let mut retard = vec![vec![tout]; 3];
        let (mut ouvert, mut id, mut fx, mut fy, mut avant): (bool, u64, i32, i32, Vec<(u64, Rect)>) = (false, 10, 20, 20, vec![]); let (mut bande, mut n, mut coupes) = (vec![], 0, 0); let (mut fens, mut verifies) = ([fen.clone(), fen.iter().map(|p| !p | 0xFF00_0000).collect::<Vec<u32>>()], 0); let mut quel = 0; let mut neuve = false; let mut fige: Option<(u64, Vec<u32>)> = None;
        for tour in 0..3000 {
            if tour == 0 || alea(&mut g) % 6 == 0 {
                if alea(&mut g) % 2 == 0 { ouvert = !ouvert; if ouvert { id += 1; neuve = true; } } if alea(&mut g) % 3 == 0 { fx = alea(&mut g) % 300; fy = alea(&mut g) % 180; }
                let neuf = alea(&mut g) % 4 == 0; let change = alea(&mut g) % 4 == 0; if change { quel = 1 - quel; let k = alea(&mut g) as usize % 6300; fens[quel][k] ^= 0xFF_FFFF; if neuf { menu[40 * 240 + k] ^= 0x10; } }
                let mut l = vec![Element { id: 1, d: (geo(0, 0, w, h, 0), image(&fond, w, h), None), neuf: false, special: None }, Element { id: 2, d: (geo(fx, fy, 90, 70, 1), image(&fens[quel], 90, 70), None), neuf: change, special: None }];
                if ouvert { let i = image(&menu, 240, 180); l.push(Element { id, d: (geo(4, 40, 240, 180, 2), i, None), neuf: neuf || neuve, special: special(&i) }); neuve = false; }
                let i = image(&barre, w, 48); l.push(Element { id: 3, d: (geo(0, 212, w, 48, 3), i, None), neuf: tour == 0, special: None });
                assert!(!ouvert || l[2].special.is_some());
                let apres: Vec<(u64, Rect)> = l.iter().filter(|x| x.special.is_none()).map(|x| (x.id, x.d.0.cadre)).collect();
                let mut z: Vec<Rect> = avant.iter().filter(|a| !apres.contains(a)).chain(apres.iter().filter(|a| !avant.contains(a))).map(|a| a.1).collect(); if tour == 0 { z = vec![tout]; } if change { z.push(Rect { gauche: fx, haut: fy, droite: fx + 90, bas: fy + 70 }); }
                // le verre, prepare d'avance ou non, doit etre celui qu'une scene neuve calcule a l'ouverture
                let copie = |l: &Vec<Element>| l.iter().map(|x| Element { id: x.id, d: x.d.clone(), neuf: true, special: x.special }).collect::<Vec<_>>();
                if ouvert && fige.as_ref().is_none_or(|f| f.0 != id) { let mut t = Scene::nouvelle(w, h, per); t.adopter(copie(&l), &[]); t.finir(); fige = Some((id, t.spec[&id].fini.clone())); } else if neuf || !ouvert { if ouvert { fige = Some((id, vec![])); } else { fige = None; } }
                let bouge = s.anime(); s.adopter(l, &z); avant = apres; coupes += (bouge && s.anime()) as u32;
            }
            if s.anime() { s.avancer(); n += 1; } else if alea(&mut g) % 2 == 0 && s.a_preparer().is_some() { s.preparer(); }
            let mut z = std::mem::take(&mut s.sales); for r in &mut z { *r = r.inter(&tout); } reduire(&mut z);
            for r in &mut retard { r.extend_from_slice(&z); reduire(r); }
            let k = alea(&mut g) as usize % 3; let a = std::mem::take(&mut retard[k]); let d = s.liste();
            unsafe { rendre(ecrans[k].as_mut_ptr(), w as usize, false, &a, &d, &mut bande); }
            if let (false, Some((i, f))) = (s.anime(), &fige) { if !f.is_empty() { verifies += 1; assert!(s.spec[i].fini == *f, "verre faux au tour {tour}"); } }
            let mut nus = d; for x in &mut nus { x.2 = None; } let mut vrai = vec![0; (w * h) as usize]; composer(&mut vrai, w, (0, 0), &tout, &nus);
            assert!(vrai == ecrans[k], "image {k} fausse au tour {tour}");
        }
        eprintln!("{n} images de mouvement, {verifies} verres verifies, {} prets d'avance", s.prets);
        assert!(verifies > 50 && s.prets > 10); assert!(n > 500 && coupes > 30, "{n} images de mouvement, {coupes} interruptions");
        s.finir(); assert!(!s.anime());
    }
    /// Un panneau plus petit que son image (acces rapide, menu court) fait lui aussi les 12 images d'ouverture et les 6 de fermeture.
    #[test]
    fn panneau_court_complet() {
        let _ = JETON.set(J); let e = Entete { repli: false, clair: false, epoque: 0, x: 8, y: 100, pl: 200, ph: 70 }; let mut m = vec![0x0300_0000u32; 240 * 180]; m[..64].copy_from_slice(&ecrire(&e)); let i = image(&m, 240, 180);
        let mut g = geo(4, 120, 240, 100, 1); g.crop.h = 80.0; g.crop.b = 180.0; let mut s = Scene::nouvelle(400, 260, 16_666_666);
        s.adopter(vec![Element { id: 5, d: (g, i, None), neuf: true, special: special(&i) }], &[]); let mut n = 0; while s.anime() { s.avancer(); n += 1; } assert_eq!(n, 12);
        s.adopter(vec![], &[]); let mut v = vec![100]; while s.anime() { s.avancer(); v.push(s.anims.first().map_or(0, |a| a.v)); } assert_eq!(v.len(), 7, "{v:?}"); assert!(v.windows(2).all(|p| p[0] > p[1]), "{v:?}");
    }
    #[test]
    fn courbe_complete() {
        for (ouvre, n) in [(true, 12), (false, 6)] { let v: Vec<i32> = (1..=n).map(|k| visible(ouvre, k, 16_666_667, 350)).collect(); assert_eq!(*v.last().unwrap(), if ouvre { 350 } else { 0 }); assert!(v.windows(2).all(|p| if ouvre { p[0] < p[1] || p[1] >= 349 } else { p[0] > p[1] }), "{v:?}"); eprintln!("{v:?}"); }
    }
    #[test]
    fn vitesse_verre() {
        let _ = JETON.set(J); let (w, h) = (1024, 600); let fond = vec![0xFF10_2030u32; (w * h) as usize]; let e = Entete { repli: false, clair: false, epoque: 0, x: 8, y: 32, pl: 560, ph: 310 }; let mut m = vec![0x0300_0000u32; 616 * 350]; m[..64].copy_from_slice(&ecrire(&e)); let i = image(&m, 616, 350);
        let mut s = Scene::nouvelle(w, h, 16_666_666); let base = || Element { id: 1, d: (Geo { melange: 1, ..geo(0, 0, w, h, 0) }, image(&fond, w, h), None), neuf: false, special: None };
        for k in 0..40 { s.adopter(vec![base(), Element { id: 9 + k, d: (geo(0, 190, 616, 350, 1), i, None), neuf: true, special: special(&i) }], &[]); s.finir(); s.adopter(vec![base()], &[]); s.finir(); } eprintln!("{}", s.journal());
    }
    /// Banc : cout de chaque image d'une ouverture puis d'une fermeture (cargo test --release banc -- --ignored --nocapture).
    #[test]
    #[ignore]
    fn banc_mouvement() {
        let _ = JETON.set(J); let (w, h) = (1024, 600); let fond = vec![0xFF10_2030u32; (w * h) as usize]; let e = Entete { repli: false, clair: false, epoque: 0, x: 48, y: 32, pl: 560, ph: 487 }; let (l, k) = (656, 567); let mut m = vec![0x0300_0000u32; l * k]; m[..64].copy_from_slice(&ecrire(&e)); let i = image(&m, l as i32, k as i32);
        let mut sortie = vec![0u32; (w * h) as usize]; let mut bande = vec![]; let mut froid = vec![0u8; 64 << 20]; let base = || Element { id: 1, d: (Geo { melange: 1, ..geo(0, 0, w, h, 0) }, image(&fond, w, h), None), neuf: false, special: None };
        let mut s = Scene::nouvelle(w, h, 16_666_666); let mut dit = String::new();
        for tour in 0..6u64 { for ouvre in [true, false] {
            for x in froid.iter_mut().step_by(64) { *x = x.wrapping_add(1); }
            let t = std::time::Instant::now(); let mut v = vec![base()]; if ouvre { v.push(Element { id: 9 + tour, d: (geo(0, 13, l as i32, 527, 1), i, None), neuf: true, special: special(&i) }); } s.adopter(v, &[]); let a = t.elapsed().as_micros(); dit += &format!("{} adopte {a} us :", if ouvre { "ouvre" } else { "ferme" });
            while s.anime() { let t = std::time::Instant::now(); s.avancer(); let b = t.elapsed().as_micros(); let mut z = std::mem::take(&mut s.sales); for r in &mut z { *r = r.inter(&Rect { gauche: 0, haut: 0, droite: w, bas: h }); } super::super::hwc::reduire(&mut z); let n = unsafe { super::super::hwc::rendre(sortie.as_mut_ptr(), w as usize, false, &z, &s.liste(), &mut bande) }; dit += &format!(" {b}+{}us/{}k", t.elapsed().as_micros() - b, n / 1000); } dit += "\n"; } } println!("{dit}");
    }
}
