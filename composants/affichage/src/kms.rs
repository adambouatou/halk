//! Sortie ecran : KMS ancien (SETCRTC, PAGE_FLIP) avec tampons simples. Convient a
//! simpledrm, i915, gma500, virtio, bochs et vmwgfx.
use crate::abi::trace;
use libc::{c_int, c_void};
use std::{fs, os::fd::{AsRawFd, OwnedFd}, ptr, sync::{Arc, Condvar, Mutex}};
use super::hwc::{dormir, maintenant, reduire, verrou, Rect};

#[repr(C)]
#[derive(Clone, Copy, Default)]
struct Mode {
    clock: u32,
    h: [u16; 5],
    v: [u16; 5],
    vrefresh: u32,
    flags: u32,
    typ: u32,
    name: [u8; 32],
}
#[repr(C)]
#[derive(Default)]
struct Ressources { fb: u64, crtc: u64, conn: u64, enc: u64, nfb: u32, ncrtc: u32, nconn: u32, nenc: u32, minw: u32, maxw: u32, minh: u32, maxh: u32 }
#[repr(C)]
#[derive(Default)]
struct Connecteur { enc: u64, modes: u64, props: u64, vals: u64, nmodes: u32, nprops: u32, nenc: u32, enc_id: u32, id: u32, typ: u32, typ_id: u32, etat: u32, mmw: u32, mmh: u32, sub: u32, pad: u32 }
#[repr(C)]
#[derive(Default)]
struct Encodeur { id: u32, typ: u32, crtc: u32, possibles: u32, clones: u32 }
#[repr(C)]
#[derive(Default)]
struct Crtc { conns: u64, nconns: u32, id: u32, fb: u32, x: u32, y: u32, gamma: u32, valide: u32, mode: Mode }
#[repr(C)]
#[derive(Default)]
struct Creer { h: u32, w: u32, bpp: u32, flags: u32, handle: u32, pitch: u32, size: u64 }
#[repr(C)]
#[derive(Default)]
struct Mapper { handle: u32, pad: u32, offset: u64 }
#[repr(C)]
#[derive(Default)]
struct Fb2 { id: u32, w: u32, h: u32, format: u32, flags: u32, handles: [u32; 4], pitches: [u32; 4], offsets: [u32; 4], pad: u32, modif: [u64; 4] }
#[repr(C)]
#[derive(Default)]
struct Flip { crtc: u32, fb: u32, flags: u32, res: u32, donnee: u64 }
#[repr(C)]
#[derive(Default)]
struct Sale { fb: u32, flags: u32, couleur: u32, n: u32, clips: u64 }

fn ioc<T>(fd: c_int, nr: u64, a: &mut T) -> c_int {
    let code = 0xC000_0000u64 | (std::mem::size_of::<T>() as u64) << 16 | 0x6400 | nr;
    loop {
        let r = unsafe { libc::ioctl(fd, code as _, a as *mut T as *mut c_void) };
        if r == 0 { return 0; }
        let e = std::io::Error::last_os_error().raw_os_error().unwrap_or(5);
        if e != libc::EINTR && e != libc::EAGAIN { return -e; }
    }
}
const XRGB: u32 = u32::from_le_bytes(*b"XR24");
const XBGR: u32 = u32::from_le_bytes(*b"XB24");

