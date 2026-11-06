//! Open Edit Format (OEF) v1 — PRD 6.4, AUT-03, NFR-R1, NFR-R2, LIB-04.
//!
//! An OEF package sits next to the original: `IMG_0001.CR3` + `IMG_0001.lumen/`.
//! This crate reads, validates, writes (atomically), appends history,
//! migrates between versions and rebuilds index entries from a package.
//! It never opens the original for writing (NFR-R1).

mod atomic;
mod error;
mod history;
mod index;
mod migrate;
mod model;
mod package;
mod validate;

pub use atomic::{write_atomic, write_atomic_with};
pub use error::{Error, Result};
pub use history::{append_history, read_history, HistoryEntry};
pub use index::{rebuild_index_entry, settings_hash, IndexEntry};
pub use migrate::{migrate, CURRENT_VERSION};
pub use model::*;
pub use package::{package_dir_for, Package};
pub use validate::{schema, validate_edit, validate_history_entry};

/// XXH64 (seed 0) of a byte slice as 16 lower-case hex digits (`asset.xxhash64`).
pub fn xxhash64_hex(bytes: &[u8]) -> String {
    format!("{:016x}", xxhash_rust::xxh64::xxh64(bytes, 0))
}

/// XXH64 (seed 0) of a file, streamed in 1 MiB chunks (ING-04, `asset.xxhash64`).
pub fn xxhash64_file(path: &std::path::Path) -> Result<String> {
    use std::io::Read;
    let mut file = std::fs::File::open(path).map_err(error::io_err(path))?;
    let mut hasher = xxhash_rust::xxh64::Xxh64::new(0);
    let mut buf = vec![0u8; 1 << 20];
    loop {
        let n = file.read(&mut buf).map_err(error::io_err(path))?;
        if n == 0 {
            break;
        }
        hasher.update(&buf[..n]);
    }
    Ok(format!("{:016x}", hasher.digest()))
}
