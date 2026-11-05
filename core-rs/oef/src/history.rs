//! `history.jsonl`: append-only edit steps (LIB-04).

use std::fs::{self, OpenOptions};
use std::io::Write;
use std::path::Path;

use serde::{Deserialize, Serialize};
use serde_json::Value;

use crate::error::{io_err, Error, Result};
use crate::validate::validate_history_entry;

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct HistoryEntry {
    pub seq: u64,
    /// RFC 3339 timestamp.
    pub time: String,
    pub op: String,
    /// JSON Pointer into `edit.json`.
    pub path: String,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub value: Option<Value>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub prev: Option<Value>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub label: Option<String>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub ai: Option<bool>,
}

/// Validates and appends one entry, then fsyncs. A crash mid-append can leave
/// at most a truncated last line, which [`read_history`] drops.
pub fn append_history(file: &Path, entry: &HistoryEntry) -> Result<()> {
    let value = serde_json::to_value(entry).map_err(|source| Error::Json {
        path: file.to_path_buf(),
        source,
    })?;
    validate_history_entry(&value)?;
    let mut line = value.to_string();
    line.push('\n');
    let mut f = OpenOptions::new()
        .create(true)
        .append(true)
        .open(file)
        .map_err(io_err(file))?;
    f.write_all(line.as_bytes()).map_err(io_err(file))?;
    f.sync_all().map_err(io_err(file))?;
    Ok(())
}

/// Reads all entries. A missing file is an empty history. A corrupt last
/// line without a trailing newline is treated as an interrupted append and
/// dropped; any other corrupt line is an error.
pub fn read_history(file: &Path) -> Result<Vec<HistoryEntry>> {
    let text = match fs::read_to_string(file) {
        Ok(t) => t,
        Err(e) if e.kind() == std::io::ErrorKind::NotFound => return Ok(Vec::new()),
        Err(e) => return Err(io_err(file)(e)),
    };
    let complete = text.ends_with('\n');
    let lines: Vec<&str> = text.lines().collect();
    let mut out = Vec::with_capacity(lines.len());
    for (i, line) in lines.iter().enumerate() {
        if line.trim().is_empty() {
            continue;
        }
        let is_last = i + 1 == lines.len();
        match serde_json::from_str::<HistoryEntry>(line) {
            Ok(entry) => out.push(entry),
            Err(_) if is_last && !complete => break,
            Err(e) => {
                return Err(Error::CorruptHistory {
                    line: i + 1,
                    message: e.to_string(),
                })
            }
        }
    }
    Ok(out)
}