struct Tampon { fb: u32, pas: usize, base: *mut u32, retard: Vec<Rect> }
pub struct Ecran {
    fd: OwnedFd,
    crtc: u32,
    conn: u32,
    mode: Mode,
    pub largeur: i32,
    pub hauteur: i32,
    pub mm: (i32, i32),
    pub periode: i64,
    pub echange: bool,
    pub pilote: String,
    tampons: Vec<Tampon>,
    fbs: Vec<u32>,
    affiche: usize,
    libre: Arc<(Mutex<Libre>, Condvar)>,
    allume: bool,
    en_attente: bool,
    flips: bool,
    direct: bool,
    virtuel: bool,
    dernier: i64,
    suivies: u64,
    manquees: u64,
    reserve: i64,
    calme: u32,
    /// Images des mouvements de l'interface, et celles qui ne suivent pas la precedente d'un battement.
    internes: u64, sautees: u64,
    /// Vrai ecran : heure de la derniere image, images de mouvement verifiees, images montrees un battement de trop.
    vue: i64, vues: u64, trous: u64,
    /// Decalage du battement du vrai ecran par rapport a l'horloge ; 0 pour un ecran virtuel.
    phase: i64,
    arrivee: i64,
}
unsafe impl Send for Ecran {}
/// Ce que se disent le fil qui dessine et celui qui affiche.
#[derive(Default)]
struct Libre { libres: Vec<usize>, direct: Option<usize>, allume: bool, refaire: bool }
/// Images de travail : une affichee, une prete, une en dessin. Aucune n'attend les autres.
pub struct Peintre { tampons: Vec<Tampon>, echange: bool, tout: Rect, libre: Arc<(Mutex<Libre>, Condvar)> }
unsafe impl Send for Peintre {}
pub struct Toile { pub i: usize, pub base: *mut u32, pub pas: usize, pub echange: bool, pub zones: Vec<Rect> }
/// Une affichee, deux en attente, une au dessin : un arret de deux battements ne se voit pas pendant un mouvement.
const IMAGES: usize = 4;
impl Peintre {
    /// Attend une image libre. `None` : ecran eteint.
    pub fn prendre(&mut self) -> Option<usize> {
        let (m, c) = &*self.libre; let mut l = verrou(m);
        loop {
            if !l.allume { return None; }
            if l.refaire { l.refaire = false; for t in &mut self.tampons { t.retard = vec![self.tout]; } }
            if let Some(i) = l.direct { return Some(i); }
            if !l.libres.is_empty() { return Some(l.libres.remove(0)); }
            l = c.wait(l).unwrap_or_else(|e| e.into_inner());
        }
    }
    /// Une image libre a laquelle il manque des changements : la remettre a jour au repos allege le prochain mouvement.
    pub fn en_retard(&mut self) -> Option<usize> { let mut l = verrou(&self.libre.0); if !l.allume || l.direct.is_some() || l.refaire { return None; } let k = l.libres.iter().position(|i| self.tampons[*i].retard.iter().any(|r| !r.vide()))?; Some(l.libres.remove(k)) }
    /// L'image prise, avec les zones a y refaire.
    pub fn toile(&mut self, i: usize, zones: &[Rect]) -> Toile { rattraper(&mut self.tampons, i, zones, self.echange) }
    /// Rend une image prise pour rien.
    pub fn rendre(&mut self, i: usize) { let mut l = verrou(&self.libre.0); if l.direct.is_none() { l.libres.insert(0, i); } }
    /// Vrai si l'on dessine dans l'image affichee : personne d'autre ne donne alors le rythme.
    pub fn direct(&self) -> bool { verrou(&self.libre.0).direct.is_some() }
}
fn rattraper(t: &mut [Tampon], i: usize, zones: &[Rect], echange: bool) -> Toile {
    for (j, x) in t.iter_mut().enumerate() { x.retard.extend_from_slice(zones); reduire(&mut x.retard); if j == i { continue; } }
    let zones = std::mem::take(&mut t[i].retard);
    Toile { i, base: t[i].base, pas: t[i].pas, echange, zones }
}

