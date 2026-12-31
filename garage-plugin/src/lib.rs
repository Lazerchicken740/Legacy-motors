//! Legacy Motors' plugin: makes the cars the app brings to the player. Nothing else: which cars the player
//! owns is the app's own record, and the story's garage is never touched.
//!
//! The app asks over VISE's event bus: `legacymotors:make` with `ask|model key in hex|x|y|z|turn` (turn in
//! radians). It is told on `legacymotors:made`: `ask|working` at once, then `ask|car handle in hex` (32
//! digits, the handle's 16 bytes) or `ask|none`.
//!
//! Made with ViceHook's spawnVehicle, the way car_traffic makes these cars; VISE's own way crashed the game
//! with them. Uses only functions the ViceHook.dll in the game exports, like car_traffic.

use std::collections::VecDeque;
use std::ffi::{CStr, CString, c_char, c_void};
use std::sync::atomic::{AtomicPtr, Ordering};
use std::sync::{Mutex, OnceLock};

type Handler = extern "C" fn(*const c_char, *const c_char, *mut c_void);

struct Api {
    register: unsafe extern "C" fn(*mut c_void, extern "C" fn()),
    unregister: unsafe extern "C" fn(*mut c_void),
    wait: unsafe extern "C" fn(u32),
    log: unsafe extern "C" fn(*const c_char),
    subscribe: unsafe extern "C" fn(*mut c_void, *const c_char, Handler, *mut c_void) -> i32,
    emit: unsafe extern "C" fn(*const c_char, *const c_char) -> i32,
    init: unsafe extern "C" fn(u64),
    call: unsafe extern "C" fn() -> *mut u64,
    spawn: unsafe extern "C" fn(u64, Vector, f32, *mut [u64; 2]) -> i32,
}

#[repr(C)]
#[derive(Clone, Copy)]
struct Vector {
    x: f32,
    y: f32,
    z: f32,
    w: f32,
}

static API: OnceLock<Option<Api>> = OnceLock::new();
static MODULE: AtomicPtr<c_void> = AtomicPtr::new(std::ptr::null_mut());
/// Cars to make.
static MAKES: Mutex<VecDeque<Make>> = Mutex::new(VecDeque::new());

struct Make {
    ask: String,
    model: u64,
    at: Vector,
    turn: f32,
}

const SAVE_QUEUED: u64 = 0x0F62045B14D3B3B1; // MISC::_IS_AUTOSAVE_QUEUED
const SAVE_PENDING: u64 = 0xCAF5A18E7A234107; // MISC::_IS_AUTO_SAVE_PENDING
const SAVE_RUNNING: u64 = 0xF5B05E48C919637E; // MISC::_IS_SAVE_IN_PROGRESS

fn ask_bool(api: &Api, native: u64) -> bool {
    unsafe {
        (api.init)(native);
        let back = (api.call)();
        !back.is_null() && *back & 0xFF != 0
    }
}

fn log(api: &Api, text: &str) {
    if let Ok(text) = CString::new(format!("LegacyMotorsGarage: {text}")) {
        unsafe { (api.log)(text.as_ptr()) };
    }
}

/// Answers the app, on both buses.
fn tell(api: &Api, text: &str) {
    let json = format!("\"{text}\"");
    vise_emit("legacymotors:made", &json);
    if let Ok(json) = CString::new(json) {
        unsafe { (api.emit)(c"legacymotors:made".as_ptr(), json.as_ptr()) };
    }
}

/// `ask|key|x|y|z|turn`.
fn read(text: &str) -> Option<Make> {
    let mut parts = text.split('|');
    let ask = parts.next()?;
    if ask.is_empty() || ask.len() > 64 || !ask.bytes().all(|b| b.is_ascii_alphanumeric() || b"-_.".contains(&b)) {
        return None;
    }
    let model = u64::from_str_radix(parts.next()?.trim_start_matches("0x"), 16).ok().filter(|m| *m != 0)?;
    let mut number = || parts.next()?.parse::<f32>().ok().filter(|n| n.is_finite());
    let at = Vector { x: number()?, y: number()?, z: number()?, w: 0.0 };
    let turn = number()?;
    parts.next().is_none().then(|| Make { ask: ask.to_string(), model, at, turn })
}

