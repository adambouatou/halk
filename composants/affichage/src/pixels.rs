//! Melange et copie de pixels. Ordre interne : octets R, G, B, A ; alpha premultiplie.
#[cfg(target_arch = "x86")]
use core::arch::x86::*;
#[cfg(target_arch = "x86_64")]
use core::arch::x86_64::*;

#[inline(always)]
fn div255(x: u32) -> u32 {
    (x + 128 + ((x + 128) >> 8)) >> 8
}
#[inline(always)]
fn mul(p: u32, a: u32) -> u32 {
    (0..4).fold(0, |r, i| r | (div255(((p >> (i * 8)) & 255) * a) << (i * 8)))
}
#[inline(always)]
fn sur(d: u32, s: u32) -> u32 {
    let ia = 255 - (s >> 24);
    let m = mul(d, ia);
    (0..4).fold(0, |r, i| r | ((((s >> (i * 8)) & 255) + ((m >> (i * 8)) & 255)).min(255) << (i * 8)))
}

/// dst = src par-dessus dst (src premultiplie), alpha global `pa` de 0 a 255.
pub fn melange(dst: &mut [u32], src: &[u32], pa: u32) {
    let n = dst.len().min(src.len());
    let mut i = 0;
    #[cfg(any(target_arch = "x86", target_arch = "x86_64"))]
    unsafe {
        // SSE2 : present sur tous les Atom, C0 compris
        let zero = _mm_setzero_si128();
        let c128 = _mm_set1_epi16(128);
        let c255 = _mm_set1_epi16(255);
        let vpa = _mm_set1_epi16(pa as i16);
        let m255 = |x: __m128i| {
            let t = _mm_add_epi16(x, c128);
            _mm_srli_epi16(_mm_add_epi16(t, _mm_srli_epi16(t, 8)), 8)
        };
        let amask = _mm_set1_epi32(0xFF00_0000u32 as i32);
        while i + 4 <= n {
            let mut s = _mm_loadu_si128(src.as_ptr().add(i) as *const __m128i);
            if pa < 255 {
                let l = m255(_mm_mullo_epi16(_mm_unpacklo_epi8(s, zero), vpa));
                let h = m255(_mm_mullo_epi16(_mm_unpackhi_epi8(s, zero), vpa));
                s = _mm_packus_epi16(l, h);
            }
            let a = _mm_and_si128(s, amask);
            if _mm_movemask_epi8(_mm_cmpeq_epi32(a, amask)) == 0xFFFF {
                _mm_storeu_si128(dst.as_mut_ptr().add(i) as *mut __m128i, s);
            } else if _mm_movemask_epi8(_mm_cmpeq_epi32(s, zero)) != 0xFFFF {
                let d = _mm_loadu_si128(dst.as_ptr().add(i) as *const __m128i);
                let al = |x: __m128i| _mm_shufflehi_epi16(_mm_shufflelo_epi16(x, 0xFF), 0xFF);
                let ial = _mm_sub_epi16(c255, al(_mm_unpacklo_epi8(s, zero)));
                let iah = _mm_sub_epi16(c255, al(_mm_unpackhi_epi8(s, zero)));
                let l = m255(_mm_mullo_epi16(_mm_unpacklo_epi8(d, zero), ial));
                let h = m255(_mm_mullo_epi16(_mm_unpackhi_epi8(d, zero), iah));
                let r = _mm_adds_epu8(s, _mm_packus_epi16(l, h));
                _mm_storeu_si128(dst.as_mut_ptr().add(i) as *mut __m128i, r);
            }
            i += 4;
        }
    }
    while i < n {
        dst[i] = sur(dst[i], if pa < 255 { mul(src[i], pa) } else { src[i] });
        i += 1;
    }
}

/// Alpha non premultiplie (HWC2_BLEND_MODE_COVERAGE) : premultiplie sur place.
pub fn premultiplie(l: &mut [u32]) {
    for p in l {
        let a = *p >> 24;
        if a < 255 {
            *p = (mul(*p, a) & 0x00FF_FFFF) | (a << 24);
        }
    }
}

/// Copie vers l'ecran ; `echange` permute rouge et bleu (XRGB8888).
pub fn vers_ecran(dst: &mut [u32], src: &[u32], echange: bool) {
    let n = dst.len().min(src.len());
    if !echange {
        dst[..n].copy_from_slice(&src[..n]);
        return;
    }
    let mut i = 0;
    #[cfg(any(target_arch = "x86", target_arch = "x86_64"))]
    unsafe {
        let ga = _mm_set1_epi32(0xFF00_FF00u32 as i32);
        let rb = _mm_set1_epi32(0x00FF_00FF);
        while i + 4 <= n {
            let s = _mm_loadu_si128(src.as_ptr().add(i) as *const __m128i);
            let x = _mm_and_si128(s, rb);
            let x = _mm_or_si128(_mm_slli_epi32(x, 16), _mm_srli_epi32(x, 16));
            _mm_storeu_si128(dst.as_mut_ptr().add(i) as *mut __m128i, _mm_or_si128(_mm_and_si128(s, ga), x));
            i += 4;
        }
    }
    while i < n {
        dst[i] = src[i] & 0xFF00_FF00 | (src[i] & 0xFF) << 16 | (src[i] >> 16) & 0xFF;
        i += 1;
    }
}

