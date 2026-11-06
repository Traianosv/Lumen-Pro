//! C ABI over the Rust core (`ffi/include/lumen_rs.h`). This is the only
//! crate allowed to use `unsafe` (CLAUDE.md); the workspace forbids it
//! everywhere else. Every exported function catches panics.

use std::cell::RefCell;
use std::ffi::{c_char, CStr, CString};
use std::panic::{catch_unwind, AssertUnwindSafe};
use std::path::{Path, PathBuf};

use oef::{Edit, Error, HistoryEntry, Package};

#[repr(C)]
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum LumenRsStatus {
    Ok = 0,
    InvalidArgument = 1,
    Io = 2,
    InvalidJson = 3,
    Schema = 4,
    UnsupportedVersion = 5,
    Corrupt = 6,
    WouldTouchOriginal = 7,
    Internal = 99,
}

thread_local! {
    static LAST_ERROR: RefCell<CString> = RefCell::new(CString::default());
}

fn set_error(message: &str) {
    let clean = message.replace('\0', " ");
    LAST_ERROR.with(|e| *e.borrow_mut() = CString::new(clean).unwrap_or_default());
}

struct Failure(LumenRsStatus, String);

impl From<Error> for Failure {
    fn from(e: Error) -> Self {
        let status = match &e {
            Error::Io { .. } | Error::InvalidPath(_) => LumenRsStatus::Io,
            Error::Json { .. } => LumenRsStatus::InvalidJson,
            Error::Schema(_) => LumenRsStatus::Schema,
            Error::UnsupportedVersion(_) => LumenRsStatus::UnsupportedVersion,
            Error::CorruptHistory { .. } => LumenRsStatus::Corrupt,
            Error::WouldTouchOriginal(_) => LumenRsStatus::WouldTouchOriginal,
        };
        Failure(status, e.to_string())
    }
}

impl From<serde_json::Error> for Failure {
    fn from(e: serde_json::Error) -> Self {
        Failure(LumenRsStatus::InvalidJson, e.to_string())
    }
}

type FfiResult<T> = Result<T, Failure>;

/// Runs `body`, maps errors and panics to a status, and records the message.
fn guard(body: impl FnOnce() -> FfiResult<()>) -> LumenRsStatus {
    match catch_unwind(AssertUnwindSafe(body)) {
        Ok(Ok(())) => {
            set_error("");
            LumenRsStatus::Ok
        }
        Ok(Err(Failure(status, message))) => {
            set_error(&message);
            status
        }
        Err(_) => {
            set_error("internal error (panic)");
            LumenRsStatus::Internal
        }
    }
}

/// Borrows a C string argument as UTF-8.
fn arg<'a>(ptr: *const c_char, name: &str) -> FfiResult<&'a str> {
    if ptr.is_null() {
        return Err(Failure(
            LumenRsStatus::InvalidArgument,
            format!("{name} is NULL"),
        ));
    }
    // SAFETY: the caller passes a NUL-terminated string that stays valid for
    // the duration of the call (lumen_rs.h contract).
    unsafe { CStr::from_ptr(ptr) }.to_str().map_err(|_| {
        Failure(
            LumenRsStatus::InvalidArgument,
            format!("{name} is not UTF-8"),
        )
    })
}

fn opt_arg<'a>(ptr: *const c_char, name: &str) -> FfiResult<Option<&'a str>> {
    if ptr.is_null() {
        Ok(None)
    } else {
        arg(ptr, name).map(Some)
    }
}

/// Hands a string to the caller through an out pointer.
fn put(out: *mut *mut c_char, value: String) -> FfiResult<()> {
    if out.is_null() {
        return Err(Failure(
            LumenRsStatus::InvalidArgument,
            "out is NULL".into(),
        ));
    }
    let c = CString::new(value)
        .map_err(|_| Failure(LumenRsStatus::Internal, "string contains NUL".into()))?;
    // SAFETY: `out` is non-null and points to writable storage for one pointer.
    unsafe { *out = c.into_raw() };
    Ok(())
}

fn package_for_original(original: &str) -> FfiResult<Package> {
    Ok(Package::for_original(Path::new(original))?)
}

/// OEF version this build writes.
#[no_mangle]
pub extern "C" fn lumen_rs_oef_version() -> *const c_char {
    // Kept in sync with oef::CURRENT_VERSION by the test below.
    c"1.0".as_ptr()
}

#[no_mangle]
pub extern "C" fn lumen_rs_last_error() -> *const c_char {
    // The CString lives in thread-local storage until the next call on this thread.
    LAST_ERROR.with(|e| e.borrow().as_ptr())
}

/// # Safety
/// `s` must be NULL or a pointer returned by this library and not yet freed.
#[no_mangle]
pub unsafe extern "C" fn lumen_rs_string_free(s: *mut c_char) {
    if !s.is_null() {
        // SAFETY: per the contract, `s` came from CString::into_raw.
        drop(unsafe { CString::from_raw(s) });
    }
}

