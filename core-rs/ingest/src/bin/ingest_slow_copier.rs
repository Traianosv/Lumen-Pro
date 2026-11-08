//! Test helper for the resume test (ING-04, PRD 7.7): copies a file but
//! stalls after half of it, so the test can kill the process mid-copy.
//! Not shipped in the app.

use std::fs::File;
use std::io::{self, Read, Write};
use std::path::PathBuf;
use std::thread::sleep;
use std::time::Duration;

struct Stalling {
    inner: File,
    half: u64,
    done: u64,
    announced: bool,
}

impl Read for Stalling {
    fn read(&mut self, buf: &mut [u8]) -> io::Result<usize> {
        if self.done >= self.half && !self.announced {
            self.announced = true;
            println!("HALF_COPIED");
            io::stdout().flush()?;
            sleep(Duration::from_secs(30));
        }
        let cap = if self.done < self.half {
            buf.len()
                .min(usize::try_from(self.half - self.done).unwrap_or(usize::MAX))
        } else {
            buf.len()
        };
        let n = self.inner.read(&mut buf[..cap])?;
        self.done += n as u64;
        Ok(n)
    }
}

fn main() {
    let mut args = std::env::args().skip(1);
    let (Some(src), Some(dest)) = (args.next(), args.next()) else {
        eprintln!("usage: ingest_slow_copier <source> <destination>");
        std::process::exit(2);
    };
    let file = File::open(&src).unwrap_or_else(|e| {
        eprintln!("{src}: {e}");
        std::process::exit(1)
    });
    let half = file.metadata().map(|m| m.len() / 2).unwrap_or(0);
    let reader = Stalling {
        inner: file,
        half,
        done: 0,
        announced: false,
    };
    let options = ingest::CopyOptions {
        chunk_size: 64 * 1024,
        ..ingest::CopyOptions::default()
    };
    if let Err(e) = ingest::copy_verified_from(reader, &[PathBuf::from(dest)], &options) {
        eprintln!("{e}");
        std::process::exit(1);
    }
}
