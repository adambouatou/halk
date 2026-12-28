use halkverre::*;
use std::time::Instant;
fn image(f: &str) -> (usize, usize, Vec<u32>) { let mut r = png::Decoder::new(std::fs::File::open(f).unwrap()).read_info().unwrap(); let mut b = vec![0; r.output_buffer_size()]; let i = r.next_frame(&mut b).unwrap(); let n = i.line_size / i.width as usize;
    (i.width as usize, i.height as usize, b.chunks_exact(n).map(|p| p[0] as u32 | (p[1] as u32) << 8 | (p[2] as u32) << 16 | 255 << 24).collect()) }
fn prend(e: &[u32], l: usize, p: &Panneau) -> Vec<u32> { let (a, b, z) = p.prise(); let mut v = vec![0; a * b]; for y in 0..b { for x in 0..a { let mut t = [0; 3]; for j in 0..4 { for i in 0..4 { let q = e[((z[1] + y * 4 + j).min(599)) * l + z[0] + x * 4 + i]; for c in 0..3 { t[c] += q >> (8 * c) & 255 } } } v[y * a + x] = t[0] / 16 | t[1] / 16 << 8 | t[2] / 16 << 16 } } v }
fn sur(e: &mut [u32], l: usize, p: &Panneau, s: &[u32]) { for y in 0..p.h { for x in 0..p.l { let d = &mut e[(y + p.ecran.1 as usize) * l + x + p.ecran.0 as usize]; let o = s[y * p.l + x]; let k = 255 - (o >> 24); *d = (0..3).fold(255 << 24, |r, c| r | ((o >> (8 * c) & 255) + (*d >> (8 * c) & 255) * k / 255).min(255) << (8 * c)) } } }
#[test]
fn comme_la_maquette() {
    let d = "tests/donnees/"; let fond = std::env::var("FOND").unwrap_or(format!("{d}fond.png")); let (l, h, mut e) = image(&fond); assert_eq!((l, h), (1024, 600));
    for n in ["menu", "barre"] { let mut p = Panneau::lit(&std::fs::read(format!("{d}{n}.halk")).unwrap()).unwrap(); let f = prend(&e, l, &p); let mut s = vec![0; p.l * p.h];
        let t = Instant::now(); for _ in 0..200 { p.peint(&f, p.prise().0, &mut s, p.l, &NUIT) } println!("{n} : {:.3} ms", t.elapsed().as_secs_f64() * 5.0);
        // tout l'interieur, hors coins, est opaque ; aucune couleur ne depasse son opacite
        for y in 0..p.ph { for x in 12..p.pl - 12 { assert_eq!(s[(y + p.y) * p.l + p.x + x] >> 24, 255) } }
        assert!(s.iter().all(|q| (0..3).all(|c| q >> (8 * c) & 255 <= (q >> 24) + 1)));
        sur(&mut e, l, &p, &s); }
    let mut w = png::Encoder::new(std::fs::File::create(std::env::temp_dir().join("verre.png")).unwrap(), l as u32, h as u32); w.set_color(png::ColorType::Rgba); w.write_header().unwrap().write_image_data(&e.iter().flat_map(|p| p.to_le_bytes()).collect::<Vec<_>>()).unwrap();
}
#[test]
fn fichiers_abimes() { let o = std::fs::read("tests/donnees/barre.halk").unwrap(); for n in [0, 3, 31, 32, 1000, o.len() - 1] { assert!(Panneau::lit(&o[..n]).is_none()) }
    for i in 0..8 { for v in [u32::MAX, 5000, 0] { let mut q = o.clone(); q[i * 4..i * 4 + 4].copy_from_slice(&v.to_le_bytes()); if let Some(mut p) = Panneau::lit(&q) { let (a, b, _) = p.prise(); let mut s = vec![0; p.l * p.h]; p.peint(&vec![!0; a * b], a, &mut s, p.l, &NUIT) } } } }

/// Un fond presque noir ou presque blanc ne donne jamais un point d'une autre couleur : la teinte et le grain bornent le resultat.
#[test]
fn pas_de_point_isole() { for (a, max) in [(&NUIT, 90), (&CLAIR, 255)] { let mut g = 7u32; for n in 0..200u32 { let mut p = Panneau::nouveau(200, 160, 8, 8, 184, 144).unwrap(); let (l, h) = p.grille(); let s: Vec<[u32; 3]> = (0..l * h).map(|_| { g ^= g << 13; g ^= g >> 17; g ^= g << 5; let v = if n % 2 == 0 { g % 200 } else if g % 3 == 0 { 64 * 255 } else { g >> 8 & 63 }; [v, g >> 5 & 31, v] }).collect(); p.fond(&s, a); let mut d = vec![0; 200 * 160]; p.compose(&mut d, 200, a);
    if n % 2 == 0 { for y in 20..140 { for x in 20..180 { for c in 0..3 { let v = d[y * 200 + x] >> (8 * c) & 255; assert!(v <= max, "theme {max}, point {x}, {y} : {v}") } } } } } } }