impl Ecran {
    pub fn ouvrir() -> Option<Ecran> {
        // le vrai pilote d'abord : simpledrm peut encore exister a cote
        // essai du chemin des vrais ecrans : un ecran factice du noyau, avec un vrai rythme, absent de l'image livree
        let essai = crate::abi::propriete(c"hwc.essai.vkms") == "1";
        let mut l: Vec<(bool, String)> = (0..8).map(|i| format!("card{i}")).filter(|c| fs::metadata(format!("/dev/dri/{c}")).is_ok())
            .map(|c| { let p = fs::read_link(format!("/sys/class/drm/{c}/device/driver")).ok().and_then(|p| p.file_name().map(|n| n.to_string_lossy().into_owned())).unwrap_or_default(); ({ let factice = fs::canonicalize(format!("/sys/class/drm/{c}")).map(|q| q.to_string_lossy().contains("vkms")).unwrap_or(false); factice != essai || (!factice && (p.contains("simple") || p.is_empty())) }, c) }).collect();
        l.sort();
        l.into_iter().find_map(|(_, c)| Self::carte(&c))
    }
    fn carte(c: &str) -> Option<Ecran> {
        let f = fs::OpenOptions::new().read(true).write(true).open(format!("/dev/dri/{c}")).map_err(|e| trace(&format!("{c} : {e}"))).ok()?;
        let fd = f.as_raw_fd();
        unsafe { libc::ioctl(fd, 0x641e) }; // SET_MASTER
        let mut r = Ressources::default();
        if ioc(fd, 0xA0, &mut r) != 0 { return None; }
        let (mut cr, mut co) = (vec![0u32; r.ncrtc as usize], vec![0u32; r.nconn as usize]);
        r = Ressources { crtc: cr.as_mut_ptr() as u64, conn: co.as_mut_ptr() as u64, ncrtc: r.ncrtc, nconn: r.nconn, ..Default::default() };
        if ioc(fd, 0xA0, &mut r) != 0 { return None; }
        for id in co {
            let mut k = Connecteur { id, ..Default::default() };
            if ioc(fd, 0xA7, &mut k) != 0 || k.nmodes == 0 || k.etat == 2 { continue; }
            let (mut m, mut e) = (vec![Mode::default(); k.nmodes as usize], vec![0u32; k.nenc as usize]);
            let mut q = Connecteur { id, modes: m.as_mut_ptr() as u64, enc: e.as_mut_ptr() as u64, nmodes: k.nmodes, nenc: k.nenc, ..Default::default() };
            if ioc(fd, 0xA7, &mut q) != 0 { continue; }
            let mode = *m.iter().find(|m| m.typ & 8 != 0).or(m.first())?;
            let mut crtc = 0;
            if q.enc_id != 0 { let mut x = Encodeur { id: q.enc_id, ..Default::default() }; if ioc(fd, 0xA6, &mut x) == 0 { crtc = x.crtc; } }
            if crtc == 0 {
                for i in &e { let mut x = Encodeur { id: *i, ..Default::default() }; if ioc(fd, 0xA6, &mut x) == 0 { if let Some(n) = (0..cr.len()).find(|n| x.possibles >> n & 1 == 1) { crtc = cr[n]; break; } } }
            }
            if crtc == 0 { crtc = *cr.first()?; }
            let (w, h) = (mode.h[0] as i32, mode.v[0] as i32);
            let total = mode.h[3] as u64 * mode.v[3] as u64;
            let hz = if mode.clock > 0 && total > 0 { mode.clock as f64 * 1000.0 / total as f64 } else { mode.vrefresh as f64 };
            let hz = if (20.0..=240.0).contains(&hz) { hz } else { 60.0 };
            let pilote = fs::read_link(format!("/sys/class/drm/{c}/device/driver")).ok().and_then(|p| p.file_name().map(|n| n.to_string_lossy().into_owned())).unwrap_or_default();
            let mut s = Ecran { fd: f.into(), crtc, conn: id, mode, largeur: w, hauteur: h, mm: (q.mmw as i32, q.mmh as i32), periode: (1e9 / hz) as i64, echange: false, pilote, tampons: vec![], fbs: vec![], affiche: 0, libre: Arc::default(), allume: false, en_attente: false, flips: true, direct: false, virtuel: false, dernier: 0, suivies: 0, manquees: 0, reserve: 0, calme: 0, internes: 0, sautees: 0, vue: 0, vues: 0, trous: 0, phase: 0, arrivee: 0 };
            s.virtuel = ["virtio", "vmwgfx", "bochs", "vbox", "qxl", "cirrus", "hyperv"].iter().any(|v| s.pilote.contains(v));
            // XBGR evite une permutation par pixel ; sinon XRGB, accepte partout
            if !s.creer(XBGR) || !s.montrer(0) { s.tampons.clear(); s.echange = true; if !s.creer(XRGB) || !s.montrer(0) { trace(&format!("{c} : affichage refuse")); return None; } }
            s.allume = true;
            // simpledrm recopie tout l'ecran a chaque PAGE_FLIP : on dessine dans l'image affichee et on ne signale que les zones changees
            s.direct = s.pilote.contains("simple");
            { let mut l = verrou(&s.libre.0); *l = Libre { libres: (1..IMAGES).collect(), direct: s.direct.then_some(0), allume: true, refaire: false }; }
            s.fbs = s.tampons.iter().map(|t| t.fb).collect();
            trace(&format!("ecran {c} ({}) {w}x{h} a {hz:.1} Hz, permutation {}", s.pilote, s.echange));
            return Some(s);
        }
        None
    }
    fn creer(&mut self, format: u32) -> bool {
        let fd = self.fd.as_raw_fd();
        for _ in 0..IMAGES {
            let mut c = Creer { w: self.largeur as u32, h: self.hauteur as u32, bpp: 32, ..Default::default() };
            if ioc(fd, 0xB2, &mut c) != 0 { return false; }
            let mut f = Fb2 { w: c.w, h: c.h, format, handles: [c.handle, 0, 0, 0], pitches: [c.pitch, 0, 0, 0], ..Default::default() };
            let mut m = Mapper { handle: c.handle, ..Default::default() };
            if ioc(fd, 0xB8, &mut f) != 0 || ioc(fd, 0xB3, &mut m) != 0 { return false; }
            let b = unsafe { libc::mmap64(ptr::null_mut(), c.size as usize, libc::PROT_READ | libc::PROT_WRITE, libc::MAP_SHARED, fd, m.offset as i64) };
            if b == libc::MAP_FAILED { return false; }
            unsafe { ptr::write_bytes(b as *mut u8, 0, c.size as usize) };
            self.tampons.push(Tampon { fb: f.id, pas: c.pitch as usize / 4, base: b as *mut u32, retard: vec![] });
        }
        true
    }
    fn montrer(&mut self, i: usize) -> bool {
        let mut k = self.conn;
        let mut c = Crtc { conns: &mut k as *mut u32 as u64, nconns: 1, id: self.crtc, fb: if self.fbs.is_empty() { self.tampons[i].fb } else { self.fbs[i] }, valide: 1, mode: self.mode, ..Default::default() };
        let r = ioc(self.fd.as_raw_fd(), 0xA2, &mut c);
        if r != 0 { trace(&format!("SETCRTC : erreur {}", -r)); }
        r == 0
    }
    fn attendre(&mut self) {
        if !self.en_attente { return; }
        let mut p = libc::pollfd { fd: self.fd.as_raw_fd(), events: libc::POLLIN, revents: 0 };
        if unsafe { libc::poll(&mut p, 1, 200) } > 0 {
            let mut b = [0u8; 256];
            let n = unsafe { libc::read(p.fd, b.as_mut_ptr() as *mut c_void, b.len()) };
            // heure exacte a laquelle l'ecran a pris l'image, donnee par la carte graphique
            if n >= 32 && b[0] == 2 { let v = |i: usize| u32::from_ne_bytes(b[i..i + 4].try_into().unwrap()) as i64; self.vue = v(16) * 1_000_000_000 + v(20) * 1000; }
        }
        self.en_attente = false;
    }
    pub fn alimenter(&mut self, marche: bool) {
        self.attendre();
        if !marche && self.allume {
            let mut c = Crtc { id: self.crtc, ..Default::default() };
            ioc(self.fd.as_raw_fd(), 0xA2, &mut c);
        } else if marche && !self.allume {
            self.montrer(self.affiche);
        }
        self.allume = marche;
        verrou(&self.libre.0).allume = marche;
        self.libre.1.notify_all();
    }
    pub fn peintre(&mut self) -> Peintre { Peintre { tampons: std::mem::take(&mut self.tampons), echange: self.echange, tout: Rect { gauche: 0, haut: 0, droite: self.largeur, bas: self.hauteur }, libre: self.libre.clone() } }
    pub fn cadence(&self) -> String { format!("{} images de mouvement, {} manquees, reserve {}, interface {} images dont {} en retard, ecran {} images controlees dont {} trous", self.suivies, self.manquees, self.reserve, self.internes, self.sautees, self.vues, self.trous) }
    /// Choisit l'instant d'affichage. Pendant un mouvement, chaque image suit la precedente d'exactement un battement.
    /// Si la machine a manque une image, on garde ensuite une image de reserve : un retard passager ne se voit plus.
    /// Une petite zone (souris) hors mouvement part tout de suite.
    /// Premier instant, apres `m`, ou l'ecran peut changer d'image.
    pub fn prochain_battement(&self, m: i64) -> i64 { if m < self.dernier + self.periode { self.dernier + self.periode } else { battement(m, self.periode, self.phase) } }
    fn rythme(&mut self, zones: &[Rect], arrivee: i64, rang: u32, temps: &[i64; 5]) {
        let aire: i64 = zones.iter().map(|r| (r.droite - r.gauche) as i64 * (r.bas - r.haut) as i64).sum();
        let (m, per) = (maintenant(), self.periode);
        if (rang == REPONSE || rang == 0 && aire < 40_000) && m >= self.dernier + per { return; }
        let tot = battement(m, per, self.phase);
        let rang = if rang == REPONSE { 0 } else { rang };
        // mouvement de l'interface : les images suivantes sont dessinees d'avance, la premiere n'a pas a attendre
        let t = if rang > 0 { let t = if m < self.dernier + per { self.dernier + per } else { tot }; self.internes += 1; if rang > 1 && t != self.dernier + per { self.sautees += 1; let d = |i: usize| (m - temps[i]) / 1000; trace(&format!("image {rang} en retard de {} us ; avant : image libre {}, etat {}, dessin {} a {} (calcul {} us)", (m - self.dernier - per) / 1000, d(0), d(1), d(2), d(3), temps[4] / 1000)); } t }
            else { prochain(tot, m, self.dernier, per, arrivee - self.arrivee, self.reserve) };
        if rang > 0 {} else if t == self.dernier + per {
            self.suivies += 1;
            // la reserve n'est rendue qu'apres une longue periode ou elle n'aurait servi a rien
            if self.reserve == 1 { if t - m > per + per / 5 { self.calme += 1; if self.calme > 1000 { self.reserve = 0; } } else { self.calme = 0; } }
        } else if arrivee - self.arrivee < per * 3 / 2 { self.suivies += 1; self.manquees += 1; self.calme = 0; self.reserve = 1; }
        self.dernier = t;
        self.arrivee = arrivee;
        // vrai ecran : l'image demandee apparait au battement suivant, on la demande donc un battement plus tot
        let a = if self.virtuel { t } else { t - per + per / 16 };
        if a <= m { return; }
        dormir(a);
    }
    /// Affiche l'image dessinee, puis libere celle qu'elle remplace.
    pub fn envoyer(&mut self, t: &Toile, zones: &[Rect], arrivee: i64, rang: u32, temps: &[i64; 5]) {
        let i = t.i;
        if self.direct {
            // le noyau reprend l'ecran de force quand une console repasse en mode texte : dans ce cas on le reprend
            let mut q = Crtc { id: self.crtc, ..Default::default() };
            if ioc(self.fd.as_raw_fd(), 0xA1, &mut q) == 0 && q.fb != self.fbs[i] { trace("ecran repris a la console"); self.montrer(i); return; }
            let mut c: Vec<[u16; 4]> = t.zones.iter().filter(|r| !r.vide()).map(|r| [r.gauche as u16, r.haut as u16, r.droite as u16, r.bas as u16]).collect();
            if c.is_empty() { return; }
            c.truncate(256);
            let mut s = Sale { fb: self.fbs[i], n: c.len() as u32, clips: c.as_mut_ptr() as u64, ..Default::default() };
            let r = ioc(self.fd.as_raw_fd(), 0xB1, &mut s);
            if r == 0 { return; }
            trace(&format!("DIRTYFB : erreur {}, passage a PAGE_FLIP", -r));
            self.direct = false;
            self.affiche = i;
            { let mut l = verrou(&self.libre.0); l.direct = None; l.refaire = true; l.libres = (0..self.fbs.len()).filter(|j| *j != i).collect(); }
            self.libre.1.notify_all();
            self.montrer(i);
            return;
        }
        self.rythme(zones, arrivee, rang, temps);
        if self.flips && self.virtuel {
            // ecran virtuel : affichage fait ici meme, sans passer par une tache peu prioritaire du noyau
            if !self.montrer(i) { self.virtuel = false; }
        } else if self.flips {
            let mut f = Flip { crtc: self.crtc, fb: self.fbs[i], flags: 1, ..Default::default() };
            let r = ioc(self.fd.as_raw_fd(), 0xB0, &mut f);
            if r == 0 { let avant = std::mem::take(&mut self.vue); self.en_attente = true; self.attendre(); /* la suite se regle sur l'heure ou l'ecran a vraiment change d'image */ if self.vue > 0 { self.phase = self.vue % self.periode; self.dernier = self.vue; } if rang > 1 && rang != REPONSE && avant > 0 && self.vue > 0 { self.vues += 1; if self.vue - avant > self.periode * 3 / 2 { self.trous += 1; trace(&format!("ecran : image {rang} montree {:.1} ms apres la precedente", (self.vue - avant) as f64 / 1e6)); } } } else if r == -libc::EBUSY { self.montrer(i); } else { trace(&format!("PAGE_FLIP : erreur {}, passage a SETCRTC", -r)); self.flips = false; }
        }
        if !self.flips {
            self.montrer(i);
            let mut s = Sale { fb: self.fbs[i], ..Default::default() };
            ioc(self.fd.as_raw_fd(), 0xB1, &mut s);
        }
        let avant = std::mem::replace(&mut self.affiche, i);
        if avant != i { verrou(&self.libre.0).libres.push(avant); self.libre.1.notify_all(); }
    }
}
/// Rang d'une image ou seul le contenu d'un panneau de HALK change (lettre tapee, survol) : une reponse a un geste, jamais retenue.
pub const REPONSE: u32 = u32::MAX;
/// Premier battement de l'ecran apres l'instant `m`.
fn battement(m: i64, per: i64, phase: i64) -> i64 { m - (m - phase).rem_euclid(per) + per }
/// Battement ou afficher une image prete a l'instant `m` (`tot` : premier battement possible, `ecart` : temps depuis la demande precedente).
fn prochain(tot: i64, m: i64, dernier: i64, per: i64, ecart: i64, reserve: i64) -> i64 {
    // le battement qui suit l'image precedente est encore devant nous : le mouvement continue sans trou
    if m < dernier + per { return dernier + per; }
    // en retard au milieu d'un mouvement : au plus vite, la suite retrouve d'elle-meme sa marge
    if ecart < per * 3 / 2 { return tot; }
    // nouveau depart
    tot + reserve * per
}
#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn battement_du_vrai_ecran() { for ph in [0, 1, 5_000_000, 16_000_000] { for m in [0i64, 3, 99_999_999, 1_234_567_890] { let t = battement(m, 16_666_666, ph); assert!(t > m && t <= m + 16_666_666 && (t - ph) % 16_666_666 == 0); } } }
    /// Avec une image de reserve, un travail irregulier (jusqu'a un battement de retard) donne un affichage parfaitement regulier.
    #[test]
    fn cadence_sans_trou() {
        let mut g = 0x5555_1234_9876_AAAAu64; let mut alea = |n: i64| { g ^= g << 13; g ^= g >> 7; g ^= g << 17; (g >> 20) as i64 % n };
        let per = 16_666_666; let mut trous = [0, 0];
        for reserve in 0..2i64 { let mut dernier = 0; let mut avant = 0; let mut base = 1_000_000_000i64;
            for _ in 0..500 { base += per * (20 + alea(40)); let mut vus = vec![];
                for k in 0..12 { let arrivee = base + k * per + 5_000_000 + alea(9_000_000); let m = (arrivee + 3_000_000 + alea(6_000_000)).max(dernier); let t = prochain(m - m % per + per, m, dernier, per, arrivee - avant, reserve); vus.push(t); dernier = t; avant = arrivee; }
                trous[reserve as usize] += vus.windows(2).filter(|w| w[1] - w[0] != per).count(); } }
        assert!(trous[0] > 100, "essai trop facile : {trous:?}"); assert_eq!(trous[1], 0);
    }
    /// Trois images prises dans un ordre quelconque : apres rattrapage, chacune est toujours a jour.
    #[test]
    fn trois_images_a_jour() {
        let mut g = 0x1234_5678_9ABC_DEF1u64; let mut alea = |n: u32| { g ^= g << 13; g ^= g >> 7; g ^= g << 17; (g >> 20) as u32 % n };
        let (w, h) = (64usize, 48usize); let mut mem = vec![vec![0u32; w * h]; 3]; let mut vrai = vec![1u32; w * h];
        let tout = Rect { gauche: 0, haut: 0, droite: w as i32, bas: h as i32 };
        let mut t: Vec<Tampon> = mem.iter_mut().map(|m| Tampon { fb: 0, pas: w, base: m.as_mut_ptr(), retard: vec![tout] }).collect();
        for tour in 2..5000u32 {
            let z: Vec<Rect> = (0..1 + alea(3)).map(|_| { let (x, y) = (alea(60) as i32, alea(44) as i32); Rect { gauche: x, haut: y, droite: (x + 1 + alea(30) as i32).min(64), bas: (y + 1 + alea(30) as i32).min(48) } }).collect();
            for q in &z { for y in q.haut..q.bas { for x in q.gauche..q.droite { vrai[y as usize * w + x as usize] = tour; } } }
            let o = rattraper(&mut t, alea(3) as usize, &z, false);
            for q in &o.zones { for y in q.haut as usize..q.bas as usize { for x in q.gauche as usize..q.droite as usize { unsafe { *o.base.add(y * w + x) = vrai[y * w + x]; } } } }
            assert!((0..w * h).all(|k| unsafe { *o.base.add(k) } == vrai[k]), "image {} en retard au tour {tour}", o.i);
        }
    }
}
