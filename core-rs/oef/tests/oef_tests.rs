//! OEF v1 tests — playbook step 1.5. Covers AUT-03, NFR-R1, NFR-R2, LIB-04.

use std::fs;
use std::io::{BufRead, BufReader, Write};
use std::path::{Path, PathBuf};
use std::process::{Command, Stdio};
use std::time::{Duration, Instant};

use oef::*;
use serde_json::{json, Value};

/// Deterministic generator so failures reproduce (no rand dependency).
struct Lcg(u64);

impl Lcg {
    fn next(&mut self) -> u64 {
        self.0 = self
            .0
            .wrapping_mul(6_364_136_223_846_793_005)
            .wrapping_add(1_442_695_040_888_963_407);
        self.0 >> 33
    }
    fn range(&mut self, lo: f64, hi: f64) -> f64 {
        let unit = (self.next() % 1_000_000) as f64 / 1_000_000.0;
        // Round to 3 decimals so values survive JSON exactly.
        ((lo + unit * (hi - lo)) * 1000.0).round() / 1000.0
    }
    fn pick<'a>(&mut self, items: &[&'a str]) -> &'a str {
        items[(self.next() as usize) % items.len()]
    }
}

fn asset(n: u64) -> Asset {
    Asset {
        id: format!("0b7e{n:04x}-1c2d-4e5f-8a9b-{n:012x}"),
        source: format!("IMG_{n:04}.CR3"),
        xxhash64: format!("{:016x}", n.wrapping_mul(0x9e37_79b9_7f4a_7c15)),
    }
}

fn generated_edit(n: u64) -> Edit {
    let mut r = Lcg(n + 1);
    let mut edit = Edit::new(asset(n), "0.1.0");
    edit.global = Global {
        wb: Some(WhiteBalance {
            temp_k: Some(r.range(2000.0, 12000.0)),
            tint: Some(r.range(-150.0, 150.0)),
        }),
        tone: Some(Tone {
            exposure_ev: Some(r.range(-5.0, 5.0)),
            contrast: Some(r.range(-100.0, 100.0)),
            highlights: Some(r.range(-100.0, 100.0)),
            shadows: Some(r.range(-100.0, 100.0)),
            whites: if n.is_multiple_of(2) {
                Some(r.range(-100.0, 100.0))
            } else {
                None
            },
            blacks: None,
        }),
        curve: Some(Curves {
            luma: Some(vec![[0.0, 0.0], [0.25, r.range(0.0, 0.5)], [1.0, 1.0]]),
            ..Curves::default()
        }),
    };
    for i in 0..(n % 4) {
        let mut adjust = serde_json::Map::new();
        adjust.insert("exposure_ev".into(), json!(r.range(-2.0, 2.0)));
        adjust.insert("clarity".into(), json!(r.range(-100.0, 100.0)));
        edit.layers.push(Layer {
            id: format!("l{i}"),
            kind: LayerType::Adjust,
            name: Some(format!("Layer {i}")),
            opacity: Some(r.range(0.0, 1.0)),
            blend: Some(
                r.pick(&["normal", "multiply", "screen", "luminosity"])
                    .to_string(),
            ),
            visible: Some(true),
            mask: Some(Mask {
                ops: vec![
                    MaskOp {
                        op: "add".into(),
                        kind: r.pick(&["ai_subject", "ai_sky", "radial"]).into(),
                        strokes: None,
                        cache: Some(format!("masks/l{i}.png")),
                        params: None,
                    },
                    MaskOp {
                        op: "subtract".into(),
                        kind: "brush".into(),
                        strokes: Some(format!("masks/l{i}_s1.bin")),
                        cache: None,
                        params: None,
                    },
                ],
            }),
            adjust: Some(adjust),
            pixels: None,
            lut: None,
        });
    }
    if n.is_multiple_of(3) {
        edit.crop = Some(Crop {
            angle: Some(r.range(-10.0, 10.0)),
            rect: [0.02, 0.0, 0.97, 1.0],
            aspect: Some("3:2".into()),
        });
    }
    let mut iptc = serde_json::Map::new();
    iptc.insert("headline".into(), json!(format!("Image {n}")));
    iptc.insert("creator".into(), json!(["Traianos Vasileiou"]));
    edit.meta = Some(Meta {
        rating: Some((n % 6) as u8),
        flag: Some(r.pick(&["none", "pick", "reject"]).into()),
        color_label: Some(r.pick(&["none", "red", "green", "purple"]).into()),
        keywords: vec!["wedding".into(), format!("guest-{n}")],
        iptc,
    });
    if n.is_multiple_of(5) {
        edit.snapshots.push(Snapshot {
            name: "Before retouch".into(),
            created: "2026-11-05T21:00:00Z".into(),
            global: edit.global.clone(),
            layers: Vec::new(),
            crop: None,
        });
    }
    if n.is_multiple_of(7) {
        edit.extensions
            .insert("com.example.viewer".into(), json!({"pinned": true}));
    }
    edit
}