#[no_mangle]
pub extern "C" fn lumen_rs_oef_package_dir(
    original_path: *const c_char,
    out_path: *mut *mut c_char,
) -> LumenRsStatus {
    guard(|| {
        let dir = oef::package_dir_for(Path::new(arg(original_path, "original_path")?))?;
        put(out_path, dir.to_string_lossy().into_owned())
    })
}

#[no_mangle]
pub extern "C" fn lumen_rs_oef_validate(edit_json: *const c_char) -> LumenRsStatus {
    guard(|| {
        let value: serde_json::Value = serde_json::from_str(arg(edit_json, "edit_json")?)?;
        Ok(oef::validate_edit(&value)?)
    })
}

#[no_mangle]
pub extern "C" fn lumen_rs_oef_read_edit(
    original_path: *const c_char,
    copy_id: *const c_char,
    out_edit_json: *mut *mut c_char,
) -> LumenRsStatus {
    guard(|| {
        let original = arg(original_path, "original_path")?;
        let package = Package::open(&oef::package_dir_for(Path::new(original))?)?;
        let edit = match opt_arg(copy_id, "copy_id")? {
            None => package.read_edit()?,
            Some(id) => package.read_copy(id)?,
        };
        put(out_edit_json, serde_json::to_string(&edit)?)
    })
}

#[no_mangle]
pub extern "C" fn lumen_rs_oef_write_edit(
    original_path: *const c_char,
    copy_id: *const c_char,
    edit_json: *const c_char,
) -> LumenRsStatus {
    guard(|| {
        let package = package_for_original(arg(original_path, "original_path")?)?;
        let edit: Edit = serde_json::from_str(arg(edit_json, "edit_json")?)?;
        match opt_arg(copy_id, "copy_id")? {
            None => package.write_edit(&edit)?,
            Some(id) => package.write_copy(id, &edit)?,
        }
        Ok(())
    })
}

#[no_mangle]
pub extern "C" fn lumen_rs_oef_append_history(
    original_path: *const c_char,
    entry_json: *const c_char,
) -> LumenRsStatus {
    guard(|| {
        let package = package_for_original(arg(original_path, "original_path")?)?;
        let entry: HistoryEntry = serde_json::from_str(arg(entry_json, "entry_json")?)?;
        Ok(package.append_history(&entry)?)
    })
}

#[no_mangle]
pub extern "C" fn lumen_rs_oef_read_history(
    original_path: *const c_char,
    out_json: *mut *mut c_char,
) -> LumenRsStatus {
    guard(|| {
        let original = arg(original_path, "original_path")?;
        let dir: PathBuf = oef::package_dir_for(Path::new(original))?;
        let entries = if dir.is_dir() {
            Package::open(&dir)?.read_history()?
        } else {
            Vec::new()
        };
        put(out_json, serde_json::to_string(&entries)?)
    })
}

#[no_mangle]
pub extern "C" fn lumen_rs_oef_index_package(
    package_dir: *const c_char,
    out_json: *mut *mut c_char,
) -> LumenRsStatus {
    guard(|| {
        let package = Package::open(Path::new(arg(package_dir, "package_dir")?))?;
        put(
            out_json,
            serde_json::to_string(&oef::rebuild_index_entry(&package)?)?,
        )
    })
}

