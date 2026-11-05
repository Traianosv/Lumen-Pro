//! Test helper for the power-loss simulation (NFR-R2): replaces the given
//! file atomically but stalls after writing half the bytes, so the test can
//! kill the process mid-write. Not shipped in the app.

use std::io::Write;
use std::path::PathBuf;
use std::thread::sleep;
use std::time::Duration;

fn main() {
    let target = PathBuf::from(
        std::env::args()
            .nth(1)
            .expect("usage: oef_slow_writer <file>"),
    );
    let payload = vec![b'x'; 64 * 1024];
    let result = oef::write_atomic_with(&target, |file| {
        file.write_all(&payload[..payload.len() / 2])?;
        file.flush()?;
        println!("HALF_WRITTEN");
        std::io::stdout().flush()?;
        sleep(Duration::from_secs(30));
        file.write_all(&payload[payload.len() / 2..])
    });
    if let Err(e) = result {
        eprintln!("{e}");
        std::process::exit(1);
    }
}
