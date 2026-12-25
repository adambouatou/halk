//! gralloc.halk.so : tampons en memoire partagee, avec dimensions et format dans la poignee.
use crate::abi::*;
use libc::{c_char, c_int, c_void};
use std::{ptr, sync::atomic::{AtomicU32, Ordering}};

#[repr(C)]
pub struct Ycbcr { y: *mut c_void, cb: *mut c_void, cr: *mut c_void, ystride: usize, cstride: usize, chroma_step: usize, reserved: [u32; 8] }
type G = *const ModuleGralloc;
type P = *const Poignee;
type Verrou = unsafe extern "C" fn(G, P, c_int, c_int, c_int, c_int, c_int, *mut *mut c_void) -> c_int;
type VerrouYuv = unsafe extern "C" fn(G, P, c_int, c_int, c_int, c_int, c_int, *mut Ycbcr) -> c_int;
#[repr(C)]
pub struct ModuleGralloc {
    commun: Module,
    enregistrer: unsafe extern "C" fn(G, P) -> c_int,
    oublier: unsafe extern "C" fn(G, P) -> c_int,
    verrouiller: Verrou,
    deverrouiller: unsafe extern "C" fn(G, P) -> c_int,
    perform: *const c_void,
    verrouiller_yuv: VerrouYuv,
    asynchrones: [*const c_void; 3],
    taille_transport: unsafe extern "C" fn(G, P, *mut u32, *mut u32) -> i32,
    valider: unsafe extern "C" fn(G, P, u32, u32, i32, c_int, u32) -> i32,
    reserve: [*const c_void; 1],
}
unsafe impl Sync for ModuleGralloc {}
#[repr(C)]
struct Allocateur {
    commun: Appareil,
    alloc: unsafe extern "C" fn(*mut Allocateur, c_int, c_int, c_int, c_int, *mut *const Poignee, *mut c_int) -> c_int,
    free: unsafe extern "C" fn(*mut Allocateur, P) -> c_int,
    dump: *const c_void,
    reserve: [*const c_void; 7],
}

const YV12: i32 = 0x3231_5659;
const YUV_420_888: i32 = 0x23;
/// (pas en pixels, octets) ; None si le format n'est pas gere.
pub fn mesurer(w: i32, h: i32, format: i32) -> Option<(i32, i32)> {
    if w <= 0 || h <= 0 || w > 16384 || (h > 16384 && format != 0x21) { return None; }
    let (w, h) = (w as i64, h as i64);
    let pas = (w + 15) & !15;
    let hp = (h + 1) & !1;
    let octets = match format {
        RGBA_8888 | RGBX_8888 | BGRA_8888 | 0x2B | 0x22 => pas * hp * 4,
        RGB_888 => pas * hp * 3,
        RGB_565 | 0x20 | 0x10 => pas * hp * 2,
        0x16 => pas * hp * 8,
        YV12 | YUV_420_888 => pas * hp + ((pas / 2 + 15) & !15) * hp,
        0x20203859 => pas * hp,
        0x21 => return Some((w as i32, i32::try_from(w * h).ok()?)),
        _ => return None,
    };
    Some((pas as i32, i32::try_from(octets).ok()?))
}

