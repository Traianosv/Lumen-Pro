//! The sidecar package folder (PRD 6.4):
//!
//! ```text
//! IMG_0001.lumen/
//!   edit.json        current settings (master edit)
//!   history.jsonl    append-only edit steps
//!   copies/<id>/edit.json   virtual copies (ADR-003)
//!   masks/  pixels/  preview.jpg  c2pa.json
//! ```

use std::fs;
use std::path::{Path, PathBuf};

use serde_json::Value;

use crate::atomic::write_atomic;
use crate::error::{io_err, Error, Result};
use crate::history::{append_history, read_history, HistoryEntry};
use crate::migrate::migrate;
use crate::model::Edit;
use crate::validate::validate_edit;

pub const EDIT_FILE: &str = "edit.json";
pub const HISTORY_FILE: &str = "history.jsonl";
pub const COPIES_DIR: &str = "copies";

/// `IMG_0001.CR3` -> `IMG_0001.lumen` in the same folder.
pub fn package_dir_for(original: &Path) -> Result<PathBuf> {
    let stem = original
        .file_stem()
        .filter(|s| !s.is_empty())
        .ok_or_else(|| Error::InvalidPath(original.to_path_buf()))?;
    let mut name = stem.to_os_string();
    name.push(".lumen");
    Ok(original.with_file_name(name))
}

#[derive(Debug, Clone)]
pub struct Package {
    dir: PathBuf,
}

impl Package {
    /// Opens (creating if needed) the package folder for `original`. The
    /// original is only checked for existence; it is never opened for writing.
    pub fn for_original(original: &Path) -> Result<Self> {
        if !original.is_file() {
            return Err(Error::InvalidPath(original.to_path_buf()));
        }
        let dir = package_dir_for(original)?;
        if dir.exists() && !dir.is_dir() {
            return Err(Error::WouldTouchOriginal(dir));
        }
        fs::create_dir_all(&dir).map_err(io_err(&dir))?;
        Ok(Package { dir })
    }

    /// Opens an existing package folder.
    pub fn open(dir: &Path) -> Result<Self> {
        if !dir.is_dir() {
            return Err(Error::InvalidPath(dir.to_path_buf()));
        }
        Ok(Package {
            dir: dir.to_path_buf(),
        })
    }

    pub fn dir(&self) -> &Path {
        &self.dir
    }

    pub fn edit_path(&self) -> PathBuf {
        self.dir.join(EDIT_FILE)
    }

    pub fn history_path(&self) -> PathBuf {
        self.dir.join(HISTORY_FILE)
    }

    fn copy_dir(&self, copy_id: &str) -> Result<PathBuf> {
        let valid = !copy_id.is_empty()
            && copy_id.len() <= 64
            && copy_id
                .chars()
                .all(|c| c.is_ascii_alphanumeric() || c == '_' || c == '-');
        if !valid {
            return Err(Error::InvalidPath(PathBuf::from(copy_id)));
        }
        Ok(self.dir.join(COPIES_DIR).join(copy_id))
    }

    pub fn read_edit(&self) -> Result<Edit> {
        read_edit_file(&self.edit_path())
    }

    /// Validates against the schema, then writes `edit.json` atomically.
    pub fn write_edit(&self, edit: &Edit) -> Result<()> {
        write_edit_file(&self.edit_path(), edit)
    }

    pub fn append_history(&self, entry: &HistoryEntry) -> Result<()> {
        append_history(&self.history_path(), entry)
    }

    pub fn read_history(&self) -> Result<Vec<HistoryEntry>> {
        read_history(&self.history_path())
    }

    /// Writes a virtual copy (LIB-03). `edit.copy.id` must equal `copy_id`.
    pub fn write_copy(&self, copy_id: &str, edit: &Edit) -> Result<()> {
        if edit.copy.as_ref().map(|c| c.id.as_str()) != Some(copy_id) {
            return Err(Error::Schema(vec![format!(
                "virtual copy edit must have copy.id = '{copy_id}'"
            )]));
        }
        let dir = self.copy_dir(copy_id)?;
        fs::create_dir_all(&dir).map_err(io_err(&dir))?;
        write_edit_file(&dir.join(EDIT_FILE), edit)
    }

    pub fn read_copy(&self, copy_id: &str) -> Result<Edit> {
        read_edit_file(&self.copy_dir(copy_id)?.join(EDIT_FILE))
    }

    /// Ids of all virtual copies, sorted.
    pub fn copy_ids(&self) -> Result<Vec<String>> {
        let root = self.dir.join(COPIES_DIR);
        let entries = match fs::read_dir(&root) {
            Ok(e) => e,
            Err(e) if e.kind() == std::io::ErrorKind::NotFound => return Ok(Vec::new()),
            Err(e) => return Err(io_err(&root)(e)),
        };
        let mut ids = Vec::new();
        for entry in entries {
            let entry = entry.map_err(io_err(&root))?;
            if entry.path().join(EDIT_FILE).is_file() {
                ids.push(entry.file_name().to_string_lossy().into_owned());
            }
        }
        ids.sort();
        Ok(ids)
    }
}

fn read_edit_file(path: &Path) -> Result<Edit> {
    let text = fs::read_to_string(path).map_err(io_err(path))?;
    let mut value: Value = serde_json::from_str(&text).map_err(|source| Error::Json {
        path: path.to_path_buf(),
        source,
    })?;
    migrate(&mut value)?;
    validate_edit(&value)?;
    serde_json::from_value(value).map_err(|source| Error::Json {
        path: path.to_path_buf(),
        source,
    })
}

fn write_edit_file(path: &Path, edit: &Edit) -> Result<()> {
    let value = serde_json::to_value(edit).map_err(|source| Error::Json {
        path: path.to_path_buf(),
        source,
    })?;
    validate_edit(&value)?;
    let mut text = serde_json::to_string_pretty(&value).map_err(|source| Error::Json {
        path: path.to_path_buf(),
        source,
    })?;
    text.push('\n');
    write_atomic(path, text.as_bytes())
}