/// A folder with a fake original file in it.
fn original_in(dir: &Path, name: &str) -> PathBuf {
    let path = dir.join(name);
    fs::write(&path, b"FAKE RAW BYTES \x00\x01\x02").expect("write original");
    path
}

fn prd_example() -> Value {
    // PRD 6.4 example, with the abridged "…" values filled in.
    json!({
      "oef_version": "1.0",
      "asset": {"id": "0b7e1c2d-3e4f-4a5b-8c6d-7e8f9a0b1c2d", "source": "IMG_0001.CR3", "xxhash64": "9f1c2b3a4d5e6f70"},
      "engine": {"name": "lumen", "version": "1.0.0", "process": 1},
      "global": {
        "wb": {"temp_k": 5450, "tint": 6},
        "tone": {"exposure_ev": 0.35, "contrast": 8, "highlights": -40, "shadows": 25},
        "curve": {"luma": [[0,0],[0.25,0.22],[0.75,0.80],[1,1]]}
      },
      "layers": [
        {"id": "l1", "type": "adjust", "name": "Subject lift", "opacity": 1.0,
         "mask": {"ops": [{"op": "add", "kind": "ai_subject"}, {"op": "subtract", "kind": "brush", "strokes": "masks/l1_s1.bin"}]},
         "adjust": {"exposure_ev": 0.2, "clarity": 10}}
      ],
      "crop": {"angle": -0.8, "rect": [0.02, 0.0, 0.97, 1.0]},
      "meta": {"rating": 4, "flag": "pick", "iptc": {"headline": "First dance", "creator": "Traianos Vasileiou"}}
    })
}

#[test]
fn aut_03_prd_example_validates_and_parses() {
    let value = prd_example();
    validate_edit(&value).expect("PRD 6.4 example is valid OEF");
    let edit: Edit = serde_json::from_value(value).expect("parses into the typed model");
    assert_eq!(edit.global.tone.and_then(|t| t.exposure_ev), Some(0.35));
}

#[test]
fn aut_03_round_trip_50_generated_edits() {
    let tmp = tempfile::tempdir().expect("tempdir");
    for n in 0..50 {
        let original = original_in(tmp.path(), &format!("IMG_{n:04}.CR3"));
        let pkg = Package::for_original(&original).expect("package");
        let edit = generated_edit(n);
        pkg.write_edit(&edit).expect("write");
        let back = pkg.read_edit().expect("read");
        assert_eq!(back, edit, "edit {n} changed on round trip");
        // Second write of the read-back value is byte-identical.
        let first = fs::read(pkg.edit_path()).expect("read bytes");
        pkg.write_edit(&back).expect("rewrite");
        assert_eq!(fs::read(pkg.edit_path()).expect("read bytes"), first);
    }
}