unsafe fn base(p: &mut Poignee) -> *mut u8 {
    if p.pid != libc::getpid() || p.base == [0, 0] {
        let b = libc::mmap(ptr::null_mut(), p.taille as usize, libc::PROT_READ | libc::PROT_WRITE, libc::MAP_SHARED, p.fd, 0);
        if b == libc::MAP_FAILED { trace(&format!("gralloc : mmap refuse, {}", std::io::Error::last_os_error())); return ptr::null_mut(); }
        let v = b as usize as u64;
        p.base = [v as i32, (v >> 32) as i32];
        p.pid = libc::getpid();
    }
    ((p.base[0] as u32 as u64) | ((p.base[1] as u32 as u64) << 32)) as usize as *mut u8
}
unsafe extern "C" fn enregistrer(_: G, h: P) -> c_int {
    match Poignee::lire(h) { Some(p) => { p.base = [0, 0]; if base(p).is_null() { -libc::ENOMEM } else { 0 } } None => -libc::EINVAL }
}
unsafe extern "C" fn oublier(_: G, h: P) -> c_int {
    let Some(p) = Poignee::lire(h) else { return -libc::EINVAL };
    if p.pid == libc::getpid() && p.base != [0, 0] { let b = base(p); libc::munmap(b as *mut c_void, p.taille as usize); p.base = [0, 0]; }
    0
}
unsafe extern "C" fn verrouiller(_: G, h: P, _u: c_int, _l: c_int, _t: c_int, _w: c_int, _hh: c_int, v: *mut *mut c_void) -> c_int {
    let Some(p) = Poignee::lire(h) else { return -libc::EINVAL };
    let b = base(p);
    if !v.is_null() { *v = b as *mut c_void; }
    if b.is_null() { -libc::ENOMEM } else { 0 }
}
unsafe extern "C" fn verrouiller_yuv(_: G, h: P, _u: c_int, _l: c_int, _t: c_int, _w: c_int, _hh: c_int, o: *mut Ycbcr) -> c_int {
    let Some(p) = Poignee::lire(h) else { return -libc::EINVAL };
    if p.format != YV12 && p.format != YUV_420_888 { return -libc::EINVAL; }
    let b = base(p);
    if b.is_null() { return -libc::ENOMEM; }
    // Y, puis Cr, puis Cb (YV12)
    let (pas, hp) = (p.pas as usize, (p.hauteur as usize + 1) & !1);
    let cpas = (pas / 2 + 15) & !15;
    let cr = b.add(pas * hp);
    *o = Ycbcr { y: b as _, cr: cr as _, cb: cr.add(cpas * hp / 2) as _, ystride: pas, cstride: cpas, chroma_step: 1, reserved: [0; 8] };
    0
}
unsafe extern "C" fn deverrouiller(_: G, h: P) -> c_int { if Poignee::lire(h).is_some() { 0 } else { -libc::EINVAL } }
unsafe extern "C" fn taille_transport(_: G, h: P, f: *mut u32, i: *mut u32) -> i32 {
    if Poignee::lire(h).is_none() { return -libc::EINVAL; }
    *f = 1;
    *i = NB_ENTIERS as u32;
    0
}
unsafe extern "C" fn valider(_: G, h: P, w: u32, hh: u32, format: i32, _u: c_int, pas: u32) -> i32 {
    let Some(p) = Poignee::lire(h) else { return -libc::EINVAL };
    match mesurer(w as i32, hh as i32, format) { Some((_, t)) if t <= p.taille && pas as i32 <= p.pas => 0, _ => -libc::EINVAL }
}
unsafe extern "C" fn allouer(_: *mut Allocateur, w: c_int, h: c_int, format: c_int, usage: c_int, o: *mut *const Poignee, s: *mut c_int) -> c_int {
    let Some((pas, taille)) = mesurer(w, h, format) else { trace(&format!("gralloc : {w}x{h} format {format:#x} non gere")); return -libc::EINVAL };
    let taille = (taille + 4095) & !4095;
    let fd = libc::syscall(libc::SYS_memfd_create, c"halk-image".as_ptr(), libc::MFD_CLOEXEC) as c_int;
    if fd < 0 || libc::ftruncate(fd, taille as _) != 0 { let e = std::io::Error::last_os_error().raw_os_error().unwrap_or(12); if fd >= 0 { libc::close(fd); } return -e; }
    static N: AtomicU32 = AtomicU32::new(1);
    let p = Box::new(Poignee { version: 12, num_fds: 1, num_ints: NB_ENTIERS, fd, magique: MAGIQUE, largeur: w, hauteur: h, pas, format, taille, usage, id: [N.fetch_add(1, Ordering::Relaxed) as i32, libc::getpid()], pid: 0, base: [0, 0], reserve: 0 });
    *o = Box::into_raw(p);
    *s = pas;
    0
}
unsafe extern "C" fn liberer(_: *mut Allocateur, h: P) -> c_int {
    if Poignee::lire(h).is_none() { return -libc::EINVAL; }
    oublier(ptr::null(), h);
    libc::close((*h).fd);
    drop(Box::from_raw(h as *mut Poignee));
    0
}
unsafe extern "C" fn fermer(a: *mut Appareil) -> c_int { drop(Box::from_raw(a as *mut Allocateur)); 0 }
unsafe extern "C" fn ouvrir(m: *const Module, nom: *const c_char, o: *mut *mut Appareil) -> c_int {
    if libc::strcmp(nom, c"gpu0".as_ptr()) != 0 { return -libc::EINVAL; }
    *o = Box::into_raw(Box::new(Allocateur { commun: Appareil { tag: HARDWARE_DEVICE_TAG, version: 0, module: m, reserved: [0; 12], close: fermer }, alloc: allouer, free: liberer, dump: ptr::null(), reserve: [ptr::null(); 7] })) as *mut Appareil;
    0
}
static METHODES: Methodes = Methodes { open: ouvrir };
#[cfg_attr(feature = "gralloc", export_name = "HMI")]
pub static mut MODULE_GRALLOC: ModuleGralloc = ModuleGralloc {
    commun: Module { tag: HARDWARE_MODULE_TAG, module_api_version: 0x0002, hal_api_version: 0, id: c"gralloc".as_ptr(), name: c"HALK gralloc".as_ptr(), author: c"HALK".as_ptr(), methods: &METHODES, dso: ptr::null_mut(), reserved: [0; 25] },
    enregistrer, oublier, verrouiller, deverrouiller, perform: ptr::null(), verrouiller_yuv, asynchrones: [ptr::null(); 3], taille_transport, valider, reserve: [ptr::null(); 1],
};

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn cycle_complet() {
        unsafe {
            let mut a = ptr::null_mut();
            assert_eq!(ouvrir(ptr::null(), c"gpu0".as_ptr(), &mut a), 0);
            let al = a as *mut Allocateur;
            let (mut h, mut s): (P, c_int) = (ptr::null(), 0);
            assert_eq!(((*al).alloc)(al, 101, 33, RGBA_8888, 0, &mut h, &mut s), 0);
            assert_eq!(s, 112);
            let mut v = ptr::null_mut();
            assert_eq!(verrouiller(ptr::null(), h, 0, 0, 0, 0, 0, &mut v), 0);
            *(v as *mut u32).add(s as usize * 33 - 1) = 7;
            // une copie de la poignee (autre processus) voit la meme memoire
            let mut c = *h; c.pid = 0;
            assert_eq!(enregistrer(ptr::null(), &c), 0);
            let mut w = ptr::null_mut();
            verrouiller(ptr::null(), &c, 0, 0, 0, 0, 0, &mut w);
            assert_ne!(v, w);
            assert_eq!(*(w as *mut u32).add(s as usize * 33 - 1), 7);
            assert_eq!(valider(ptr::null(), h, 101, 33, RGBA_8888, 0, 112), 0);
            assert_ne!(valider(ptr::null(), h, 400, 400, RGBA_8888, 0, 400), 0);
            assert_eq!(oublier(ptr::null(), &c), 0);
            assert_eq!(liberer(al, h), 0);
            c.magique = 0;
            assert_ne!(enregistrer(ptr::null(), &c), 0);
            fermer(a);
        }
        assert_eq!(mesurer(0, 5, 1), None);
        assert_eq!(mesurer(1280, 720, YV12), Some((1280, 1280 * 720 * 3 / 2)));
    }
}