extern "C" fn hear(_: *const c_char, json: *const c_char, _: *mut c_void) {
    if json.is_null() {
        return;
    }
    let Ok(text) = unsafe { CStr::from_ptr(json) }.to_str() else { return };
    if let Some(job) = read(text.trim().trim_matches('"')) {
        let mut makes = MAKES.lock().unwrap_or_else(|e| e.into_inner());
        // both buses may bring the same ask: one car
        if makes.len() < 8 && !makes.iter().any(|m| m.ask == job.ask) {
            makes.push_back(job);
        }
    }
}

fn hex(car: [u64; 2]) -> String {
    car.iter().flat_map(|half| half.to_le_bytes()).map(|b| format!("{b:02x}")).collect()
}

extern "C" fn main() {
    let Some(Some(api)) = API.get() else { return };
    let module = MODULE.load(Ordering::Relaxed);
    let heard = unsafe { (api.subscribe)(module, c"legacymotors:make".as_ptr(), hear, std::ptr::null_mut()) > 0 };
    log(api, &format!("listening {heard}; on VISE's bus {}", HOST.load(Ordering::Relaxed) != 0));
    loop {
        let job = MAKES.lock().unwrap_or_else(|e| e.into_inner()).pop_front();
        if let Some(Make { ask, model, at, turn }) = job {
            tell(api, &format!("{ask}|working"));
            let saving = [SAVE_QUEUED, SAVE_PENDING, SAVE_RUNNING].iter().any(|n| ask_bool(api, *n));
            let mut car = [0u64; 2];
            let done = !saving && unsafe { (api.spawn)(model, at, turn, &mut car) } != 0 && car != [0; 2];
            let said = if done { hex(car) } else { "none".into() };
            let how = if saving { "not while the game saves" } else { &said };
            log(api, &format!("{ask}: {model:016x} at {:.1}, {:.1}, {:.1}: {how}", at.x, at.y, at.z));
            tell(api, &format!("{ask}|{said}"));
        }
        unsafe { (api.wait)(0) };
    }
}

fn find() -> Option<Api> {
    let module = unsafe { GetModuleHandleA(c"ViceHook.dll".as_ptr()) };
    if module.is_null() {
        return None;
    }
    macro_rules! get {
        ($name:literal) => {{
            let address = unsafe { GetProcAddress(module, $name.as_ptr()) };
            if address.is_null() {
                return None;
            }
            unsafe { std::mem::transmute_copy(&address) }
        }};
    }
    Some(Api {
        register: get!(c"scriptRegister"),
        unregister: get!(c"scriptUnregister"),
        wait: get!(c"scriptWait"),
        log: get!(c"logLine"),
        subscribe: get!(c"eventSubscribe"),
        emit: get!(c"eventEmit"),
        init: get!(c"nativeInit"),
        call: get!(c"nativeCall"),
        spawn: get!(c"spawnVehicle"),
    })
}

#[unsafe(no_mangle)]
extern "system" fn DllMain(module: *mut c_void, reason: u32, _: *mut c_void) -> i32 {
    match reason {
        1 => {
            MODULE.store(module, Ordering::Relaxed);
            if let Some(api) = API.get_or_init(find) {
                unsafe { (api.register)(module, main) };
            }
        }
        0 => {
            if let Some(Some(api)) = API.get() {
                unsafe { (api.unregister)(module) };
            }
        }
        _ => {}
    }
    1
}

// VISE's side (vise.h, ABI 1.3): the app's vise.events reach plugins only through VISE's host event bus,
// not ViceHook's. VISE calls vise_plugin_init with its host table; the plugin listens and answers there.
#[repr(C)]
#[derive(Clone, Copy)]
struct StrView {
    data: *const u8,
    len: usize,
}

#[repr(C)]
struct PluginInfo {
    size: u32,
    major: u16,
    minor: u16,
    name: StrView,
    version: StrView,
    author: StrView,
}