#[test]
fn aut_03_every_numeric_schema_field_declares_a_unit() {
    fn walk(node: &Value, path: &str, missing: &mut Vec<String>) {
        if let Some(obj) = node.as_object() {
            let is_numeric = matches!(
                obj.get("type").and_then(Value::as_str),
                Some("number") | Some("integer")
            );
            if is_numeric && !obj.contains_key("x-unit") {
                missing.push(path.to_string());
            }
            for (k, v) in obj {
                walk(v, &format!("{path}/{k}"), missing);
            }
        } else if let Some(arr) = node.as_array() {
            for (i, v) in arr.iter().enumerate() {
                walk(v, &format!("{path}/{i}"), missing);
            }
        }
    }
    let mut missing = Vec::new();
    walk(schema(), "", &mut missing);
    assert!(
        missing.is_empty(),
        "numeric fields without x-unit: {missing:?}"
    );
}

#[test]
fn aut_03_schema_rejects_invalid_documents() {
    let cases: Vec<(&str, Value)> = vec![
        (
            "exposure out of range",
            json!({"global": {"tone": {"exposure_ev": 12}}}),
        ),
        ("unknown top-level field", json!({"surprise": 1})),
        ("bad asset id", json!({"asset": {"id": "not-a-uuid"}})),
        ("bad hash", json!({"asset": {"xxhash64": "XYZ"}})),
        ("rating 6", json!({"meta": {"rating": 6}})),
        ("unknown flag", json!({"meta": {"flag": "maybe"}})),
        (
            "source with path",
            json!({"asset": {"source": "../IMG_0001.CR3"}}),
        ),
        (
            "curve x not increasing",
            json!({"global": {"curve": {"luma": [[0,0],[0.5,0.5],[0.4,0.6],[1,1]]}}}),
        ),
        (
            "crop rect inverted",
            json!({"crop": {"rect": [0.9, 0.0, 0.1, 1.0]}}),
        ),
        (
            "mask path escapes package",
            json!({"layers": [{"id": "l1", "type": "adjust", "mask": {"ops": [{"op": "add", "kind": "brush", "strokes": "/etc/passwd"}]}}]}),
        ),
    ];
    for (name, patch) in cases {
        let mut doc = prd_example();
        merge(&mut doc, &patch);
        assert!(
            validate_edit(&doc).is_err(),
            "case '{name}' should be rejected"
        );
    }
}

fn merge(base: &mut Value, patch: &Value) {
    match (base, patch) {
        (Value::Object(b), Value::Object(p)) => {
            for (k, v) in p {
                merge(b.entry(k.clone()).or_insert(Value::Null), v);
            }
        }
        (b, p) => *b = p.clone(),
    }
}

#[test]
fn aut_03_invalid_write_is_refused_and_file_unchanged() {
    let tmp = tempfile::tempdir().expect("tempdir");
    let original = original_in(tmp.path(), "IMG_0001.CR3");
    let pkg = Package::for_original(&original).expect("package");
    let good = generated_edit(1);
    pkg.write_edit(&good).expect("write good");
    let before = fs::read(pkg.edit_path()).expect("bytes");
    let mut bad = good.clone();
    bad.global.tone = Some(Tone {
        exposure_ev: Some(99.0),
        ..Tone::default()
    });
    assert!(matches!(pkg.write_edit(&bad), Err(Error::Schema(_))));
    assert_eq!(fs::read(pkg.edit_path()).expect("bytes"), before);
}

#[test]
fn aut_03_corrupted_files_fail_cleanly() {
    let tmp = tempfile::tempdir().expect("tempdir");
    let original = original_in(tmp.path(), "IMG_0001.CR3");
    let pkg = Package::for_original(&original).expect("package");
    pkg.write_edit(&generated_edit(3)).expect("write");
    let good = fs::read(pkg.edit_path()).expect("bytes");

    let corruptions: Vec<Vec<u8>> = vec![
        Vec::new(),
        good[..good.len() / 2].to_vec(),
        b"{not json".to_vec(),
        vec![0xff, 0xfe, 0x00, 0x7b],
        br#"{"oef_version":"1.0"}"#.to_vec(),
        br#"[1,2,3]"#.to_vec(),
    ];
    for bytes in corruptions {
        fs::write(pkg.edit_path(), &bytes).expect("corrupt");
        assert!(
            pkg.read_edit().is_err(),
            "corrupt input {bytes:?} must not parse"
        );
    }
}