/// Lit un pixel d'une ligne source dans l'ordre interne.
#[inline(always)]
pub unsafe fn pixel(ligne: *const u8, x: usize, format: i32) -> u32 {
    use crate::abi::*;
    match format {
        RGBA_8888 => (ligne as *const u32).add(x).read_unaligned(),
        BGRA_8888 => {
            let p = (ligne as *const u32).add(x).read_unaligned();
            p & 0xFF00_FF00 | (p & 0xFF) << 16 | (p >> 16) & 0xFF
        }
        RGB_565 => {
            let p = (ligne as *const u16).add(x).read_unaligned() as u32;
            let (r, g, b) = (p >> 11, (p >> 5) & 63, p & 31);
            0xFF00_0000 | (b << 3 | b >> 2) << 16 | (g << 2 | g >> 4) << 8 | (r << 3 | r >> 2)
        }
        RGB_888 => {
            let q = ligne.add(x * 3);
            0xFF00_0000 | (*q.add(2) as u32) << 16 | (*q.add(1) as u32) << 8 | *q as u32
        }
        _ => (ligne as *const u32).add(x).read_unaligned() | 0xFF00_0000,
    }
}

/// Interpolation entre deux pixels, `f` de 0 a 256.
#[inline(always)]
pub fn entre(a: u32, b: u32, f: u32) -> u32 {
    let g = 256 - f;
    let rb = ((a & 0x00FF_00FF) * g + (b & 0x00FF_00FF) * f) >> 8 & 0x00FF_00FF;
    let ga = ((a >> 8 & 0x00FF_00FF) * g + (b >> 8 & 0x00FF_00FF) * f) & 0xFF00_FF00;
    rb | ga
}

/// Melange deux lignes : dst = a + (b - a) * f / 256, f de 0 a 256.
pub fn entre_lignes(dst: &mut [u32], a: &[u32], b: &[u32], f: u32) {
    let n = dst.len().min(a.len()).min(b.len());
    if f == 0 { dst[..n].copy_from_slice(&a[..n]); return; }
    let mut i = 0;
    #[cfg(any(target_arch = "x86", target_arch = "x86_64"))]
    unsafe {
        let zero = _mm_setzero_si128();
        let (vf, vg) = (_mm_set1_epi16(f as i16), _mm_set1_epi16(256 - f as i16));
        while i + 4 <= n {
            let x = _mm_loadu_si128(a.as_ptr().add(i) as *const __m128i);
            let y = _mm_loadu_si128(b.as_ptr().add(i) as *const __m128i);
            let m = |p, q| _mm_srli_epi16(_mm_add_epi16(_mm_mullo_epi16(p, vg), _mm_mullo_epi16(q, vf)), 8);
            let l = m(_mm_unpacklo_epi8(x, zero), _mm_unpacklo_epi8(y, zero));
            let h = m(_mm_unpackhi_epi8(x, zero), _mm_unpackhi_epi8(y, zero));
            _mm_storeu_si128(dst.as_mut_ptr().add(i) as *mut __m128i, _mm_packus_epi16(l, h));
            i += 4;
        }
    }
    while i < n { dst[i] = entre(a[i], b[i], f); i += 1; }
}

#[cfg(test)]
mod tests {
    use super::*;
    fn alea(g: &mut u64) -> u32 {
        *g ^= *g << 13;
        *g ^= *g >> 7;
        *g ^= *g << 17;
        (*g >> 16) as u32
    }
    #[test]
    fn melange_identique_a_la_reference() {
        let mut g = 0x1234_5678_9ABC_DEF1;
        for pa in [255, 254, 128, 1, 0] {
            let d: Vec<u32> = (0..4099).map(|_| alea(&mut g)).collect();
            let s: Vec<u32> = (0..4099).map(|i| { let p = alea(&mut g); let a = match i / 64 % 4 { 0 => 255, 1 => 0, _ => p >> 24 }; mul(p | 0xFF00_0000, a) }).collect();
            let mut r = d.clone();
            melange(&mut r, &s, pa);
            for i in 0..d.len() {
                assert_eq!(r[i], sur(d[i], mul(s[i], pa)), "pixel {i} alpha {pa}");
            }
        }
    }
    #[test]
    fn lignes_identiques_a_la_reference() {
        let mut g = 0x9876_5432_10FE_DCBAu64;
        let a: Vec<u32> = (0..1027).map(|_| alea(&mut g)).collect();
        let b: Vec<u32> = (0..1027).map(|_| alea(&mut g)).collect();
        for f in 0..=256 { let mut d = vec![0; 1027]; entre_lignes(&mut d, &a, &b, f); for i in 0..1027 { assert_eq!(d[i], entre(a[i], b[i], f)); } }
    }
    #[test]
    fn permutation_et_formats() {
        let s: Vec<u32> = (0..9).map(|i| 0x4433_2211 + i).collect();
        let mut d = vec![0; 9];
        vers_ecran(&mut d, &s, true);
        assert_eq!(d[0], 0x4411_2233);
        assert_eq!(d[8], 0x4419_2233);
        unsafe {
            assert_eq!(pixel(0xF800u16.to_le_bytes().as_ptr(), 0, crate::abi::RGB_565), 0xFF00_00FF);
            assert_eq!(pixel([1, 2, 3].as_ptr(), 0, crate::abi::RGB_888), 0xFF03_0201);
        }
        assert_eq!(entre(0xFF00_FF00, 0xFF00_FF00, 77), 0xFF00_FF00);
        assert_eq!(entre(0, 0xFFFF_FFFF, 256), 0xFFFF_FFFF);
    }
}
