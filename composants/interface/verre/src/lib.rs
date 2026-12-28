//! Verre depoli : l'image de derriere (reduite 4 fois) est floutee, ravivee, teintee, puis recouverte du contenu deja dessine.
//! Le resultat est une image finie : le mouvement ne fait ensuite que la deplacer.
#[cfg(target_arch = "x86")]
use core::arch::x86::*;
#[cfg(target_arch = "x86_64")]
use core::arch::x86_64::*; // SSE2 : present sur tous les processeurs vises
static BRUIT: &[u8; 16384] = include_bytes!("bruit.bin");
const CASE: usize = 8;

/// Aspect du verre (theme nuit) : teinte, part de la teinte, saturation, luminosite, luminosite maximale du fond, grain.
pub struct Aspect { pub teinte: [f32; 3], pub part: f32, pub saturation: f32, pub clarte: f32, pub plafond: f32, pub plancher: f32, pub grain: f32, pub rayon: f32 }
pub const NUIT: Aspect = Aspect { teinte: [26.0, 30.0, 44.0], part: 0.56, saturation: 1.7, clarte: 1.06, plafond: 130.0, plancher: 0.0, grain: 0.0385, rayon: 12.0 };
pub const CLAIR: Aspect = Aspect { teinte: [244.0, 248.0, 253.0], part: 0.60, saturation: 1.7, clarte: 1.06, plafond: 255.0, plancher: 110.0, grain: 0.0275, rayon: 12.0 };
/// Grain du verre, commun a tous les panneaux d'un theme.
fn grain(s: &Aspect) -> &'static [u16] { static G: [std::sync::OnceLock<Vec<u16>>; 2] = [const { std::sync::OnceLock::new() }; 2];
    G[(s.plancher > 0.0) as usize].get_or_init(|| (0..128 * 128).flat_map(|i| [(BRUIT[i] as f32 * s.grain * 64.0) as u16 + (BRUIT[i] as u16 * 37 & 63); 4]).collect()) }

