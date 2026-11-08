//! Ingest copy engine — PRD 4.1 (ING-04, ING-05), NFR-R1, NFR-P5, and the
//! PRD 7.7 edge state "card removed mid-copy".
//!
//! [`copy_verified`] reads a card file once and writes it to the primary and
//! backup destinations at the same time, hashing with XXH64 as it reads.
//! Each copy is fsynced, read back and compared with the source hash before
//! it is renamed to its final name, so a file under its final name is always
//! complete and verified. [`Journal`] records verified files so an
//! interrupted import resumes where it stopped.
//!
//! The source is only ever opened read-only (NFR-R1).

mod copy;
mod error;
mod journal;

pub use copy::{copy_verified, copy_verified_from, CopyOptions, CopyReport, DestOutcome};
pub use error::{Error, Result};
pub use journal::{EntryState, Journal, JournalEntry, SourceStamp};
