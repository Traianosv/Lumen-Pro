# Third-party licences

Every dependency, pinned version, licence and URL. No GPL. No LGPL linked statically into the iOS app.

| Dependency | Version | Licence | Used in | URL |
| --- | --- | --- | --- | --- |
| serde | 1.0.229 | MIT OR Apache-2.0 | core-rs/oef, core-rs/ingest | https://crates.io/crates/serde |
| serde_json | 1.0.154 | MIT OR Apache-2.0 | core-rs/oef, core-rs/ingest, core-rs/ffi | https://crates.io/crates/serde_json |
| jsonschema (default features off: no HTTP/file resolving) | 0.60.2 | MIT | core-rs/oef (validates every write) | https://crates.io/crates/jsonschema |
| xxhash-rust (xxh64 only) | 0.8.19 | BSL-1.0 | core-rs/oef, core-rs/ingest (ING-04) | https://crates.io/crates/xxhash-rust |
| GRDB.swift | 7.12.0 | MIT | apps/ios/LumenCore (LumenLibrary): SQLite access, migrations | https://github.com/groue/GRDB.swift |
| tempfile (dev only) | 3.27.0 | MIT OR Apache-2.0 | core-rs/oef, core-rs/ingest, core-rs/ffi tests | https://crates.io/crates/tempfile |

Transitive crates are pinned in core-rs/Cargo.lock. Before App Store submission, generate a full transitive licence report (e.g. cargo-about) and check jsonschema's dependency tree for anything that is not MIT/Apache/BSD/BSL.

Planned (not yet added; each needs approval per CLAUDE.md): LibRaw (CDDL-1.0 option), LittleCMS 2 (MIT), Lensfun data (CC BY-SA 3.0, data only), c2pa-rs (MIT/Apache-2.0), libssh2 (BSD-3-Clause) GoogleTest (BSD-3-Clause).
