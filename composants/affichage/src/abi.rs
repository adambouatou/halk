//! Structures C de libhardware (Android 12, include/hardware/hardware.h)
use libc::{c_char, c_int, c_void};

pub const HARDWARE_MODULE_TAG: u32 = 0x4857_4D54; // 'HWMT'
pub const HARDWARE_DEVICE_TAG: u32 = 0x4857_4454; // 'HWDT'
#[cfg(target_pointer_width = "64")]
type Reserve = u64;
#[cfg(target_pointer_width = "32")]
type Reserve = u32;

#[repr(C)]
pub struct Methodes {
    pub open: unsafe extern "C" fn(*const Module, *const c_char, *mut *mut Appareil) -> c_int,
}
#[repr(C)]
pub struct Module {
    pub tag: u32,
    pub module_api_version: u16,
    pub hal_api_version: u16,
    pub id: *const c_char,
    pub name: *const c_char,
    pub author: *const c_char,
    pub methods: *const Methodes,
    pub dso: *mut c_void,
    pub reserved: [Reserve; 32 - 7],
}
#[repr(C)]
pub struct Appareil {
    pub tag: u32,
    pub version: u32,
    pub module: *const Module,
    pub reserved: [Reserve; 12],
    pub close: unsafe extern "C" fn(*mut Appareil) -> c_int,
}

/// Poignee de tampon HALK : native_handle_t suivi de 1 descripteur et de 13 entiers.
#[repr(C)]
#[derive(Clone, Copy, Debug)]
pub struct Poignee {
    pub version: i32,
    pub num_fds: i32,
    pub num_ints: i32,
    pub fd: i32,
    pub magique: i32,
    pub largeur: i32,
    pub hauteur: i32,
    pub pas: i32, // en pixels
    pub format: i32,
    pub taille: i32,
    pub usage: i32,
    pub id: [i32; 2],
    // propres au processus qui a enregistre la poignee
    pub pid: i32,
    pub base: [i32; 2],
    pub reserve: i32,
}
pub const MAGIQUE: i32 = 0x4841_4C4B; // "HALK"
pub const NB_ENTIERS: i32 = 13;
const _: () = assert!(core::mem::size_of::<Poignee>() == 12 + 4 * (1 + NB_ENTIERS as usize));

impl Poignee {
    pub unsafe fn lire<'a>(h: *const Poignee) -> Option<&'a mut Poignee> {
        let p = (h as *mut Poignee).as_mut()?;
        (p.version == 12 && p.num_fds == 1 && p.num_ints == NB_ENTIERS && p.magique == MAGIQUE).then_some(p)
    }
    pub fn numero(&self) -> u64 {
        (self.id[0] as u32 as u64) | ((self.id[1] as u32 as u64) << 32)
    }
}

pub const RGBA_8888: i32 = 1;
pub const RGBX_8888: i32 = 2;
pub const RGB_888: i32 = 3;
pub const RGB_565: i32 = 4;
pub const BGRA_8888: i32 = 5;

/// Valeur d'une propriete d'Android ; vide si elle n'existe pas.
pub fn propriete(n: &std::ffi::CStr) -> String { #[cfg(target_os = "android")] unsafe { let mut b = [0u8; 92]; let k = libc::__system_property_get(n.as_ptr(), b.as_mut_ptr() as *mut c_char); String::from_utf8_lossy(&b[..k.max(0) as usize]).into_owned() } #[cfg(not(target_os = "android"))] { let _ = n; String::new() } }
/// Trace dans logcat, sans dependre de liblog a l'edition des liens.
pub fn trace(t: &str) {
    #[cfg(target_os = "android")]
    unsafe {
        type F = unsafe extern "C" fn(c_int, *const c_char, *const c_char) -> c_int;
        static LOG: std::sync::OnceLock<Option<F>> = std::sync::OnceLock::new();
        let f = LOG.get_or_init(|| {
            let l = libc::dlopen(c"liblog.so".as_ptr(), libc::RTLD_NOW);
            let s = if l.is_null() { l } else { libc::dlsym(l, c"__android_log_write".as_ptr()) };
            if s.is_null() { None } else { Some(std::mem::transmute::<*mut c_void, F>(s)) }
        });
        if let (Some(f), Ok(m)) = (f, std::ffi::CString::new(t)) {
            f(4, c"halk-affichage".as_ptr(), m.as_ptr());
        }
    }
    #[cfg(not(target_os = "android"))]
    eprintln!("{t}");
}
