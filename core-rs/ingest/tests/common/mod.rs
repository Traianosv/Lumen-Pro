//! Shared helpers for the ingest integration tests.
#![allow(dead_code)]

use std::fs;
use std::path::{Path, PathBuf};

/// Deterministic pseudo-random bytes (no rand dependency).
pub fn bytes(len: usize, seed: u64) -> Vec<u8> {
    let mut x = seed.wrapping_mul(0x9E37_79B9_7F4A_7C15) | 1;
    (0..len)
        .map(|_| {
            x ^= x << 13;
            x ^= x >> 7;
            x ^= x << 17;
            (x >> 24) as u8
        })
        .collect()
}

pub fn card_file(dir: &Path, name: &str, len: usize, seed: u64) -> PathBuf {
    let path = dir.join(name);
    fs::write(&path, bytes(len, seed)).expect("write card file");
    path
}

pub fn leftovers(dir: &Path, keep: &str) -> Vec<String> {
    match fs::read_dir(dir) {
        Ok(entries) => entries
            .filter_map(|e| e.ok())
            .map(|e| e.file_name().to_string_lossy().into_owned())
            .filter(|n| n != keep)
            .collect(),
        Err(_) => Vec::new(),
    }
}