type ViseEventFn = extern "C" fn(*mut c_void, StrView, StrView);
type ViseSubscribe = unsafe extern "C" fn(*mut c_void, StrView, ViseEventFn, *mut c_void, *mut u64) -> i32;
type ViseEmit = unsafe extern "C" fn(*mut c_void, StrView, StrView, u32) -> i32;

static HOST: std::sync::atomic::AtomicUsize = std::sync::atomic::AtomicUsize::new(0);
const HOST_CTX: usize = 0x08;
const HOST_SUBSCRIBE: usize = 0x68;
const HOST_EMIT: usize = 0x78;
const EMIT_DEFERRED: u32 = 1;

fn view(s: &str) -> StrView {
    StrView { data: s.as_ptr(), len: s.len() }
}

extern "C" fn vise_heard(_: *mut c_void, _: StrView, payload: StrView) {
    if payload.data.is_null() {
        return;
    }
    let bytes = unsafe { std::slice::from_raw_parts(payload.data, payload.len) };
    let Ok(text) = CString::new(bytes) else { return };
    hear(std::ptr::null(), text.as_ptr(), std::ptr::null_mut());
}

/// Sends an event on VISE's bus, where the app hears it. False when VISE did not start this plugin.
fn vise_emit(name: &str, payload: &str) -> bool {
    let host = HOST.load(Ordering::Relaxed);
    if host == 0 {
        return false;
    }
    unsafe {
        let ctx = *((host + HOST_CTX) as *const *mut c_void);
        let emit: ViseEmit = std::mem::transmute(*((host + HOST_EMIT) as *const usize));
        emit(ctx, view(name), view(payload), EMIT_DEFERRED) == 0
    }
}

#[unsafe(no_mangle)]
extern "C" fn vise_plugin_init(host: *const u8, info: *mut PluginInfo) -> i32 {
    if host.is_null() || info.is_null() {
        return 1;
    }
    unsafe {
        let size = *(host as *const u32);
        let (major, minor) = (*(host.add(4) as *const u16), *(host.add(6) as *const u16));
        *info = PluginInfo {
            size: size_of::<PluginInfo>() as u32,
            major: 1,
            minor: 3,
            name: view("Legacy Motors"),
            version: view(env!("CARGO_PKG_VERSION")),
            author: view("Legacy Motors"),
        };
        if major != 1 || minor < 3 || (size as usize) < HOST_EMIT + 8 {
            return 2;
        }
        let ctx = *(host.add(HOST_CTX) as *const *mut c_void);
        let subscribe: ViseSubscribe = std::mem::transmute(*(host.add(HOST_SUBSCRIBE) as *const usize));
        let mut handle = 0u64;
        if subscribe(ctx, view("legacymotors:make"), vise_heard, std::ptr::null_mut(), &mut handle) == 0 {
            HOST.store(host as usize, Ordering::Relaxed);
        }
    }
    0
}

#[unsafe(no_mangle)]
extern "C" fn vise_plugin_shutdown(_: *const u8) {
    HOST.store(0, Ordering::Relaxed);
}

#[link(name = "kernel32")]
unsafe extern "system" {
    fn GetModuleHandleA(name: *const c_char) -> *mut c_void;
    fn GetProcAddress(module: *mut c_void, name: *const c_char) -> *mut c_void;
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn reads_an_ask() {
        // the key whole: rounded by a script's number it was ...4800, a car the game does not have
        let m = read("bring-17-1|E94A4D8CE4FB47DA|1.5|-2|3|0.5").unwrap();
        assert_eq!((m.ask.as_str(), m.model, m.turn), ("bring-17-1", 0xE94A4D8CE4FB47DA, 0.5));
        assert_eq!((m.at.x, m.at.y, m.at.z), (1.5, -2.0, 3.0));
        for bad in ["x|1F", "x|1F|1|2|3", "x|1F|1|2|3|nan", "x|1F|1|2|3|0|9", "x|0|1|2|3|0", "bad ask|1F|1|2|3|0", "|1F|1|2|3|0"] {
            assert!(read(bad).is_none(), "{bad}");
        }
    }

    #[test]
    fn writes_a_handle() {
        assert_eq!(hex([1, 0xff]), "0100000000000000ff00000000000000");
    }
}