/// `l` x `h` : surface avec son ombre. `x, y, pl, ph` : le panneau de verre dedans. `dessus` : contenu, arete et ombre, premultiplies.
pub struct Panneau { pub l: usize, pub h: usize, pub x: usize, pub y: usize, pub pl: usize, pub ph: usize, pub ecran: (u32, u32), dessus: Vec<u32>, cases: Vec<__m128>, tmp: Vec<__m128>, lignes: [Vec<u16>; 2], pleins: Vec<Vec<(u16, u16)>>, coin: Vec<u32> }
impl Panneau {
    /// Fichier : 8 entiers (position a l'ecran, surface, panneau), puis les pixels.
    pub fn lit(o: &[u8]) -> Option<Panneau> {
        let e = |i: usize| o.get(i * 4..i * 4 + 4).map(|b| u32::from_le_bytes(b.try_into().unwrap()) as usize);
        let (ex, ey, l, h, x, y, pl, ph) = (e(0)?, e(1)?, e(2)?, e(3)?, e(4)?, e(5)?, e(6)?, e(7)?);
        if l > 4096 || h > 4096 || x + pl > l || y + ph > h || pl < 32 || ph < 32 || o.len() != 32 + l * h * 4 { return None }
        let dessus = o[32..].chunks_exact(4).map(|b| u32::from_le_bytes(b.try_into().unwrap())).collect();
        let dessus: Vec<u32> = dessus;
        let pleins = morceaux(&dessus, l, x, y, pl, ph);
        let n = pl.div_ceil(CASE) * ph.div_ceil(CASE); let r = NUIT.rayon as usize;
        // part du verre dans le coin arrondi, 0 a 256
        let coin = (0..r * r).map(|i| { let (dx, dy) = (NUIT.rayon - (i % r) as f32 - 0.5, NUIT.rayon - (i / r) as f32 - 0.5); ((NUIT.rayon + 0.5 - (dx * dx + dy * dy).sqrt()).clamp(0.0, 1.0) * 256.0) as u32 }).collect();
        Some(Panneau { l, h, x, y, pl, ph, ecran: (ex as u32, ey as u32), dessus, cases: vec![unsafe { _mm_setzero_ps() }; n], tmp: vec![unsafe { _mm_setzero_ps() }; n], lignes: [vec![0; (pl + 8) * 4], vec![0; (pl + 8) * 4]], pleins, coin })
    }
    /// Panneau vide de contenu. `None` si les dimensions sont incoherentes.
    pub fn nouveau(l: usize, h: usize, x: usize, y: usize, pl: usize, ph: usize) -> Option<Panneau> {
        if l > 4096 || h > 4096 || l * h > 4 << 20 { return None }
        let mut o = vec![0u8; 32 + l * h * 4]; for (d, v) in o.chunks_exact_mut(4).zip([0, 0, l, h, x, y, pl, ph]) { d.copy_from_slice(&(v as u32).to_le_bytes()) } Panneau::lit(&o)
    }
    /// Nombre de cases de 8 x 8 points, en largeur et en hauteur.
    pub fn grille(&self) -> (usize, usize) { (self.pl.div_ceil(CASE), self.ph.div_ceil(CASE)) }
    /// Fond du verre a partir de la somme des points de chaque case (64 points, R V B).
    pub fn fond(&mut self, sommes: &[[u32; 3]], s: &Aspect) {
        for (c, q) in self.cases.iter_mut().zip(sommes) { *c = unsafe { _mm_set_ps(0.0, q[2] as f32 / 16.0, q[1] as f32 / 16.0, q[0] as f32 / 16.0) } }
        self.adoucit(s)
    }
    /// Taille de l'image de derriere attendue, et zone de l'ecran qu'elle couvre (gauche, haut, largeur, hauteur).
    pub fn prise(&self) -> (usize, usize, [usize; 4]) { let (a, b) = (self.pl.div_ceil(CASE), self.ph.div_ceil(CASE)); (a * 2, b * 2, [self.ecran.0 as usize + self.x, self.ecran.1 as usize + self.y, a * CASE, b * CASE]) }
    /// `fond` : octets R V B x, `pas` pixels par ligne, aux dimensions de `prise`.
    pub fn peint(&mut self, fond: &[u32], pas: usize, dst: &mut [u32], pas_dst: usize, s: &Aspect) { self.floute(fond, pas, s); self.compose(dst, pas_dst, s) }
    /// Nouveau contenu, aux dimensions de la surface.
    pub fn contenu(&mut self, px: &[u32], pas: usize) { self.change(px, pas, |_| ()) }
    /// Nouveau contenu ; signale chaque ligne qui differe de l'ancien.
    pub fn change(&mut self, px: &[u32], pas: usize, mut dire: impl FnMut(usize)) {
        assert!(pas >= self.l && px.len() >= pas * (self.h - 1) + self.l);
        for (y, (d, s)) in self.dessus.chunks_exact_mut(self.l).zip(px.chunks(pas)).enumerate() { if *d != s[..self.l] { d.copy_from_slice(&s[..self.l]); dire(y);
            if y >= self.y && y < self.y + self.ph { self.pleins[y - self.y] = morceaux(d, self.l, self.x, 0, self.pl, 1).swap_remove(0) } } }
    }
    pub fn floute(&mut self, fond: &[u32], pas: usize, s: &Aspect) {
        let (cl, ch) = (self.pl.div_ceil(CASE), self.ph.div_ceil(CASE));
        assert!(pas >= cl * 2 && fond.len() >= pas * (ch * 2 - 1) + cl * 2);
        unsafe {
            let z = _mm_setzero_si128();
            for y in 0..ch { let (p, q) = (&fond[y * 2 * pas..][..cl * 2], &fond[(y * 2 + 1) * pas..][..cl * 2]);
                for ((d, a), b) in self.cases[y * cl..][..cl].iter_mut().zip(p.chunks_exact(2)).zip(q.chunks_exact(2)) {
                    let t = _mm_add_epi16(_mm_unpacklo_epi8(_mm_loadl_epi64(a.as_ptr() as _), z), _mm_unpacklo_epi8(_mm_loadl_epi64(b.as_ptr() as _), z));
                    *d = _mm_cvtepi32_ps(_mm_unpacklo_epi16(_mm_add_epi16(t, _mm_srli_si128(t, 8)), z)); } }
            }
        self.adoucit(s)
    }
    fn adoucit(&mut self, s: &Aspect) {
        let (cl, ch) = self.grille();
        unsafe {
            for _ in 0..3 { boite(&self.cases, &mut self.tmp, cl, ch); boite(&self.tmp, &mut self.cases, ch, cl); }
            // les six passes de 9 cases et les 4 points ajoutes sont divises en une fois
            let (div, sat, max, haut) = (_mm_set1_ps(1.0 / (4.0 * 531441.0)), _mm_set1_ps(s.saturation), _mm_set1_ps(255.0), _mm_set1_ps(64.0)); let poids = _mm_set_ps(0.0, 0.072, 0.715, 0.213); let clarte = _mm_set1_ps(s.clarte);
            let lum = |v: __m128| { let t = _mm_mul_ps(v, poids); let t = _mm_add_ps(t, _mm_movehl_ps(t, t)); _mm_add_ss(t, _mm_shuffle_ps(t, t, 1)) };
            for c in &mut self.cases {
                let v = _mm_mul_ps(*c, div); let l = lum(v); let l = _mm_shuffle_ps(l, l, 0);
                let mut v = _mm_min_ps(_mm_max_ps(_mm_mul_ps(_mm_add_ps(l, _mm_mul_ps(_mm_sub_ps(v, l), sat)), clarte), _mm_setzero_ps()), max);
                let l = _mm_cvtss_f32(lum(v)); if l > s.plafond { v = _mm_mul_ps(v, _mm_set1_ps(s.plafond / l)) } else if l < s.plancher { v = _mm_min_ps(_mm_add_ps(v, _mm_set1_ps(s.plancher - l)), max) }
                *c = _mm_mul_ps(v, haut);
            }
        }
    }
    /// Verre et contenu dans `dst`, a partir du flou deja calcule.
    pub fn compose(&mut self, dst: &mut [u32], pas_dst: usize, s: &Aspect) { self.compose_lignes(dst, pas_dst, s, 0..self.h, |_| true) }
    /// Seulement les lignes voulues.
    pub fn compose_lignes(&mut self, dst: &mut [u32], pas_dst: usize, s: &Aspect, lignes: core::ops::Range<usize>, mut veut: impl FnMut(usize) -> bool) {
        let (cl, ch) = (self.pl.div_ceil(CASE), self.ph.div_ceil(CASE)); assert!(pas_dst >= self.l && dst.len() >= pas_dst * (self.h - 1) + self.l);
        // sortie = fond * (1 - part) * (1 - grain) + teinte * part * (1 - grain) + bruit * grain
        let g = 1.0 - s.grain; let garde = ((1.0 - s.part) * g * 65536.0) as u16;
        let base: [u16; 4] = [s.teinte[0], s.teinte[1], s.teinte[2], 0.0].map(|t| (t * s.part * g * 64.0) as u16);
        let bruit = grain(s); let r = s.rayon as usize; let mut prete = [usize::MAX; 2];
        for y in lignes.start..lignes.end.min(self.h) {
            if !veut(y) { continue }
            let (o, d) = (&self.dessus[y * self.l..][..self.l], &mut dst[y * pas_dst..][..self.l]);
            if y < self.y || y >= self.y + self.ph { d.copy_from_slice(o); continue }
            let v = y - self.y; let q = (v + CASE / 2).max(CASE) - CASE; let (a, f) = ((q / CASE).min(ch - 1), if v < CASE / 2 { 0 } else { q % CASE });
            for (n, w) in [a, (a + 1).min(ch - 1)].into_iter().enumerate() { if prete[n] != w { if n == 0 && prete[1] == w { self.lignes.swap(0, 1); prete.swap(0, 1); } else { unsafe { etale(&self.cases[w * cl..][..cl], &mut self.lignes[n], self.pl) } prete[n] = w; } } }
            d[..self.x].copy_from_slice(&o[..self.x]); d[self.x + self.pl..].copy_from_slice(&o[self.x + self.pl..]);
            let w = &mut d[self.x..self.x + self.pl];
            unsafe { ligne(&self.lignes[0], &self.lignes[1], f as i16, garde, base, &bruit[(v & 127) * 512..][..512], w) }
            let k = if v < r { Some(v) } else if v >= self.ph - r { Some(self.ph - 1 - v) } else { None };
            if let Some(k) = k { for i in 0..r { let m = self.coin[k * r + i]; for j in [i, self.pl - 1 - i] { w[j] = attenue(w[j], m) } } }
            // le contenu n'occupe qu'une petite partie du verre : on ne touche que ces morceaux
            for &(a, b) in &self.pleins[v] { let (a, b) = (a as usize, b as usize); unsafe { pose(&mut w[a..b], &o[self.x + a..self.x + b]) } }
        }
    }
}
/// Morceaux de chaque ligne du panneau ou il y a quelque chose a poser sur le verre.
fn morceaux(dessus: &[u32], l: usize, x: usize, y: usize, pl: usize, ph: usize) -> Vec<Vec<(u16, u16)>> {
    (0..ph).map(|v| { let q = &dessus[(y + v) * l + x..][..pl]; let mut t: Vec<(u16, u16)> = vec![];
        for (i, b) in q.chunks(8).enumerate() { if b.iter().fold(0, |a, p| a | p) != 0 { let (a, f) = ((i * 8) as u16, (i * 8 + b.len()) as u16); match t.last_mut() { Some(d) if d.1 == a => d.1 = f, _ => t.push((a, f)) } } } t }).collect()
}
/// Somme des points de chaque case de 8 x 8 a partir de x, y ; hors de l'image, le bord est repete.
pub fn sommes(im: &[u32], l: usize, h: usize, pas: usize, x: i32, y: i32, (cl, ch): (usize, usize)) -> Vec<[u32; 3]> {
    let mut s = vec![[0u32; 3]; cl * ch]; let borne = |v: i32, n: usize| v.clamp(0, n as i32 - 1) as usize;
    for j in 0..ch * CASE { let q = &im[borne(y + j as i32, h) * pas..][..l]; for i in 0..cl * CASE { let p = q[borne(x + i as i32, l)]; let o = &mut s[j / CASE * cl + i / CASE]; for (c, o) in o.iter_mut().enumerate() { *o += p >> (8 * c) & 255 } } } s
}
/// Pose une ligne premultipliee par-dessus une autre.
pub fn superpose(d: &mut [u32], o: &[u32]) { unsafe { pose(d, o) } }
fn attenue(p: u32, k: u32) -> u32 { ((p & 0xFF00FF) * k >> 8 & 0xFF00FF) | ((p >> 8 & 0xFF00FF) * k & 0xFF00FF00) }
/// Somme glissante sur 9 cases dans un sens, et ecrit l'image tournee : deux passes la remettent droite.
unsafe fn boite(s: &[__m128], d: &mut [__m128], l: usize, h: usize) {
    assert!(s.len() >= l * h && d.len() >= l * h);
    for y in 0..h { let q = &s[y * l..][..l]; let mut t = _mm_mul_ps(q[0], _mm_set1_ps(5.0)); for i in 1..=4 { t = _mm_add_ps(t, q[i.min(l - 1)]) }
        for x in 0..l { *d.get_unchecked_mut(x * h + y) = t; t = _mm_add_ps(t, _mm_sub_ps(q[(x + 5).min(l - 1)], q[x.saturating_sub(4)])) } }
}
/// Agrandit une ligne de cases a la largeur du panneau.
unsafe fn etale(s: &[__m128], d: &mut [u16], n: usize) {
    let mut x = 0; assert!(d.len() >= (n + 1) * 4); let fin = s.len() - 1;
    let mut met = |x: usize, v: __m128| { let i = _mm_cvttps_epi32(v); _mm_storel_epi64(d.as_mut_ptr().add(x * 4) as _, _mm_packs_epi32(i, i)) };
    while x < CASE / 2 && x < n { met(x, s[0]); x += 1 }
    for a in 0..s.len() { let (p, q) = (s[a], s[(a + 1).min(fin)]); let pas = _mm_mul_ps(_mm_sub_ps(q, p), _mm_set1_ps(1.0 / CASE as f32)); let mut v = _mm_add_ps(p, _mm_mul_ps(pas, _mm_set1_ps(0.5)));
        for _ in 0..CASE { if x >= n { return } met(x, v); v = _mm_add_ps(v, pas); x += 1 } }
}
unsafe fn ligne(a: &[u16], b: &[u16], f: i16, garde: u16, base: [u16; 4], grain: &[u16], d: &mut [u32]) {
    let (f1, k) = (_mm_set1_epi16(f * 4096), _mm_set1_epi16(garde as i16)); let opaque = _mm_set1_epi32(0xFF00_0000u32 as i32);
    let t = _mm_set_epi16(base[3] as i16, base[2] as i16, base[1] as i16, base[0] as i16, base[3] as i16, base[2] as i16, base[1] as i16, base[0] as i16);
    assert!(a.len() >= (d.len() + 3) / 4 * 16 && b.len() >= (d.len() + 3) / 4 * 16 && grain.len() == 512);
    let un = |i: usize, x: usize| { let (p, q) = (_mm_loadu_si128(a.as_ptr().add(i) as _), _mm_loadu_si128(b.as_ptr().add(i) as _));
        // l'arrondi vers le bas peut passer sous zero sur un fond tres sombre
        let p = _mm_max_epi16(_mm_add_epi16(p, _mm_slli_epi16(_mm_mulhi_epi16(_mm_sub_epi16(q, p), f1), 1)), _mm_setzero_si128());
        let g = _mm_loadu_si128(grain.as_ptr().add((x & 127) * 4) as _);
        _mm_srli_epi16(_mm_add_epi16(_mm_add_epi16(_mm_mulhi_epu16(p, k), t), g), 6) };
    let mut x = 0; let n = d.len();
    while x < n { let r = _mm_or_si128(_mm_packus_epi16(un(x * 4, x), un(x * 4 + 8, x + 2)), opaque);
        if x + 4 <= n { _mm_storeu_si128(d.as_mut_ptr().add(x) as _, r) } else { let mut q = [0u32; 4]; _mm_storeu_si128(q.as_mut_ptr() as _, r); d[x..].copy_from_slice(&q[..n - x]) } x += 4 }
}
/// Pose `o` par-dessus `d` (premultiplies). La ou `d` est opaque, il le reste.
unsafe fn pose(d: &mut [u32], o: &[u32]) {
    let n = d.len().min(o.len()); let (z, c, op) = (_mm_setzero_si128(), _mm_set1_epi16(256), _mm_set1_epi32(0xFF00_0000u32 as i32)); let mut x = 0;
    while x + 4 <= n { let v = _mm_loadu_si128(o.as_ptr().add(x) as _); let w = _mm_loadu_si128(d.as_ptr().add(x) as _);
        let a = _mm_srli_epi32(v, 24); let a = _mm_add_epi32(a, _mm_srli_epi32(a, 7)); let a = _mm_or_si128(a, _mm_slli_epi32(a, 16));
        let m = |p, a| _mm_srli_epi16(_mm_mullo_epi16(p, _mm_sub_epi16(c, a)), 8);
        let r = _mm_adds_epu8(v, _mm_packus_epi16(m(_mm_unpacklo_epi8(w, z), _mm_unpacklo_epi32(a, a)), m(_mm_unpackhi_epi8(w, z), _mm_unpackhi_epi32(a, a))));
        // l'arrondi du melange peut perdre 1 sur 255
        let plein = _mm_cmpeq_epi32(_mm_and_si128(w, op), op); _mm_storeu_si128(d.as_mut_ptr().add(x) as _, _mm_or_si128(r, _mm_and_si128(plein, op))); x += 4 }
    while x < n { let a = o[x] >> 24; let q = d[x]; d[x] = o[x].wrapping_add(attenue(q, 256 - (a + (a >> 7)))) | if q >> 24 == 255 { 0xFF00_0000 } else { 0 }; x += 1 }
}
