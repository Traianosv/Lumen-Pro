//! Verified copy to primary + backup (playbook 3.3a): ING-04, ING-05, NFR-R1.

mod common;

use std::fs;
use std::os::unix::fs::PermissionsExt;
use std::path::Path;

use ingest::{copy_verified, CopyOptions, DestOutcome, Error};

use common::{card_file, leftovers};

#[test]
fn ing_05_primary_and_backup_both_verified() {
    let tmp = tempfile::tempdir().expect("tempdir");
    let src = card_file(tmp.path(), "DSC_0001.NEF", 3 * 1024 * 1024 + 17, 1);
    let primary = tmp.path().join("internal/Job/DSC_0001.NEF");
    let backup = tmp.path().join("ssd/Job/DSC_0001.NEF");

    let report = copy_verified(
        &src,
        &[primary.clone(), backup.clone()],
        &CopyOptions::default(),
    )
    .expect("copy");

    assert!(report.all_verified(), "{report:?}");
    assert_eq!(report.bytes, 3 * 1024 * 1024 + 17);
    assert_eq!(
        report.xxhash64,
        oef::xxhash64_hex(&fs::read(&src).expect("src"))
    );
    for dest in [&primary, &backup] {
        assert_eq!(fs::read(dest).expect("dest"), fs::read(&src).expect("src"));
        assert!(leftovers(dest.parent().expect("dir"), "DSC_0001.NEF").is_empty());
    }
}

#[test]
fn ing_05_backup_failure_keeps_primary_and_reports() {
    let tmp = tempfile::tempdir().expect("tempdir");
    let src = card_file(tmp.path(), "IMG_0002.CR3", 200_000, 2);
    let primary = tmp.path().join("internal/IMG_0002.CR3");
    let locked = tmp.path().join("ssd");
    fs::create_dir(&locked).expect("mkdir");
    fs::set_permissions(&locked, fs::Permissions::from_mode(0o555)).expect("lock");
    let backup = locked.join("IMG_0002.CR3");

    let report = copy_verified(
        &src,
        &[primary.clone(), backup.clone()],
        &CopyOptions::default(),
    )
    .expect("copy");
    fs::set_permissions(&locked, fs::Permissions::from_mode(0o755)).expect("unlock");

    assert!(matches!(
        report.destinations[0],
        DestOutcome::Verified { .. }
    ));
    assert!(
        matches!(report.destinations[1], DestOutcome::Failed { .. }),
        "{report:?}"
    );
    assert!(!report.all_verified());
    assert!(report.any_verified());
    assert_eq!(
        fs::read(&primary).expect("primary"),
        fs::read(&src).expect("src")
    );
    assert!(!backup.exists());
}

#[test]
fn ing_04_checksum_mismatch_is_detected() {
    let tmp = tempfile::tempdir().expect("tempdir");
    let src = card_file(tmp.path(), "A7_0003.ARW", 1_000_000, 3);
    let primary = tmp.path().join("internal/A7_0003.ARW");
    let backup = tmp.path().join("ssd/A7_0003.ARW");

    // Flip one byte of the backup after it is written and before it is verified,
    // as a failing drive or cable would.
    let corrupt = |written: &Path| {
        if written.starts_with(tmp.path().join("ssd")) {
            let mut data = fs::read(written).expect("read temp");
            data[500_000] ^= 0xFF;
            fs::write(written, data).expect("corrupt temp");
        }
    };
    let options = CopyOptions {
        before_verify: Some(&corrupt),
        ..CopyOptions::default()
    };
    let report = copy_verified(&src, &[primary.clone(), backup.clone()], &options).expect("copy");

    assert!(matches!(
        report.destinations[0],
        DestOutcome::Verified { .. }
    ));
    match &report.destinations[1] {
        DestOutcome::ChecksumMismatch {
            expected, actual, ..
        } => {
            assert_eq!(expected, &report.xxhash64);
            assert_ne!(expected, actual);
        }
        other => panic!("expected a checksum mismatch, got {other:?}"),
    }
    // A copy that failed verification never appears under its final name.
    assert!(!backup.exists());
    assert!(leftovers(&tmp.path().join("ssd"), "").is_empty());
}

#[test]
fn ing_04_identical_file_already_at_destination_counts_as_verified() {
    let tmp = tempfile::tempdir().expect("tempdir");
    let src = card_file(tmp.path(), "IMG_0007.CR3", 50_000, 7);
    let same = tmp.path().join("a/IMG_0007.CR3");
    let different = tmp.path().join("b/IMG_0007.CR3");
    fs::create_dir_all(same.parent().expect("dir")).expect("mkdir");
    fs::create_dir_all(different.parent().expect("dir")).expect("mkdir");
    fs::copy(&src, &same).expect("seed same");
    fs::write(&different, b"someone else's file").expect("seed different");

    let report = copy_verified(
        &src,
        &[same.clone(), different.clone()],
        &CopyOptions::default(),
    )
    .expect("copy");

    assert!(matches!(
        report.destinations[0],
        DestOutcome::AlreadyPresent { .. }
    ));
    assert!(matches!(report.destinations[1], DestOutcome::Exists { .. }));
    // Never overwrite a file that is not ours.
    assert_eq!(fs::read(&different).expect("read"), b"someone else's file");
}

#[test]
fn nfr_r1_ingest_never_opens_source_for_write() {
    let tmp = tempfile::tempdir().expect("tempdir");
    let src = card_file(tmp.path(), "IMG_0008.CR3", 300_000, 8);
    fs::set_permissions(&src, fs::Permissions::from_mode(0o444)).expect("read-only");
    let before = fs::read(&src).expect("bytes");
    let mtime = fs::metadata(&src).expect("meta").modified().expect("mtime");

    let report = copy_verified(
        &src,
        &[tmp.path().join("out/IMG_0008.CR3")],
        &CopyOptions::default(),
    )
    .expect("copy works from a read-only (locked) card");

    assert!(report.all_verified());
    assert_eq!(fs::read(&src).expect("bytes"), before);
    assert_eq!(
        fs::metadata(&src).expect("meta").modified().expect("mtime"),
        mtime
    );
    assert_eq!(
        fs::metadata(&src).expect("meta").permissions().mode() & 0o777,
        0o444
    );
}

#[test]
fn ing_04_no_destinations_is_an_error() {
    let tmp = tempfile::tempdir().expect("tempdir");
    let src = card_file(tmp.path(), "x.CR3", 10, 9);
    let err = copy_verified(&src, &[], &CopyOptions::default()).expect_err("no destinations");
    assert!(matches!(err, Error::NoDestinations));
}
