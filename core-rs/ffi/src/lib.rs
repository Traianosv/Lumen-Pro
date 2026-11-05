//! C ABI over the Rust core. This is the only crate allowed to use `unsafe`
//! (CLAUDE.md); the workspace forbids it everywhere else.

use std::ffi::c_char;

/// OEF version this build writes, as a NUL-terminated static string.
#[no_mangle]
pub extern "C" fn lumen_rs_oef_version() -> *const c_char {
    // Kept in sync with oef::CURRENT_VERSION by the test below.
    c"1.0".as_ptr()
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::ffi::CStr;

    #[test]
    fn ffi_oef_version_matches_library() {
        // SAFETY: the pointer refers to a static NUL-terminated literal.
        let v = unsafe { CStr::from_ptr(lumen_rs_oef_version()) };
        assert_eq!(v.to_str().expect("utf8"), oef::CURRENT_VERSION);
    }
}
