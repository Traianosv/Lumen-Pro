//! Verified copy to several destinations at once (ING-04, ING-05).
//!
//! APIs used (checked against the docs):
//! - XXH64 streaming hasher: https://docs.rs/xxhash-rust/0.8.19/xxhash_rust/xxh64/struct.Xxh64.html
//! - `OpenOptions::create_new` (never clobber): https://doc.rust-lang.org/std/fs/struct.OpenOptions.html#method.create_new
//! - `File::sync_all` (data + metadata on disk): https://doc.rust-lang.org/std/fs/struct.File.html#method.sync_all
//! - `fs::rename` (atomic within one file system): https://doc.rust-lang.org/std/fs/fn.rename.html

use std::fs::{self, File, OpenOptions};
use std::io::{self, Read, Write};
use std::path::{Path, PathBuf};
use std::sync::atomic::{AtomicU64, Ordering};

use serde::{Deserialize, Serialize};
use xxhash_rust::xxh64::Xxh64;

use crate::error::{Error, Result};

/// Read size. Large reads keep UHS-II / CFexpress readers busy (NFR-P5).
pub const DEFAULT_CHUNK: usize = 4 * 1024 * 1024;

/// Tuning and test seams for [`copy_verified`].
pub struct CopyOptions<'a> {
    pub chunk_size: usize,
    /// Called with each destination's temp file after it is written and
    /// fsynced, just before it is read back for verification. Tests use it
    /// to simulate a drive that corrupts data.
    pub before_verify: Option<&'a dyn Fn(&Path)>,
}

impl Default for CopyOptions<'_> {
    fn default() -> Self {
        CopyOptions {
            chunk_size: DEFAULT_CHUNK,
            before_verify: None,
        }
    }
}

/// What happened at one destination.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(tag = "status", rename_all = "snake_case")]
pub enum DestOutcome {
    /// Copied, read back and matched the source hash.
    Verified { path: PathBuf },
    /// An identical file (same XXH64) was already there, e.g. after a crash
    /// between rename and journal write. Counts as verified.
    AlreadyPresent { path: PathBuf },
    /// The read-back hash differs; the bad copy was deleted.
    ChecksumMismatch {
        path: PathBuf,
        expected: String,
        actual: String,
    },
    /// A different file already has this name. It is never overwritten.
    Exists { path: PathBuf },
    /// The destination could not be written (full, read-only, removed).
    Failed { path: PathBuf, message: String },
}

impl DestOutcome {
    pub fn is_verified(&self) -> bool {
        matches!(
            self,
            DestOutcome::Verified { .. } | DestOutcome::AlreadyPresent { .. }
        )
    }

    pub fn path(&self) -> &Path {
        match self {
            DestOutcome::Verified { path }
            | DestOutcome::AlreadyPresent { path }
            | DestOutcome::ChecksumMismatch { path, .. }
            | DestOutcome::Exists { path }
            | DestOutcome::Failed { path, .. } => path,
        }
    }
}

/// Result of copying one source file.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct CopyReport {
    pub bytes: u64,
    /// XXH64 (seed 0) of the source, 16 lower-case hex digits (`asset.xxhash64`).
    pub xxhash64: String,
    /// One outcome per destination, in the order given.
    pub destinations: Vec<DestOutcome>,
}

impl CopyReport {
    pub fn all_verified(&self) -> bool {
        self.destinations.iter().all(DestOutcome::is_verified)
    }

    pub fn any_verified(&self) -> bool {
        self.destinations.iter().any(DestOutcome::is_verified)
    }
}

/// Copies `source` to every path in `destinations` (ING-05) and verifies each
/// copy (ING-04). The source is opened read-only (NFR-R1). Parent folders are
/// created as needed.
pub fn copy_verified(
    source: &Path,
    destinations: &[PathBuf],
    options: &CopyOptions,
) -> Result<CopyReport> {
    let file = File::open(source).map_err(|e| Error::SourceLost {
        path: source.to_path_buf(),
        source: e,
    })?;
    copy_impl(file, source, destinations, options)
}

/// Like [`copy_verified`], reading from any byte stream (camera transfers,
/// tests). Read errors are reported as [`Error::SourceLost`].
pub fn copy_verified_from(
    source: impl Read,
    destinations: &[PathBuf],
    options: &CopyOptions,
) -> Result<CopyReport> {
    copy_impl(source, Path::new("<stream>"), destinations, options)
}

/// A destination being written: its final path and open temp file.
struct Pending {
    target: PathBuf,
    temp: PathBuf,
    file: File,
}

