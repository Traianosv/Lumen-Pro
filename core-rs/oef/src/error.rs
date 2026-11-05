use std::fmt;
use std::io;
use std::path::PathBuf;

/// Errors returned by the OEF library.
#[derive(Debug)]
pub enum Error {
    Io {
        path: PathBuf,
        source: io::Error,
    },
    Json {
        path: PathBuf,
        source: serde_json::Error,
    },
    /// The document does not match `spec/oef/schema.json`; one message per violation.
    Schema(Vec<String>),
    /// `oef_version` is newer than this library or otherwise unsupported.
    UnsupportedVersion(String),
    /// A history line other than the last one is not valid JSON.
    CorruptHistory {
        line: usize,
        message: String,
    },
    /// The operation would modify or replace an original file (NFR-R1).
    WouldTouchOriginal(PathBuf),
    InvalidPath(PathBuf),
}

pub type Result<T> = std::result::Result<T, Error>;

impl fmt::Display for Error {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Error::Io { path, source } => write!(f, "{}: {source}", path.display()),
            Error::Json { path, source } => write!(f, "{}: invalid JSON: {source}", path.display()),
            Error::Schema(errors) => write!(f, "schema violation: {}", errors.join("; ")),
            Error::UnsupportedVersion(v) => write!(f, "unsupported oef_version {v}"),
            Error::CorruptHistory { line, message } => {
                write!(f, "history.jsonl line {line} is corrupt: {message}")
            }
            Error::WouldTouchOriginal(p) => {
                write!(f, "refusing to write over original file {}", p.display())
            }
            Error::InvalidPath(p) => write!(f, "invalid path {}", p.display()),
        }
    }
}

impl std::error::Error for Error {}

pub(crate) fn io_err(path: impl Into<PathBuf>) -> impl FnOnce(io::Error) -> Error {
    let path = path.into();
    move |source| Error::Io { path, source }
}
