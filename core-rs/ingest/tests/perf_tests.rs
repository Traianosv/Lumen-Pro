//! Ingest throughput on the host (playbook 3.3a): NFR-P5.

mod common;

use std::time::Instant;

use ingest::{copy_verified, CopyOptions};

use common::card_file;

/// NFR-P5 on the host: reports MB/s for primary + backup with verification.
/// The 200 MB/s gate runs in release (`make perf`, ingest_bench); debug
/// builds only report. On device the card reader is the limit.
#[test]
fn nfr_p5_throughput_reported() {
    let tmp = tempfile::tempdir().expect("tempdir");
    let len = 64 * 1024 * 1024;
    let src = card_file(tmp.path(), "big.CR3", len, 12);
    let start = Instant::now();
    let report = copy_verified(
        &src,
        &[tmp.path().join("p/big.CR3"), tmp.path().join("b/big.CR3")],
        &CopyOptions::default(),
    )
    .expect("copy");
    let secs = start.elapsed().as_secs_f64();
    assert!(report.all_verified());
    println!(
        "NFR-P5: {:.0} MB/s (64 MB, primary + backup, verified)",
        len as f64 / 1e6 / secs
    );
}
