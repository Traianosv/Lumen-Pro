//! Interrupted imports (playbook 3.3a): ING-04 resume, PRD 7.7 card removed mid-copy.

mod common;

use std::fs;
use std::io::{self, BufRead, BufReader, Read, Write};
use std::process::{Command, Stdio};
use std::time::{Duration, Instant};

use ingest::{
    copy_verified, copy_verified_from, CopyOptions, EntryState, Error, Journal, JournalEntry,
    SourceStamp,
};

use common::{card_file, leftovers};

/// Reads `limit` bytes, then fails like a card pulled out of the reader.
struct UnpluggedCard<R> {
    inner: R,
    left: usize,
}

impl<R: Read> Read for UnpluggedCard<R> {
    fn read(&mut self, buf: &mut [u8]) -> io::Result<usize> {
        if self.left == 0 {
            return Err(io::Error::new(
                io::ErrorKind::NotConnected,
                "device not configured",
            ));
        }
        let n = buf.len().min(self.left);
        let got = self.inner.read(&mut buf[..n])?;
        self.left -= got;
        Ok(got)
    }
}

#[test]
fn ing_04_card_removed_mid_copy_leaves_no_partial_files() {
    let tmp = tempfile::tempdir().expect("tempdir");
    let src = card_file(tmp.path(), "DSCF0004.RAF", 9 * 1024 * 1024, 4);
    let primary = tmp.path().join("internal/DSCF0004.RAF");
    let backup = tmp.path().join("ssd/DSCF0004.RAF");
    let card = UnpluggedCard {
        inner: fs::File::open(&src).expect("open"),
        left: 5 * 1024 * 1024,
    };

    let err = copy_verified_from(
        card,
        &[primary.clone(), backup.clone()],
        &CopyOptions::default(),
    )
    .expect_err("source lost");

    assert!(matches!(err, Error::SourceLost { .. }), "{err}");
    for dest in [&primary, &backup] {
        assert!(!dest.exists());
        assert!(leftovers(dest.parent().expect("dir"), "").is_empty());
    }
}

#[test]
fn ing_04_resume_after_simulated_unplug() {
    let tmp = tempfile::tempdir().expect("tempdir");
    let card = tmp.path().join("card");
    let dest = tmp.path().join("internal");
    fs::create_dir_all(&card).expect("card");
    let done = card_file(&card, "IMG_0001.CR3", 400_000, 10);
    let pulled = card_file(&card, "IMG_0002.CR3", 2 * 1024 * 1024, 11);
    let journal_path = dest.join(".lumen-ingest/session-1.jsonl");

    // First file finishes and is journalled.
    let mut journal = Journal::open(&journal_path).expect("journal");
    let report = copy_verified(&done, &[dest.join("IMG_0001.CR3")], &CopyOptions::default())
        .expect("copy 1");
    journal
        .record(&JournalEntry::verified(
            "IMG_0001.CR3",
            SourceStamp::of(&done).expect("stamp"),
            &report,
        ))
        .expect("record");

    // Second file: the process is killed half-way, like an app killed or a
    // card pulled while the iPad sleeps.
    let mut child = Command::new(env!("CARGO_BIN_EXE_ingest_slow_copier"))
        .arg(&pulled)
        .arg(dest.join("IMG_0002.CR3"))
        .stdout(Stdio::piped())
        .spawn()
        .expect("spawn helper");
    let mut line = String::new();
    let deadline = Instant::now() + Duration::from_secs(20);
    BufReader::new(child.stdout.take().expect("stdout"))
        .read_line(&mut line)
        .expect("read");
    assert_eq!(line.trim(), "HALF_COPIED");
    assert!(Instant::now() < deadline);
    child.kill().expect("kill -9 mid-copy");
    child.wait().expect("reap");
    assert!(
        !dest.join("IMG_0002.CR3").exists(),
        "partial file under final name"
    );

    // Resume: reopen the journal; only the unverified file is copied again,
    // and the stale temp file from the killed run is cleaned up.
    let journal = Journal::open(&journal_path).expect("reopen");
    let mut copied = Vec::new();
    for (name, path) in [("IMG_0001.CR3", &done), ("IMG_0002.CR3", &pulled)] {
        let stamp = SourceStamp::of(path).expect("stamp");
        if journal.verified(name, &stamp).is_some() {
            continue;
        }
        let report =
            copy_verified(path, &[dest.join(name)], &CopyOptions::default()).expect("resume");
        assert!(report.all_verified());
        copied.push(name);
    }
    assert_eq!(copied, ["IMG_0002.CR3"]);
    assert_eq!(
        fs::read(dest.join("IMG_0002.CR3")).expect("dest"),
        fs::read(&pulled).expect("src")
    );
    let mut left = leftovers(&dest, "");
    left.sort();
    assert_eq!(left, [".lumen-ingest", "IMG_0001.CR3", "IMG_0002.CR3"]);
}

#[test]
fn ing_04_journal_ignores_changed_source_and_torn_last_line() {
    let tmp = tempfile::tempdir().expect("tempdir");
    let src = card_file(tmp.path(), "IMG_0005.CR3", 10_000, 5);
    let dest = tmp.path().join("out/IMG_0005.CR3");
    let journal_path = tmp.path().join("out/.lumen-ingest/s.jsonl");
    let report =
        copy_verified(&src, std::slice::from_ref(&dest), &CopyOptions::default()).expect("copy");
    let stamp = SourceStamp::of(&src).expect("stamp");
    Journal::open(&journal_path)
        .expect("journal")
        .record(&JournalEntry::verified("IMG_0005.CR3", stamp, &report))
        .expect("record");
    // Power loss while appending the next line.
    fs::OpenOptions::new()
        .append(true)
        .open(&journal_path)
        .expect("open")
        .write_all(br#"{"source":"IMG_0006.CR3","si"#)
        .expect("torn");

    let journal = Journal::open(&journal_path).expect("torn last line is tolerated");
    let entry = journal.verified("IMG_0005.CR3", &stamp).expect("verified");
    assert_eq!(entry.state, EntryState::Verified);
    assert_eq!(entry.xxhash64, report.xxhash64);
    // A different file with the same name (card reformatted) is not "done".
    let other = SourceStamp {
        size: stamp.size + 1,
        ..stamp
    };
    assert!(journal.verified("IMG_0005.CR3", &other).is_none());
    assert!(journal.verified("IMG_0006.CR3", &stamp).is_none());
}