#[test]
fn aut_03_migrate_accepts_current_and_rejects_newer() {
    let mut doc = prd_example();
    assert!(!migrate(&mut doc).expect("1.0 is current"));
    for v in ["1.5", "2.0", "abc", ""] {
        let mut doc = prd_example();
        doc["oef_version"] = json!(v);
        assert!(
            matches!(migrate(&mut doc), Err(Error::UnsupportedVersion(_))),
            "version '{v}' must be rejected"
        );
    }
    let mut missing = prd_example();
    missing
        .as_object_mut()
        .expect("object")
        .remove("oef_version");
    assert!(migrate(&mut missing).is_err());
}

#[test]
fn nfr_r2_failed_write_leaves_previous_file_and_no_temp() {
    let tmp = tempfile::tempdir().expect("tempdir");
    let target = tmp.path().join("edit.json");
    fs::write(&target, b"OLD").expect("seed");
    let err = write_atomic_with(&target, |f| {
        f.write_all(b"NEW PARTIAL")?;
        Err(std::io::Error::other("simulated disk error"))
    });
    assert!(err.is_err());
    assert_eq!(fs::read(&target).expect("read"), b"OLD");
    let leftovers: Vec<_> = fs::read_dir(tmp.path())
        .expect("ls")
        .filter_map(|e| e.ok())
        .filter(|e| e.file_name() != "edit.json")
        .collect();
    assert!(leftovers.is_empty(), "temp files left: {leftovers:?}");
}

#[test]
fn nfr_r2_power_loss_kill_mid_write_keeps_original_sidecar() {
    let tmp = tempfile::tempdir().expect("tempdir");
    let original = original_in(tmp.path(), "IMG_0001.CR3");
    let pkg = Package::for_original(&original).expect("package");
    let edit = generated_edit(7);
    pkg.write_edit(&edit).expect("write");
    let before = fs::read(pkg.edit_path()).expect("bytes");

    let mut child = Command::new(env!("CARGO_BIN_EXE_oef_slow_writer"))
        .arg(pkg.edit_path())
        .stdout(Stdio::piped())
        .spawn()
        .expect("spawn helper");
    let stdout = child.stdout.take().expect("stdout");
    let mut line = String::new();
    let deadline = Instant::now() + Duration::from_secs(20);
    BufReader::new(stdout).read_line(&mut line).expect("read");
    assert_eq!(line.trim(), "HALF_WRITTEN");
    assert!(Instant::now() < deadline);
    child.kill().expect("kill -9 mid-write");
    child.wait().expect("reap");

    assert_eq!(fs::read(pkg.edit_path()).expect("bytes"), before);
    assert_eq!(pkg.read_edit().expect("still valid"), edit);
}

#[test]
fn nfr_r1_originals_are_never_modified() {
    let tmp = tempfile::tempdir().expect("tempdir");
    let original = original_in(tmp.path(), "IMG_0042.NEF");
    let bytes = fs::read(&original).expect("bytes");
    let mtime = fs::metadata(&original)
        .expect("meta")
        .modified()
        .expect("mtime");

    let pkg = Package::for_original(&original).expect("package");
    assert_eq!(pkg.dir(), tmp.path().join("IMG_0042.lumen"));
    for n in 0..5 {
        pkg.write_edit(&generated_edit(n)).expect("write");
        pkg.append_history(&history_entry(n + 1)).expect("history");
    }
    let mut copy = generated_edit(9);
    copy.copy = Some(CopyInfo {
        id: "vc1".into(),
        name: "B/W".into(),
    });
    pkg.write_copy("vc1", &copy).expect("copy");
    rebuild_index_entry(&pkg).expect("index");

    assert_eq!(fs::read(&original).expect("bytes"), bytes);
    assert_eq!(
        fs::metadata(&original)
            .expect("meta")
            .modified()
            .expect("mtime"),
        mtime
    );
}

