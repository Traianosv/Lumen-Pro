//! NFR-P5 host benchmark (`make perf`): verified copy of a 512 MiB file to a
//! primary and a backup destination, best of 3, in a release build.
//!
//! Prints the lumen_perf JSON shape on stdout,
//! `{"machine": "...", "results": {"ingest_copy_512mb_x2": <ms>}}`, so
//! scripts/perf_compare.py gates it against tests/perf/baselines.json
//! (> 10% slower fails). Exits 1 if throughput is under 200 MB/s (NFR-P5).
//! Host numbers include the page cache; the device number needs a UHS-II
//! reader on an iPad, where the card is the limit.

use std::fs;
use std::path::PathBuf;
use std::time::Instant;

const LEN: usize = 512 * 1024 * 1024;
const MIN_MB_PER_S: f64 = 200.0;

fn main() {
    let machine = std::env::args().nth(1).unwrap_or_else(|| "unknown".into());
    let dir = std::env::temp_dir().join(format!("lumen-ingest-bench-{}", std::process::id()));
    let src = dir.join("card/BENCH.CR3");
    if let Err(e) = fs::create_dir_all(dir.join("card")).and_then(|()| fs::write(&src, pattern())) {
        eprintln!("setup: {e}");
        std::process::exit(1);
    }
    let mut best = f64::MAX;
    for run in 0..3 {
        let dests = [
            dir.join(format!("p{run}/BENCH.CR3")),
            dir.join(format!("b{run}/BENCH.CR3")),
        ];
        let start = Instant::now();
        let report = ingest::copy_verified(&src, &dests, &ingest::CopyOptions::default());
        let ms = start.elapsed().as_secs_f64() * 1000.0;
        match report {
            Ok(r) if r.all_verified() => best = best.min(ms),
            Ok(r) => fail(&dir, &format!("not verified: {r:?}")),
            Err(e) => fail(&dir, &e.to_string()),
        }
        for d in &dests {
            let _ = fs::remove_dir_all(d.parent().unwrap_or(&PathBuf::from("/nonexistent")));
        }
    }
    let _ = fs::remove_dir_all(&dir);
    let mb_per_s = LEN as f64 / 1e6 / (best / 1000.0);
    eprintln!("NFR-P5: {mb_per_s:.0} MB/s (512 MiB to primary + backup, verified, best of 3)");
    println!(
        "{{\"machine\": \"{machine}\", \"results\": {{\"ingest_copy_512mb_x2\": {best:.3}}}}}"
    );
    if mb_per_s < MIN_MB_PER_S {
        eprintln!("NFR-P5 FAIL: under {MIN_MB_PER_S} MB/s");
        std::process::exit(1);
    }
}

fn pattern() -> Vec<u8> {
    let mut x: u64 = 0x9E37_79B9_7F4A_7C15;
    (0..LEN)
        .map(|_| {
            x ^= x << 13;
            x ^= x >> 7;
            x ^= x << 17;
            (x >> 24) as u8
        })
        .collect()
}

fn fail(dir: &std::path::Path, message: &str) -> ! {
    let _ = fs::remove_dir_all(dir);
    eprintln!("NFR-P5 bench failed: {message}");
    std::process::exit(1);
}
