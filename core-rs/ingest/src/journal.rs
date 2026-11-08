//! Resume journal (ING-04 "resume after interruption", PRD 7.7).
//!
//! An append-only JSON Lines file, one entry per finished source file. Each
//! line is fsynced, so after a crash or power loss every entry before the
//! last line is intact; a torn last line is ignored. Later entries for the
//! same source replace earlier ones.
//!
//! `File::sync_data`: https://doc.rust-lang.org/std/fs/struct.File.html#method.sync_data
//! `Metadata::modified`: https://doc.rust-lang.org/std/fs/struct.Metadata.html#method.modified

use std::collections::HashMap;
use std::fs::{self, File, OpenOptions};
use std::io::{self, Write};
use std::path::{Path, PathBuf};
use std::time::UNIX_EPOCH;

use serde::{Deserialize, Serialize};

use crate::copy::CopyReport;
use crate::error::{Error, Result};

/// Size and modification time of a source file. A journal entry only counts
/// for a file whose stamp still matches (a reformatted card reuses names).
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
pub struct SourceStamp {
    pub size: u64,
    /// Milliseconds since the Unix epoch.
    pub mtime_ms: i64,
}

impl SourceStamp {
    pub fn of(path: &Path) -> io::Result<SourceStamp> {
        let meta = fs::metadata(path)?;
        let mtime_ms = match meta.modified()?.duration_since(UNIX_EPOCH) {
            Ok(d) => i64::try_from(d.as_millis()).unwrap_or(i64::MAX),
            Err(e) => -i64::try_from(e.duration().as_millis()).unwrap_or(i64::MAX),
        };
        Ok(SourceStamp {
            size: meta.len(),
            mtime_ms,
        })
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum EntryState {
    /// Every destination holds a verified copy.
    Verified,
    /// At least one destination failed; the file must be copied again.
    Failed,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct JournalEntry {
    /// Source key, normally the path relative to the card root.
    pub source: String,
    #[serde(flatten)]
    pub stamp: SourceStamp,
    pub xxhash64: String,
    pub destinations: Vec<PathBuf>,
    pub state: EntryState,
}

impl JournalEntry {
    /// Entry for a finished copy: `Verified` only when every destination is.
    pub fn verified(source: &str, stamp: SourceStamp, report: &CopyReport) -> JournalEntry {
        JournalEntry {
            source: source.to_string(),
            stamp,
            xxhash64: report.xxhash64.clone(),
            destinations: report
                .destinations
                .iter()
                .map(|d| d.path().to_path_buf())
                .collect(),
            state: if report.all_verified() {
                EntryState::Verified
            } else {
                EntryState::Failed
            },
        }
    }
}

pub struct Journal {
    path: PathBuf,
    entries: HashMap<String, JournalEntry>,
}

impl Journal {
    /// Opens (creating if needed) the journal at `path` and loads its entries.
    pub fn open(path: &Path) -> Result<Journal> {
        let err = |e: io::Error| Error::Journal {
            path: path.to_path_buf(),
            source: e,
        };
        if let Some(dir) = path.parent() {
            fs::create_dir_all(dir).map_err(err)?;
        }
        let text = match fs::read_to_string(path) {
            Ok(t) => t,
            Err(e) if e.kind() == io::ErrorKind::NotFound => String::new(),
            Err(e) => return Err(err(e)),
        };
        let lines: Vec<&str> = text.lines().filter(|l| !l.trim().is_empty()).collect();
        let mut entries = HashMap::new();
        for (i, line) in lines.iter().enumerate() {
            match serde_json::from_str::<JournalEntry>(line) {
                Ok(entry) => {
                    entries.insert(entry.source.clone(), entry);
                }
                // A torn last line is what a crash mid-append leaves behind.
                Err(_) if i + 1 == lines.len() && !text.ends_with('\n') => {}
                Err(e) => {
                    return Err(Error::CorruptJournal {
                        path: path.to_path_buf(),
                        line: i + 1,
                        message: e.to_string(),
                    })
                }
            }
        }
        Ok(Journal {
            path: path.to_path_buf(),
            entries,
        })
    }

    /// Appends `entry` and fsyncs it before returning.
    pub fn record(&mut self, entry: &JournalEntry) -> Result<()> {
        let err = |e: io::Error| Error::Journal {
            path: self.path.clone(),
            source: e,
        };
        let mut line = serde_json::to_string(entry)
            .map_err(|e| err(io::Error::new(io::ErrorKind::InvalidData, e)))?;
        line.push('\n');
        let mut file: File = OpenOptions::new()
            .create(true)
            .append(true)
            .open(&self.path)
            .map_err(err)?;
        // Start on a fresh line if the previous run tore the last one.
        if needs_newline(&self.path).map_err(err)? {
            line.insert(0, '\n');
        }
        file.write_all(line.as_bytes()).map_err(err)?;
        file.sync_data().map_err(err)?;
        self.entries.insert(entry.source.clone(), entry.clone());
        Ok(())
    }

    /// The verified entry for `source`, if its stamp still matches.
    pub fn verified(&self, source: &str, stamp: &SourceStamp) -> Option<&JournalEntry> {
        self.entries
            .get(source)
            .filter(|e| e.state == EntryState::Verified && &e.stamp == stamp)
    }

    pub fn entries(&self) -> impl Iterator<Item = &JournalEntry> {
        self.entries.values()
    }
}

/// True when the file's last byte is not a newline. Reads one byte, so
/// appending stays O(1) for journals of thousands of files.
/// `Seek`: https://doc.rust-lang.org/std/io/trait.Seek.html
fn needs_newline(path: &Path) -> io::Result<bool> {
    use std::io::{Read, Seek, SeekFrom};
    let mut file = File::open(path)?;
    if file.metadata()?.len() == 0 {
        return Ok(false);
    }
    file.seek(SeekFrom::End(-1))?;
    let mut last = [0u8; 1];
    file.read_exact(&mut last)?;
    Ok(last[0] != b'\n')
}