#[test]
fn nfr_r1_package_refuses_to_replace_a_file() {
    let tmp = tempfile::tempdir().expect("tempdir");
    let original = original_in(tmp.path(), "IMG_0001.CR3");
    // Something that is a file, not a package folder, already uses the name.
    fs::write(tmp.path().join("IMG_0001.lumen"), b"user file").expect("seed");
    assert!(matches!(
        Package::for_original(&original),
        Err(Error::WouldTouchOriginal(_))
    ));
    assert_eq!(
        fs::read(tmp.path().join("IMG_0001.lumen")).expect("bytes"),
        b"user file"
    );
}

fn history_entry(seq: u64) -> HistoryEntry {
    HistoryEntry {
        seq,
        time: format!("2026-11-05T21:{:02}:00Z", seq % 60),
        op: "set".into(),
        path: "/global/tone/exposure_ev".into(),
        value: Some(json!(0.1 * seq as f64)),
        prev: Some(json!(0.0)),
        label: Some("Exposure".into()),
        ai: if seq.is_multiple_of(2) {
            Some(false)
        } else {
            None
        },
    }
}

#[test]
fn lib_04_history_appends_in_order() {
    let tmp = tempfile::tempdir().expect("tempdir");
    let original = original_in(tmp.path(), "IMG_0001.CR3");
    let pkg = Package::for_original(&original).expect("package");
    assert!(pkg.read_history().expect("empty").is_empty());
    let entries: Vec<_> = (1..=20).map(history_entry).collect();
    for e in &entries {
        pkg.append_history(e).expect("append");
    }
    assert_eq!(pkg.read_history().expect("read"), entries);
}

