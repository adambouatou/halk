//! Verre depoli : l'image de derriere (reduite 4 fois) est floutee, ravivee, teintee, puis recouverte du contenu deja dessine.
//! Le resultat est une image finie : le mouvement ne fait ensuite que la deplacer.
#[cfg(target_os = "android")]
mod jni_android;
use core::arch::x86_64::*; // SSE2 : present sur tous les processeurs 64 bits
static BRUIT: &[u8; 16384] = include_bytes!("bruit.bin");
const CASE: usize = 8;

/// Aspect du verre (theme nuit) : teinte, part de la teinte, saturation, luminosite, luminosite maximale du fond, grain.
pub struct Aspect { pub teinte: [f32; 3], pub part: f32, pub saturation: f32, pub clarte: f32, pub plafond: f32, pub grain: f32, pub rayon: f32 }
pub const NUIT: Aspect = Aspect { teinte: [26.0, 30.0, 44.0], part: 0.56, saturation: 1.7, clarte: 1.06, plafond: 130.0, grain: 0.0385, rayon: 12.0 };

/// `l` x `h` : surface avec son ombre. `x, y, pl, ph` : le panneau de verre dedans. `dessus` : contenu, arete et ombre, premultiplies.
pub struct Panneau { pub l: usize, pub h: usize, pub x: usize, pub y: usize, pub pl: usize, pub ph: usize, pub ecran: (u32, u32), dessus: Vec<u32>, cases: Vec<[f32; 3]>, tmp: Vec<[f32; 3]>, lignes: [Vec<u16>; 2], sortie: Vec<u32>, coin: Vec<u32> }
impl Panneau {
    /// Fichier : 8 entiers (position a l'ecran, surface, panneau), puis les pixels.
    pub fn lit(o: &[u8]) -> Option<Panneau> {
        let e = |i: usize| o.get(i * 4..i * 4 + 4).map(|b| u32::from_le_bytes(b.try_into().unwrap()) as usize);
        let (ex, ey, l, h, x, y, pl, ph) = (e(0)?, e(1)?, e(2)?, e(3)?, e(4)?, e(5)?, e(6)?, e(7)?);
        if l > 4096 || h > 4096 || x + pl > l || y + ph > h || pl < 32 || ph < 32 || o.len() != 32 + l * h * 4 { return None }
        let dessus = o[32..].chunks_exact(4).map(|b| u32::from_le_bytes(b.try_into().unwrap())).collect();
        let n = pl.div_ceil(CASE) * ph.div_ceil(CASE); let r = NUIT.rayon as usize;
        // part du verre dans le coin arrondi, 0 a 256
        let coin = (0..r * r).map(|i| { let (dx, dy) = (NUIT.rayon - (i % r) as f32 - 0.5, NUIT.rayon - (i / r) as f32 - 0.5); ((NUIT.rayon + 0.5 - (dx * dx + dy * dy).sqrt()).clamp(0.0, 1.0) * 256.0) as u32 }).collect();
        Some(Panneau { l, h, x, y, pl, ph, ecran: (ex as u32, ey as u32), dessus, cases: vec![[0.0; 3]; n], tmp: vec![[0.0; 3]; n], lignes: [vec![0; (pl + 8) * 4], vec![0; (pl + 8) * 4]], sortie: vec![0; pl + 8], coin })
    }
    /// Taille de l'image de derriere attendue, et zone de l'ecran qu'elle couvre (gauche, haut, largeur, hauteur).
    pub fn prise(&self) -> (usize, usize, [usize; 4]) { let (a, b) = (self.pl.div_ceil(CASE), self.ph.div_ceil(CASE)); (a * 2, b * 2, [self.ecran.0 as usize + self.x, self.ecran.1 as usize + self.y, a * CASE, b * CASE]) }
    /// `fond` : octets R V B x, `pas` pixels par ligne, aux dimensions de `prise`.
    pub fn peint(&mut self, fond: &[u32], pas: usize, dst: &mut [u32], pas_dst: usize, s: &Aspect) {
        let (cl, ch) = (self.pl.div_ceil(CASE), self.ph.div_ceil(CASE));
        assert!(pas >= cl * 2 && fond.len() >= pas * (ch * 2 - 1) + cl * 2 && pas_dst >= self.l && dst.len() >= pas_dst * (self.h - 1) + self.l);
        for y in 0..ch { for x in 0..cl {
            let mut t = [0u32; 3];
            for (j, i) in [(0, 0), (0, 1), (1, 0), (1, 1)] { let p = fond[(y * 2 + j) * pas + x * 2 + i]; for c in 0..3 { t[c] += p >> (8 * c) & 255 } }
            self.cases[y * cl + x] = t.map(|v| v as f32 / 4.0);
        } }
        for _ in 0..3 { boite(&self.cases, &mut self.tmp, cl, ch); boite(&self.tmp, &mut self.cases, ch, cl); }
        for c in &mut self.cases {
            let l = 0.213 * c[0] + 0.715 * c[1] + 0.072 * c[2];
            let mut v = c.map(|q| ((l + (q - l) * s.saturation) * s.clarte).clamp(0.0, 255.0));
            let l = 0.213 * v[0] + 0.715 * v[1] + 0.072 * v[2];
            if l > s.plafond { v = v.map(|q| q * s.plafond / l) }
            *c = v.map(|q| q * 64.0);
        }
        // sortie = fond * (1 - part) * (1 - grain) + teinte * part * (1 - grain) + bruit * grain
        let g = 1.0 - s.grain; let garde = ((1.0 - s.part) * g * 65536.0) as u16;
        let base: [u16; 4] = [s.teinte[0], s.teinte[1], s.teinte[2], 0.0].map(|t| (t * s.part * g * 64.0) as u16);
        let grain: [u16; 256] = std::array::from_fn(|i| (i as f32 * s.grain * 64.0) as u16 + (i as u16 * 37 & 63)); // le reste adoucit les degrades
        let r = s.rayon as usize; let mut prete = [usize::MAX; 2];
        for y in 0..self.h {
            let (o, d) = (&self.dessus[y * self.l..][..self.l], &mut dst[y * pas_dst..][..self.l]);
            if y < self.y || y >= self.y + self.ph { d.copy_from_slice(o); continue }
            let v = y - self.y; let q = (v + CASE / 2).max(CASE) - CASE; let (a, f) = ((q / CASE).min(ch - 1), if v < CASE / 2 { 0 } else { q % CASE });
            for (n, w) in [a, (a + 1).min(ch - 1)].into_iter().enumerate() { if prete[n] != w { if n == 0 && prete[1] == w { self.lignes.swap(0, 1); prete.swap(0, 1); } else { etale(&self.cases[w * cl..][..cl], &mut self.lignes[n], self.pl); prete[n] = w; } } }
            unsafe { ligne(&self.lignes[0], &self.lignes[1], f as i16, garde, base, &grain, &BRUIT[(v & 127) * 128..][..128], &mut self.sortie[..self.pl]) }
            let w = &mut self.sortie[..self.pl];
            let k = if v < r { Some(v) } else if v >= self.ph - r { Some(self.ph - 1 - v) } else { None };
            if let Some(k) = k { for i in 0..r { let m = self.coin[k * r + i]; for j in [i, self.pl - 1 - i] { w[j] = attenue(w[j], m) } } }
            d[..self.x].copy_from_slice(&o[..self.x]); d[self.x + self.pl..].copy_from_slice(&o[self.x + self.pl..]);
            unsafe { pose(&mut d[self.x..self.x + self.pl], w, &o[self.x..self.x + self.pl]) }
        }
    }
}
fn attenue(p: u32, k: u32) -> u32 { ((p & 0xFF00FF) * k >> 8 & 0xFF00FF) | ((p >> 8 & 0xFF00FF) * k & 0xFF00FF00) }
/// Moyenne glissante sur 9 cases dans un sens, et ecrit l'image tournee : deux passes la remettent droite.
fn boite(s: &[[f32; 3]], d: &mut [[f32; 3]], l: usize, h: usize) {
    for y in 0..h { let q = &s[y * l..][..l]; let mut t = q[0].map(|v| v * 5.0); for i in 1..=4 { for c in 0..3 { t[c] += q[i.min(l - 1)][c] } }
        for x in 0..l { d[x * h + y] = t.map(|v| v / 9.0); let (e, o) = (&q[(x + 5).min(l - 1)], &q[x.saturating_sub(4)]); for c in 0..3 { t[c] += e[c] - o[c] } } }
}
fn etale(s: &[[f32; 3]], d: &mut [u16], n: usize) {
    for (x, p) in d.chunks_exact_mut(4).take(n).enumerate() {
        let q = x as f32 / CASE as f32 - 0.4375; let a = q.max(0.0) as usize; let f = (q - a as f32).max(0.0); let b = (a + 1).min(s.len() - 1); let a = a.min(s.len() - 1);
        for c in 0..3 { p[c] = (s[a][c] + (s[b][c] - s[a][c]) * f) as u16 } p[3] = 0;
    }
}
unsafe fn ligne(a: &[u16], b: &[u16], f: i16, garde: u16, base: [u16; 4], grain: &[u16; 256], bruit: &[u8], d: &mut [u32]) {
    let (f1, k) = (_mm_set1_epi16(f * 4096), _mm_set1_epi16(garde as i16)); let opaque = _mm_set1_epi32(0xFF00_0000u32 as i32);
    let t = _mm_set_epi16(base[3] as i16, base[2] as i16, base[1] as i16, base[0] as i16, base[3] as i16, base[2] as i16, base[1] as i16, base[0] as i16);
    assert!(a.len() >= (d.len() + 3) / 4 * 16 && b.len() >= (d.len() + 3) / 4 * 16);
    let un = |i: usize, x: usize| { let (p, q) = (_mm_loadu_si128(a.as_ptr().add(i) as _), _mm_loadu_si128(b.as_ptr().add(i) as _));
        let p = _mm_add_epi16(p, _mm_slli_epi16(_mm_mulhi_epi16(_mm_sub_epi16(q, p), f1), 1));
        let (n, m) = (grain[bruit[x & 127] as usize] as i16, grain[bruit[(x + 1) & 127] as usize] as i16);
        _mm_srli_epi16(_mm_add_epi16(_mm_add_epi16(_mm_mulhi_epu16(p, k), t), _mm_set_epi16(m, m, m, m, n, n, n, n)), 6) };
    let mut x = 0; let n = d.len();
    while x < n { let r = _mm_or_si128(_mm_packus_epi16(un(x * 4, x), un(x * 4 + 8, x + 2)), opaque);
        if x + 4 <= n { _mm_storeu_si128(d.as_mut_ptr().add(x) as _, r) } else { let mut q = [0u32; 4]; _mm_storeu_si128(q.as_mut_ptr() as _, r); d[x..].copy_from_slice(&q[..n - x]) } x += 4 }
}
/// d = o par-dessus s (premultiplies).
unsafe fn pose(d: &mut [u32], s: &[u32], o: &[u32]) {
    let n = d.len().min(s.len()).min(o.len()); let (z, c) = (_mm_setzero_si128(), _mm_set1_epi16(256)); let mut x = 0;
    while x + 4 <= n { let (v, w) = (_mm_loadu_si128(o.as_ptr().add(x) as _), _mm_loadu_si128(s.as_ptr().add(x) as _));
        let r = if _mm_movemask_epi8(_mm_cmpeq_epi32(v, z)) == 0xFFFF { w } else {
            let a = _mm_srli_epi32(v, 24); let a = _mm_add_epi32(a, _mm_srli_epi32(a, 7)); let a = _mm_or_si128(a, _mm_slli_epi32(a, 16));
            let m = |p, a| _mm_srli_epi16(_mm_mullo_epi16(p, _mm_sub_epi16(c, a)), 8);
            _mm_adds_epu8(v, _mm_packus_epi16(m(_mm_unpacklo_epi8(w, z), _mm_unpacklo_epi32(a, a)), m(_mm_unpackhi_epi8(w, z), _mm_unpackhi_epi32(a, a)))) };
        _mm_storeu_si128(d.as_mut_ptr().add(x) as _, r); x += 4 }
    while x < n { let a = o[x] >> 24; d[x] = o[x].wrapping_add(attenue(s[x], 256 - (a + (a >> 7)))); x += 1 }
    // l'interieur doit rester opaque : l'arrondi du melange peut perdre 1 sur 255
    for (p, q) in d.iter_mut().zip(s) { if q >> 24 == 255 { *p |= 0xFF00_0000 } }
}