fn copy_impl(
    mut source: impl Read,
    source_path: &Path,
    destinations: &[PathBuf],
    options: &CopyOptions,
) -> Result<CopyReport> {
    if destinations.is_empty() {
        return Err(Error::NoDestinations);
    }
    // Slot per destination: either an outcome already decided, or a writer.
    let mut outcomes: Vec<Option<DestOutcome>> = vec![None; destinations.len()];
    let mut pending: Vec<(usize, Pending)> = Vec::new();
    let mut existing: Vec<usize> = Vec::new();
    for (i, target) in destinations.iter().enumerate() {
        if target.exists() {
            existing.push(i);
            continue;
        }
        match open_temp(target) {
            Ok(p) => pending.push((i, p)),
            Err(e) => outcomes[i] = Some(failed(target, &e)),
        }
    }

    let mut hasher = Xxh64::new(0);
    let mut bytes = 0u64;
    let mut buf = vec![0u8; options.chunk_size.max(64 * 1024)];
    loop {
        let n = match source.read(&mut buf) {
            Ok(0) => break,
            Ok(n) => n,
            Err(e) if e.kind() == io::ErrorKind::Interrupted => continue,
            Err(e) => {
                for (_, p) in pending {
                    discard(p);
                }
                return Err(Error::SourceLost {
                    path: source_path.to_path_buf(),
                    source: e,
                });
            }
        };
        hasher.update(&buf[..n]);
        bytes += n as u64;
        let mut still = Vec::with_capacity(pending.len());
        for (i, mut p) in pending {
            match p.file.write_all(&buf[..n]) {
                Ok(()) => still.push((i, p)),
                Err(e) => {
                    outcomes[i] = Some(failed(&p.target, &e));
                    discard(p);
                }
            }
        }
        pending = still;
    }
    let digest = format!("{:016x}", hasher.digest());

    for (i, p) in pending {
        outcomes[i] = Some(finish(p, &digest, options));
    }
    for i in existing {
        let target = &destinations[i];
        outcomes[i] = Some(match hash_file(target) {
            Ok(h) if h == digest => DestOutcome::AlreadyPresent {
                path: target.clone(),
            },
            Ok(_) => DestOutcome::Exists {
                path: target.clone(),
            },
            Err(e) => failed(target, &e),
        });
    }
    Ok(CopyReport {
        bytes,
        xxhash64: digest,
        destinations: outcomes.into_iter().flatten().collect(),
    })
}

/// fsync, read back, compare, then rename into place and fsync the folder.
fn finish(p: Pending, digest: &str, options: &CopyOptions) -> DestOutcome {
    let Pending { target, temp, file } = p;
    if let Err(e) = file.sync_all() {
        let _ = fs::remove_file(&temp);
        return failed(&target, &e);
    }
    drop(file);
    if let Some(hook) = options.before_verify {
        hook(&temp);
    }
    let actual = match hash_file(&temp) {
        Ok(h) => h,
        Err(e) => {
            let _ = fs::remove_file(&temp);
            return failed(&target, &e);
        }
    };
    if actual != digest {
        let _ = fs::remove_file(&temp);
        return DestOutcome::ChecksumMismatch {
            path: target,
            expected: digest.to_string(),
            actual,
        };
    }
    // Another writer may have created the name while we copied.
    if target.exists() {
        let _ = fs::remove_file(&temp);
        return DestOutcome::Exists { path: target };
    }
    let placed = fs::rename(&temp, &target).and_then(|()| sync_dir(&target));
    match placed {
        Ok(()) => DestOutcome::Verified { path: target },
        Err(e) => {
            let _ = fs::remove_file(&temp);
            failed(&target, &e)
        }
    }
}

fn failed(target: &Path, e: &io::Error) -> DestOutcome {
    DestOutcome::Failed {
        path: target.to_path_buf(),
        message: e.to_string(),
    }
}

fn discard(p: Pending) {
    drop(p.file);
    let _ = fs::remove_file(&p.temp);
}

/// Prefix of temp files for `target`; also used to clear stale ones left by a
/// killed import.
fn temp_prefix(target: &Path) -> io::Result<String> {
    let name = target.file_name().ok_or_else(|| {
        io::Error::new(io::ErrorKind::InvalidInput, "destination has no file name")
    })?;
    Ok(format!(".{}.ingest-", name.to_string_lossy()))
}

fn open_temp(target: &Path) -> io::Result<Pending> {
    static COUNTER: AtomicU64 = AtomicU64::new(0);
    let dir = target
        .parent()
        .filter(|d| !d.as_os_str().is_empty())
        .ok_or_else(|| io::Error::new(io::ErrorKind::InvalidInput, "destination has no folder"))?;
    fs::create_dir_all(dir)?;
    let prefix = temp_prefix(target)?;
    remove_stale_temps(dir, &prefix);
    let n = COUNTER.fetch_add(1, Ordering::Relaxed);
    let temp = dir.join(format!("{prefix}{}-{n}", std::process::id()));
    let file = OpenOptions::new()
        .write(true)
        .create_new(true)
        .open(&temp)?;
    Ok(Pending {
        target: target.to_path_buf(),
        temp,
        file,
    })
}

/// Deletes temp files for this target left by an earlier, interrupted run.
fn remove_stale_temps(dir: &Path, prefix: &str) {
    let Ok(entries) = fs::read_dir(dir) else {
        return;
    };
    for entry in entries.flatten() {
        if entry.file_name().to_string_lossy().starts_with(prefix) {
            let _ = fs::remove_file(entry.path());
        }
    }
}

fn sync_dir(target: &Path) -> io::Result<()> {
    match target.parent() {
        Some(dir) => File::open(dir)?.sync_all(),
        None => Ok(()),
    }
}

fn hash_file(path: &Path) -> io::Result<String> {
    let mut file = File::open(path)?;
    let mut hasher = Xxh64::new(0);
    let mut buf = vec![0u8; DEFAULT_CHUNK];
    loop {
        let n = file.read(&mut buf)?;
        if n == 0 {
            break;
        }
        hasher.update(&buf[..n]);
    }
    Ok(format!("{:016x}", hasher.digest()))
}
