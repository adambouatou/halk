//! Passage entre Java et le verre : lit l'image de derriere et ecrit directement dans la surface affichee.
use crate::{Panneau, NUIT};
use jni::{objects::{JByteArray, JClass, JObject}, sys::{jint, jlong}, JNIEnv};
use std::{ffi::c_void, ptr::null_mut, slice};
type P = *mut c_void;
#[repr(C)] #[derive(Default)] struct Description { l: u32, h: u32, couches: u32, format: u32, usage: u64, pas: u32, r0: u32, r1: u64 }
#[repr(C)] struct Tampon { l: i32, h: i32, pas: i32, format: i32, bits: P, r: [u32; 6] }
#[repr(C)] struct Zone { g: i32, h: i32, d: i32, b: i32 }
#[repr(C)] #[derive(Default)] struct Infos { l: u32, h: u32, pas: u32, format: i32, drapeaux: u32 }
#[link(name = "jnigraphics")]
extern "C" { fn AndroidBitmap_getInfo(e: P, b: P, i: *mut Infos) -> i32; fn AndroidBitmap_lockPixels(e: P, b: P, p: *mut P) -> i32; fn AndroidBitmap_unlockPixels(e: P, b: P) -> i32; }
#[link(name = "android")]
extern "C" { fn ASurfaceTransaction_setDesiredPresentTime(t: P, ns: i64);
    fn AHardwareBuffer_fromHardwareBuffer(e: P, o: P) -> P; fn AHardwareBuffer_describe(b: P, d: *mut Description); fn AHardwareBuffer_lock(b: P, u: u64, f: i32, r: *const Zone, p: *mut P) -> i32; fn AHardwareBuffer_unlock(b: P, f: *mut i32) -> i32;
    fn ANativeWindow_fromSurface(e: P, s: P) -> P; fn ANativeWindow_release(w: P); fn ANativeWindow_setBuffersGeometry(w: P, l: i32, h: i32, f: i32) -> i32; fn ANativeWindow_lock(w: P, t: *mut Tampon, r: *mut Zone) -> i32; fn ANativeWindow_unlockAndPost(w: P) -> i32; }
#[no_mangle] pub extern "system" fn Java_org_halk_essai_Verre_creer(e: JNIEnv, _: JClass, o: JByteArray) -> jlong { e.convert_byte_array(o).ok().and_then(|o| Panneau::lit(&o)).map_or(0, |p| Box::into_raw(Box::new(p)) as jlong) }
/// 0 et 1 : largeur et hauteur de l'image de derriere ; 2 a 5 : zone de l'ecran ; 6 a 9 : surface a l'ecran.
#[no_mangle] pub unsafe extern "system" fn Java_org_halk_essai_Verre_mesure(_: JNIEnv, _: JClass, p: jlong, i: jint) -> jint { let p = &*(p as *const Panneau); let (a, b, z) = p.prise(); [a, b, z[0], z[1], z[2], z[3], p.ecran.0 as usize, p.ecran.1 as usize, p.l, p.h][i as usize % 10] as jint }
/// Rend 0 si tout va bien, sinon l'etape qui a echoue. `p` vient de `creer` ; un seul fil l'utilise.
#[no_mangle] pub unsafe extern "system" fn Java_org_halk_essai_Verre_peindre(e: JNIEnv, _: JClass, p: jlong, fond: JObject, surface: JObject) -> jint {
    let p = &mut *(p as *mut Panneau); let env = e.get_raw() as P; let (a, b, _) = p.prise();
    let f = AHardwareBuffer_fromHardwareBuffer(env, fond.as_raw() as P); if f.is_null() { return 1 }
    let mut d = Description::default(); AHardwareBuffer_describe(f, &mut d); if (d.format != 1 && d.format != 2) || (d.l as usize) < a || (d.h as usize) < b { return 2 }
    let mut s = null_mut(); if AHardwareBuffer_lock(f, 3, -1, std::ptr::null(), &mut s) != 0 || s.is_null() { return 3 }
    p.floute(slice::from_raw_parts(s as *const u32, d.pas as usize * (b - 1) + a), d.pas as usize, &NUIT); AHardwareBuffer_unlock(f, null_mut());
    montre(p, env, surface.as_raw() as P)
}
/// Ecrit le verre et son contenu dans la surface affichee.
unsafe fn montre(p: &mut Panneau, env: P, surface: P) -> jint {
    let w = ANativeWindow_fromSurface(env, surface); if w.is_null() { return 4 } let mut r = 5;
    ANativeWindow_setBuffersGeometry(w, p.l as i32, p.h as i32, 1); let mut t = Tampon { l: 0, h: 0, pas: 0, format: 0, bits: null_mut(), r: [0; 6] };
    if ANativeWindow_lock(w, &mut t, null_mut()) == 0 { r = 6;
        if t.l as usize == p.l && t.h as usize == p.h && t.pas >= t.l { p.compose(slice::from_raw_parts_mut(t.bits as *mut u32, t.pas as usize * (p.h - 1) + p.l), t.pas as usize, &NUIT); r = 0 }
        ANativeWindow_unlockAndPost(w); }
    ANativeWindow_release(w); r
}
#[no_mangle] pub unsafe extern "system" fn Java_org_halk_essai_Verre_recomposer(e: JNIEnv, _: JClass, p: jlong, surface: JObject) -> jint { montre(&mut *(p as *mut Panneau), e.get_raw() as P, surface.as_raw() as P) }
#[no_mangle] pub unsafe extern "system" fn Java_org_halk_essai_Verre_contenu(e: JNIEnv, _: JClass, p: jlong, image: JObject) -> jint {
    let p = &mut *(p as *mut Panneau); let (env, im) = (e.get_raw() as P, image.as_raw() as P); let mut i = Infos::default(); let mut b = null_mut();
    if AndroidBitmap_getInfo(env, im, &mut i) != 0 || i.format != 1 || i.l as usize != p.l || i.h as usize != p.h || i.pas < i.l * 4 || AndroidBitmap_lockPixels(env, im, &mut b) != 0 { return 1 }
    p.contenu(slice::from_raw_parts(b as *const u32, i.pas as usize / 4 * (p.h - 1) + p.l), i.pas as usize / 4); AndroidBitmap_unlockPixels(env, im); 0
}
/// Heure avant laquelle Android ne doit pas appliquer ce changement. `t` : objet interne d'une SurfaceControl.Transaction vivante.
#[no_mangle] pub unsafe extern "system" fn Java_org_halk_essai_Verre_heure(_: JNIEnv, _: JClass, t: jlong, ns: jlong) { if t != 0 { ASurfaceTransaction_setDesiredPresentTime(t as P, ns) } }
