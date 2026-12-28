//! Passage entre Java et le verre. Les images sont des Bitmap ARGB_8888 (octets R, V, B, A).
use halkverre::{sommes, superpose, Aspect, Panneau, CLAIR, NUIT};
use std::{ffi::c_void, ptr::null_mut, slice};
type P = *mut c_void;
#[repr(C)] #[derive(Default)] struct Infos { l: u32, h: u32, pas: u32, format: i32, drapeaux: u32 }
#[cfg_attr(target_os = "android", link(name = "jnigraphics"))]
#[cfg(target_os = "android")]
extern "C" { fn AndroidBitmap_getInfo(e: P, b: P, i: *mut Infos) -> i32; fn AndroidBitmap_lockPixels(e: P, b: P, p: *mut P) -> i32; fn AndroidBitmap_unlockPixels(e: P, b: P) -> i32; }
#[cfg(not(target_os = "android"))]
mod absent { use super::*; #[allow(non_snake_case)] pub unsafe fn AndroidBitmap_getInfo(_: P, _: P, _: *mut Infos) -> i32 { -1 } #[allow(non_snake_case)] pub unsafe fn AndroidBitmap_lockPixels(_: P, _: P, _: *mut P) -> i32 { -1 } #[allow(non_snake_case)] pub unsafe fn AndroidBitmap_unlockPixels(_: P, _: P) -> i32 { -1 } }
#[cfg(not(target_os = "android"))] use absent::*;
struct Image { e: P, b: P, px: *mut u32, l: usize, h: usize, pas: usize }
impl Image {
    unsafe fn prend(e: P, b: P) -> Option<Image> { let mut i = Infos::default(); if AndroidBitmap_getInfo(e, b, &mut i) != 0 || i.format != 1 || i.l == 0 || i.h == 0 || i.l > 8192 || i.h > 8192 || i.pas < i.l * 4 || i.pas % 4 != 0 { return None; } let mut p = null_mut(); if AndroidBitmap_lockPixels(e, b, &mut p) != 0 || p.is_null() { return None; } Some(Image { e, b, px: p as *mut u32, l: i.l as usize, h: i.h as usize, pas: i.pas as usize / 4 }) }
    fn n(&self) -> usize { self.pas * (self.h - 1) + self.l }
    unsafe fn lit(&self) -> &[u32] { slice::from_raw_parts(self.px, self.n()) }
    #[allow(clippy::mut_from_ref)] unsafe fn ecrit(&self) -> &mut [u32] { slice::from_raw_parts_mut(self.px, self.n()) }
}
impl Drop for Image { fn drop(&mut self) { unsafe { AndroidBitmap_unlockPixels(self.e, self.b); } } }
fn aspect(clair: u8) -> &'static Aspect { if clair != 0 { &CLAIR } else { &NUIT } }
fn panneau(l: usize, h: usize, p: [i32; 4]) -> Option<Panneau> { let [x, y, pl, ph] = p; if x < 0 || y < 0 || pl < 32 || ph < 32 || x as usize + pl as usize > l || y as usize + ph as usize > h { return None; } Panneau::nouveau(l, h, x as usize, y as usize, pl as usize, ph as usize) }
/// Pose un panneau et son verre sur une image. `z` : premiere et derniere lignes montrees.
pub fn pose(im: &mut [u32], (l, h, pas): (usize, usize, usize), contenu: &[u32], (cl, ch, cpas): (usize, usize, usize), (x, y): (i32, i32), p: [i32; 4], z: (i32, i32), a: &Aspect) -> bool {
    let Some(mut v) = panneau(cl, ch, p) else { return false }; v.contenu(contenu, cpas); let s = sommes(im, l, h, pas, x + p[0], y + p[1], v.grille()); v.fond(&s, a); let mut t = vec![0u32; cl * ch]; v.compose(&mut t, cl, a);
    let (g, d) = (0.max(-x), (cl as i32).min(l as i32 - x)); if g >= d { return true; }
    for j in z.0.max(0).max(-y)..z.1.min(ch as i32).min(h as i32 - y) { superpose(&mut im[(y + j) as usize * pas + (x + g) as usize..][..(d - g) as usize], &t[j as usize * cl + g as usize..][..(d - g) as usize]); } true
}
#[no_mangle] #[allow(clippy::too_many_arguments)] pub unsafe extern "system" fn Java_org_halk_shell_Verre_pose(e: P, _: P, image: P, contenu: P, x: i32, y: i32, px: i32, py: i32, pl: i32, ph: i32, haut: i32, bas: i32, clair: u8) -> i32 {
    let Some(i) = Image::prend(e, image) else { return 1 }; let Some(c) = Image::prend(e, contenu) else { return 2 };
    if pose(i.ecrit(), (i.l, i.h, i.pas), c.lit(), (c.l, c.h, c.pas), (x, y), [px, py, pl, ph], (haut, bas), aspect(clair)) { 0 } else { 3 }
}
#[no_mangle] #[allow(clippy::too_many_arguments)] pub unsafe extern "system" fn Java_org_halk_shell_Verre_verre(e: P, _: P, sortie: P, fond: P, x: i32, y: i32, px: i32, py: i32, pl: i32, ph: i32, clair: u8) -> i32 {
    let Some(o) = Image::prend(e, sortie) else { return 1 }; let Some(f) = Image::prend(e, fond) else { return 2 }; let Some(mut v) = panneau(o.l, o.h, [px, py, pl, ph]) else { return 3 };
    let s = sommes(f.lit(), f.l, f.h, f.pas, x + px, y + py, v.grille()); v.fond(&s, aspect(clair)); let pas = o.pas; v.compose(o.ecrit(), pas, aspect(clair)); 0
}
#[cfg(target_os = "android")]
mod photo { use super::*; #[repr(C)] #[derive(Default)] struct Description { l: u32, h: u32, couches: u32, format: u32, usage: u64, pas: u32, r0: u32, r1: u64 }
    #[link(name = "android")] extern "C" { fn AHardwareBuffer_fromHardwareBuffer(e: P, o: P) -> P; fn AHardwareBuffer_describe(b: P, d: *mut Description); fn AHardwareBuffer_lock(b: P, u: u64, f: i32, r: P, p: *mut P) -> i32; fn AHardwareBuffer_unlock(b: P, f: *mut i32) -> i32; }
    #[no_mangle] pub unsafe extern "system" fn Java_org_halk_shell_Verre_copie(e: P, _: P, sortie: P, photo: P) -> i32 {
        let Some(o) = Image::prend(e, sortie) else { return 1 }; let f = AHardwareBuffer_fromHardwareBuffer(e, photo); if f.is_null() { return 2; } let mut d = Description::default(); AHardwareBuffer_describe(f, &mut d); if (d.format != 1 && d.format != 2) || (d.l as usize) < o.l || (d.h as usize) < o.h || (d.pas as usize) < o.l { return 3; }
        let mut s = null_mut(); if AHardwareBuffer_lock(f, 3, -1, null_mut(), &mut s) != 0 || s.is_null() { return 4; } let s = s as *const u32; for y in 0..o.h { let q = slice::from_raw_parts(s.add(y * d.pas as usize), o.l); for (a, b) in o.ecrit()[y * o.pas..][..o.l].iter_mut().zip(q) { *a = b | 0xFF00_0000; } } AHardwareBuffer_unlock(f, null_mut()); 0 }
}
#[cfg(test)]
mod tests { use super::*;
    #[test] fn pose_exacte_et_bornee() { let (l, h) = (300usize, 200usize); let fond: Vec<u32> = (0..l * h).map(|i| 0xFF00_0000 | (i as u32).wrapping_mul(2654435761) >> 8).collect(); let (cl, ch) = (160usize, 120usize); let c = vec![0u32; cl * ch];
        for (x, y) in [(50, 40), (-60, -50), (250, 150), (-500, 0), (0, 900)] { let mut im = fond.clone(); assert!(pose(&mut im, (l, h, l), &c, (cl, ch, cl), (x, y), [20, 20, 120, 80], (0, ch as i32), &NUIT)); for j in 0..h { for i in 0..l { let (u, v) = (i as i32 - x - 20, j as i32 - y - 20); if !(0..120).contains(&u) || !(0..80).contains(&v) { assert_eq!(im[j * l + i], fond[j * l + i]); } else { assert_eq!(im[j * l + i] >> 24, 255); } } } }
        assert!(!pose(&mut fond.clone(), (l, h, l), &c, (cl, ch, cl), (0, 0), [100, 0, 120, 80], (0, 9), &CLAIR)); }
}
