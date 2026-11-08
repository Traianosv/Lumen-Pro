use std::fmt;
use std::io;
use std::path::PathBuf;

/// Errors that stop a whole copy or journal operation. Problems with a single
/// destination are reported per destination in [`crate::DestOutcome`].
#[derive(Debug)]
pub enum Error {
    /// The source could not be opened or read to the end, e.g. the card was
    /// removed (PRD 7.7). No partial file is left at any destination.
    SourceLost { path: PathBuf, source: io::Error },
    /// `copy_verified` was called with no destination.
    NoDestinations,
    /// The journal could not be read or written.
    Journal { path: PathBuf, source: io::Error },
    /// A journal line other than the last one is not valid JSON.
    CorruptJournal {
        path: PathBuf,
        line: usize,
        message: String,
    },
}

pub type Result<T> = std::result::Result<T, Error>;

impl fmt::Display for Error {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Error::SourceLost { path, source } => {
                write!(f, "source lost: {}: {source}", path.display())
            }
            Error::NoDestinations => write!(f, "no destination given"),
            Error::Journal { path, source } => write!(f, "journal {}: {source}", path.display()),
            Error::CorruptJournal {
                path,
                line,
                message,
            } => write!(
                f,
                "journal {} line {line} is corrupt: {message}",
                path.display()
            ),
        }
    }
}

impl std::error::Error for Error {
    fn source(&self) -> Option<&(dyn std::error::Error + 'static)> {
        match self {
            Error::SourceLost { source, .. } | Error::Journal { source, .. } => Some(source),
            _ => None,
        }
    }
}
