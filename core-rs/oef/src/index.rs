//! Rebuild a library index row from a package (NFR-R3: the database is a
//! cache that can be rebuilt from sidecars). Fields mirror the `asset`,
//! `edit_state` and `rating` tables in PRD 6.5.

use serde::Serialize;
use serde_json::Value;

use crate::error::Result;
use crate::model::Edit;
use crate::package::Package;

#[derive(Debug, Clone, PartialEq, Serialize)]
pub struct IndexEntry {
    pub asset_id: String,
    pub source: String,
    pub xxhash64: String,
    /// `None` for the master edit, the copy id for a virtual copy.
    pub virtual_copy_id: Option<String>,
    pub settings_hash: String,
    pub has_pixels: bool,
    pub stars: u8,
    pub flag: String,
    pub color_label: String,
    pub keywords: Vec<String>,
    /// The whole edit document, so the library can filter on any edit field
    /// (LIB-02) and list snapshots (LIB-05).
    pub edit: Value,
}

/// Stable hash of the rendering settings (global, layers, crop): FNV-1a 64
/// over canonical JSON (object keys sorted). Metadata changes do not alter it.
pub fn settings_hash(edit: &Edit) -> String {
    let settings = serde_json::json!({
        "process": edit.engine.process,
        "global": edit.global,
        "layers": edit.layers,
        "crop": edit.crop,
    });
    // serde_json::Map is a BTreeMap (no preserve_order feature), so
    // to_string() emits keys in sorted order.
    let canonical = Value::to_string(&settings);
    let mut hash: u64 = 0xcbf2_9ce4_8422_2325;
    for byte in canonical.as_bytes() {
        hash ^= u64::from(*byte);
        hash = hash.wrapping_mul(0x0000_0100_0000_01b3);
    }
    format!("{hash:016x}")
}

fn entry_for(edit: &Edit, copy_id: Option<String>) -> IndexEntry {
    let meta = edit.meta.clone().unwrap_or_default();
    IndexEntry {
        asset_id: edit.asset.id.clone(),
        source: edit.asset.source.clone(),
        xxhash64: edit.asset.xxhash64.clone(),
        virtual_copy_id: copy_id,
        settings_hash: settings_hash(edit),
        has_pixels: edit.layers.iter().any(|l| l.pixels.is_some()),
        stars: meta.rating.unwrap_or(0),
        flag: meta.flag.unwrap_or_else(|| "none".to_string()),
        color_label: meta.color_label.unwrap_or_else(|| "none".to_string()),
        keywords: meta.keywords,
        edit: serde_json::to_value(edit).unwrap_or(Value::Null),
    }
}

/// Index rows for the master edit and every virtual copy in a package.
pub fn rebuild_index_entry(package: &Package) -> Result<Vec<IndexEntry>> {
    let mut rows = vec![entry_for(&package.read_edit()?, None)];
    for copy_id in package.copy_ids()? {
        let edit = package.read_copy(&copy_id)?;
        rows.push(entry_for(&edit, Some(copy_id)));
    }
    Ok(rows)
}