/// XXH64 of a file as 16 lower-case hex digits (ING-04).
#[no_mangle]
pub extern "C" fn lumen_rs_xxhash64_file(
    path: *const c_char,
    out_hex: *mut *mut c_char,
) -> LumenRsStatus {
    guard(|| put(out_hex, oef::xxhash64_file(Path::new(arg(path, "path")?))?))
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::ffi::CStr;
    use std::fs;

    fn c(s: &str) -> CString {
        CString::new(s).expect("no NUL")
    }

    fn take(ptr: *mut c_char) -> String {
        // SAFETY: ptr came from this library.
        let s = unsafe { CStr::from_ptr(ptr) }
            .to_str()
            .expect("utf8")
            .to_owned();
        unsafe { lumen_rs_string_free(ptr) };
        s
    }

    fn last_error() -> String {
        // SAFETY: static thread-local string.
        unsafe { CStr::from_ptr(lumen_rs_last_error()) }
            .to_str()
            .expect("utf8")
            .to_owned()
    }

    const EDIT: &str = r#"{"oef_version":"1.0",
      "asset":{"id":"0b7e1c2d-3e4f-4a5b-8c6d-7e8f9a0b1c2d","source":"IMG_0001.CR3","xxhash64":"9f1c2b3a4d5e6f70"},
      "engine":{"name":"lumen","version":"0.1.0","process":1},
      "global":{"tone":{"exposure_ev":0.35}},
      "meta":{"rating":4,"flag":"pick","keywords":["wedding"]}}"#;

    #[test]
    fn ffi_oef_version_matches_library() {
        // SAFETY: the pointer refers to a static NUL-terminated literal.
        let v = unsafe { CStr::from_ptr(lumen_rs_oef_version()) };
        assert_eq!(v.to_str().expect("utf8"), oef::CURRENT_VERSION);
    }

    #[test]
    fn aut_03_ffi_write_read_index_round_trip() {
        let tmp = tempfile::tempdir().expect("tempdir");
        let original = tmp.path().join("IMG_0001.CR3");
        fs::write(&original, b"RAW").expect("original");
        let orig = c(original.to_str().expect("utf8"));

        assert_eq!(
            lumen_rs_oef_write_edit(orig.as_ptr(), std::ptr::null(), c(EDIT).as_ptr()),
            LumenRsStatus::Ok
        );
        let mut out: *mut c_char = std::ptr::null_mut();
        assert_eq!(
            lumen_rs_oef_read_edit(orig.as_ptr(), std::ptr::null(), &mut out),
            LumenRsStatus::Ok
        );
        let back: serde_json::Value = serde_json::from_str(&take(out)).expect("json");
        assert_eq!(back["global"]["tone"]["exposure_ev"], 0.35);

        let mut dir: *mut c_char = std::ptr::null_mut();
        assert_eq!(
            lumen_rs_oef_package_dir(orig.as_ptr(), &mut dir),
            LumenRsStatus::Ok
        );
        let dir = take(dir);
        assert!(dir.ends_with("IMG_0001.lumen"));

        let mut rows: *mut c_char = std::ptr::null_mut();
        assert_eq!(
            lumen_rs_oef_index_package(c(&dir).as_ptr(), &mut rows),
            LumenRsStatus::Ok
        );
        let rows: serde_json::Value = serde_json::from_str(&take(rows)).expect("json");
        assert_eq!(rows[0]["stars"], 4);
        assert_eq!(rows[0]["flag"], "pick");
        assert_eq!(rows[0]["keywords"][0], "wedding");
        assert_eq!(rows[0]["virtual_copy_id"], serde_json::Value::Null);
        assert_eq!(fs::read(&original).expect("original"), b"RAW");
    }

    #[test]
    fn lib_04_ffi_history_append_and_read() {
        let tmp = tempfile::tempdir().expect("tempdir");
        let original = tmp.path().join("IMG_0002.NEF");
        fs::write(&original, b"RAW").expect("original");
        let orig = c(original.to_str().expect("utf8"));
        let mut out: *mut c_char = std::ptr::null_mut();
        assert_eq!(
            lumen_rs_oef_read_history(orig.as_ptr(), &mut out),
            LumenRsStatus::Ok
        );
        assert_eq!(take(out), "[]");
        let entry = c(
            r#"{"seq":1,"time":"2026-11-06T10:00:00Z","op":"set","path":"/global/tone/exposure_ev","value":0.5}"#,
        );
        assert_eq!(
            lumen_rs_oef_append_history(orig.as_ptr(), entry.as_ptr()),
            LumenRsStatus::Ok
        );
        assert_eq!(
            lumen_rs_oef_read_history(orig.as_ptr(), &mut out),
            LumenRsStatus::Ok
        );
        let entries: serde_json::Value = serde_json::from_str(&take(out)).expect("json");
        assert_eq!(entries.as_array().map(Vec::len), Some(1));
    }

    #[test]
    fn ing_04_ffi_xxhash64_file_matches_in_memory_hash() {
        let tmp = tempfile::tempdir().expect("tempdir");
        let path = tmp.path().join("big.bin");
        let data: Vec<u8> = (0..3_000_000u32).map(|i| (i % 251) as u8).collect();
        fs::write(&path, &data).expect("write");
        let mut out: *mut c_char = std::ptr::null_mut();
        assert_eq!(
            lumen_rs_xxhash64_file(c(path.to_str().expect("utf8")).as_ptr(), &mut out),
            LumenRsStatus::Ok
        );
        assert_eq!(take(out), oef::xxhash64_hex(&data));
    }

    #[test]
    fn ffi_errors_map_to_status_and_message() {
        assert_eq!(
            lumen_rs_oef_validate(std::ptr::null()),
            LumenRsStatus::InvalidArgument
        );
        assert!(last_error().contains("NULL"));
        assert_eq!(
            lumen_rs_oef_validate(c("{not json").as_ptr()),
            LumenRsStatus::InvalidJson
        );
        let bad = EDIT.replace("0.35", "99");
        assert_eq!(
            lumen_rs_oef_validate(c(&bad).as_ptr()),
            LumenRsStatus::Schema
        );
        assert!(!last_error().is_empty());
        assert_eq!(lumen_rs_oef_validate(c(EDIT).as_ptr()), LumenRsStatus::Ok);
        assert_eq!(last_error(), "");
        let mut out: *mut c_char = std::ptr::null_mut();
        assert_eq!(
            lumen_rs_oef_read_edit(
                c("/nonexistent/IMG_9.CR3").as_ptr(),
                std::ptr::null(),
                &mut out
            ),
            LumenRsStatus::Io
        );
        assert!(out.is_null());
    }
}
