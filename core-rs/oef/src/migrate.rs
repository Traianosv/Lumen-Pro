//! Version migration. Each step upgrades a document by one minor version;
//! a higher MAJOR than this library supports is rejected, never guessed.

use serde_json::Value;

use crate::error::{Error, Result};

/// The OEF version this library writes.
pub const CURRENT_VERSION: &str = "1.0";

const SUPPORTED_MAJOR: u64 = 1;

fn parse(version: &str) -> Option<(u64, u64)> {
    let (major, minor) = version.split_once('.')?;
    Some((major.parse().ok()?, minor.parse().ok()?))
}

/// Upgrades `doc` in place to [`CURRENT_VERSION`]. Returns true if anything
/// changed.
///
/// - Same version: no change.
/// - Newer minor of the same major (e.g. 1.3 read by a 1.0 library): rejected,
///   because fields this library does not know would be dropped on write.
/// - Newer or unknown major: rejected.
pub fn migrate(doc: &mut Value) -> Result<bool> {
    let version = doc
        .get("oef_version")
        .and_then(Value::as_str)
        .ok_or_else(|| Error::UnsupportedVersion("<missing>".to_string()))?
        .to_string();
    let (major, minor) =
        parse(&version).ok_or_else(|| Error::UnsupportedVersion(version.clone()))?;
    let (cur_major, cur_minor) = parse(CURRENT_VERSION).expect("CURRENT_VERSION is valid");
    if major != SUPPORTED_MAJOR || (major == cur_major && minor > cur_minor) {
        return Err(Error::UnsupportedVersion(version));
    }
    // No earlier 1.x versions exist yet; future steps go here, e.g.
    // `if minor == 0 { upgrade_1_0_to_1_1(doc); minor = 1; changed = true; }`.
    Ok(false)
}