#[test]
fn lib_04_history_drops_truncated_last_line_only() {
    let tmp = tempfile::tempdir().expect("tempdir");
    let original = original_in(tmp.path(), "IMG_0001.CR3");
    let pkg = Package::for_original(&original).expect("package");
    for seq in 1..=3 {
        pkg.append_history(&history_entry(seq)).expect("append");
    }
    // Power loss mid-append: half a line, no newline.
    let mut f = fs::OpenOptions::new()
        .append(true)
        .open(pkg.history_path())
        .expect("open");
    f.write_all(br#"{"seq":4,"time":"2026"#).expect("partial");
    drop(f);
    assert_eq!(pkg.read_history().expect("recovers").len(), 3);

    // Corruption in the middle is an error, not silently skipped.
    let text = fs::read_to_string(pkg.history_path()).expect("read");
    let mut lines: Vec<&str> = text.lines().collect();
    lines[1] = "garbage";
    fs::write(pkg.history_path(), lines.join("\n") + "\n").expect("write");
    assert!(matches!(
        pkg.read_history(),
        Err(Error::CorruptHistory { line: 2, .. })
    ));
}

#[test]
fn lib_04_history_rejects_invalid_entry() {
    let tmp = tempfile::tempdir().expect("tempdir");
    let original = original_in(tmp.path(), "IMG_0001.CR3");
    let pkg = Package::for_original(&original).expect("package");
    let mut bad = history_entry(1);
    bad.op = "teleport".into();
    assert!(matches!(pkg.append_history(&bad), Err(Error::Schema(_))));
    bad = history_entry(0);
    assert!(pkg.append_history(&bad).is_err(), "seq must start at 1");
    assert!(pkg.read_history().expect("read").is_empty());
}

#[test]
fn nfr_r3_rebuild_index_entry_from_package_and_copies() {
    let tmp = tempfile::tempdir().expect("tempdir");
    let original = original_in(tmp.path(), "IMG_0001.CR3");
    let pkg = Package::for_original(&original).expect("package");
    let master = generated_edit(4);
    pkg.write_edit(&master).expect("write");
    for (id, n) in [("bw", 10u64), ("crop-sq", 11)] {
        let mut e = generated_edit(n);
        e.asset = master.asset.clone();
        e.copy = Some(CopyInfo {
            id: id.into(),
            name: id.into(),
        });
        pkg.write_copy(id, &e).expect("copy");
    }
    // Reopen from disk only, as a rebuild would.
    let reopened = Package::open(pkg.dir()).expect("open");
    let rows = rebuild_index_entry(&reopened).expect("rows");
    assert_eq!(rows.len(), 3);
    assert_eq!(rows[0].virtual_copy_id, None);
    assert_eq!(rows[0].asset_id, master.asset.id);
    assert_eq!(
        rows[0].stars,
        master.meta.as_ref().and_then(|m| m.rating).unwrap_or(0)
    );
    assert_eq!(rows[0].settings_hash, settings_hash(&master));
    assert_eq!(rows[1].virtual_copy_id.as_deref(), Some("bw"));
    assert_eq!(rows[2].virtual_copy_id.as_deref(), Some("crop-sq"));
}

#[test]
fn lib_03_virtual_copy_id_must_match_and_be_safe() {
    let tmp = tempfile::tempdir().expect("tempdir");
    let original = original_in(tmp.path(), "IMG_0001.CR3");
    let pkg = Package::for_original(&original).expect("package");
    let mut e = generated_edit(1);
    e.copy = Some(CopyInfo {
        id: "a".into(),
        name: "A".into(),
    });
    assert!(pkg.write_copy("b", &e).is_err());
    e.copy = Some(CopyInfo {
        id: "../x".into(),
        name: "X".into(),
    });
    assert!(pkg.write_copy("../x", &e).is_err());
}

#[test]
fn settings_hash_ignores_metadata_but_tracks_settings() {
    let a = generated_edit(2);
    let mut b = a.clone();
    b.meta = None;
    assert_eq!(settings_hash(&a), settings_hash(&b));
    let mut c = a.clone();
    c.global.tone = Some(Tone {
        exposure_ev: Some(1.0),
        ..Tone::default()
    });
    assert_ne!(settings_hash(&a), settings_hash(&c));
}

#[test]
fn package_dir_naming() {
    assert_eq!(
        package_dir_for(Path::new("/cards/IMG_0001.CR3")).expect("ok"),
        PathBuf::from("/cards/IMG_0001.lumen")
    );
    assert_eq!(
        package_dir_for(Path::new("DSC_1.NEF")).expect("ok"),
        PathBuf::from("DSC_1.lumen")
    );
}

#[test]
fn xxhash64_hex_known_value() {
    // XXH64("", seed 0) = ef46db3751d8e999 (xxHash reference value).
    assert_eq!(xxhash64_hex(b""), "ef46db3751d8e999");
}

#[test]
fn lib_04_history_rejects_bad_timestamp() {
    let tmp = tempfile::tempdir().expect("tempdir");
    let original = original_in(tmp.path(), "IMG_0001.CR3");
    let pkg = Package::for_original(&original).expect("package");
    let mut bad = history_entry(1);
    bad.time = "yesterday".into();
    assert!(matches!(pkg.append_history(&bad), Err(Error::Schema(_))));
}

#[test]
fn aut_03_golden_settings_files_are_valid_oef() {
    let dir = Path::new(env!("CARGO_MANIFEST_DIR")).join("../../tests/golden/settings");
    let mut checked = 0;
    for entry in fs::read_dir(&dir).expect("tests/golden/settings exists") {
        let path = entry.expect("entry").path();
        if path.extension().and_then(|e| e.to_str()) != Some("json") {
            continue;
        }
        let value: Value =
            serde_json::from_str(&fs::read_to_string(&path).expect("read")).expect("valid JSON");
        validate_edit(&value).unwrap_or_else(|e| panic!("{}: {e}", path.display()));
        checked += 1;
    }
    assert!(checked >= 1, "no settings files found in {}", dir.display());
}
