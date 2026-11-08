// Swift access to the ingest copy engine in Rust (core-rs/ingest through
// core-rs/ffi/include/lumen_rs.h; PRD 4.1 ING-04, ING-05, NFR-R1, PRD 7.7).
// Copying, hashing, verification and the resume journal live in Rust; Swift
// only moves JSON across.
import Foundation
import LumenRS

/// Errors from the ingest calls.
public enum IngestCopyError: Error, Equatable, Sendable {
    /// The source could not be read to the end, e.g. the card was removed.
    case sourceLost(String)
    case other(OEFError)

    static func check(_ status: lumen_rs_status) throws {
        if status == LUMEN_RS_E_SOURCE_LOST {
            throw IngestCopyError.sourceLost(String(cString: lumen_rs_last_error()))
        }
        do {
            try OEFError.check(status)
        } catch let error as OEFError {
            throw IngestCopyError.other(error)
        }
    }
}

/// What happened at one destination (`lumen_rs_ingest_copy` report).
public struct IngestDestinationResult: Codable, Equatable, Sendable {
    public enum Status: String, Codable, Sendable {
        case verified
        case alreadyPresent = "already_present"
        case checksumMismatch = "checksum_mismatch"
        case exists
        case failed
    }
    public let status: Status
    public let path: String
    public let expected: String?
    public let actual: String?
    public let message: String?

    /// Verified now, or an identical file was already there.
    public var isVerified: Bool { status == .verified || status == .alreadyPresent }
}

public struct IngestCopyReport: Codable, Equatable, Sendable {
    public let bytes: UInt64
    public let xxhash64: String
    public let destinations: [IngestDestinationResult]
    public var allVerified: Bool { destinations.allSatisfy(\.isVerified) }
}

public struct IngestJournalEntry: Codable, Equatable, Sendable {
    public let source: String
    public let size: UInt64
    public let mtimeMs: Int64
    public let xxhash64: String
    public let destinations: [String]
    public let state: String

    enum CodingKeys: String, CodingKey {
        case source, size, xxhash64, destinations, state
        case mtimeMs = "mtime_ms"
    }
}

/// Size and modification time; a journal entry only counts while they match.
public struct IngestSourceStamp: Codable, Equatable, Hashable, Sendable {
    public let size: UInt64
    public let mtimeMs: Int64

    enum CodingKeys: String, CodingKey {
        case size
        case mtimeMs = "mtime_ms"
    }
}

/// Stateless ingest operations. Thread-safe (lumen_rs.h).
public enum IngestCopy {
    /// Copies `source` to every destination at once and verifies each copy.
    public static func copy(source: URL, to destinations: [URL]) throws -> IngestCopyReport {
        let dests = try String(
            decoding: JSONEncoder().encode(destinations.map(\.path)), as: UTF8.self)
        let json = try takeString { lumen_rs_ingest_copy(source.path, dests, $0) }
        return try JSONDecoder().decode(IngestCopyReport.self, from: Data(json.utf8))
    }

    public static func stamp(of source: URL) throws -> IngestSourceStamp {
        let json = try takeString { lumen_rs_ingest_source_stamp(source.path, $0) }
        return try JSONDecoder().decode(IngestSourceStamp.self, from: Data(json.utf8))
    }

    /// All entries of the resume journal (created empty if missing).
    public static func journalEntries(at journal: URL) throws -> [IngestJournalEntry] {
        let json = try takeString { lumen_rs_ingest_journal_load(journal.path, $0) }
        return try JSONDecoder().decode([IngestJournalEntry].self, from: Data(json.utf8))
    }

    /// Appends (fsynced) the outcome of copying `source`, keyed by `key`.
    public static func record(
        journal: URL, key: String, source: URL, report: IngestCopyReport
    ) throws {
        let json = try String(decoding: JSONEncoder().encode(report), as: UTF8.self)
        try IngestCopyError.check(
            lumen_rs_ingest_journal_record(journal.path, key, source.path, json))
    }

    private static func takeString(
        _ call: (UnsafeMutablePointer<UnsafeMutablePointer<CChar>?>) -> lumen_rs_status
    ) throws -> String {
        var out: UnsafeMutablePointer<CChar>?
        try IngestCopyError.check(call(&out))
        guard let out else { throw IngestCopyError.other(.internalError("NULL result")) }
        defer { lumen_rs_string_free(out) }
        return String(cString: out)
    }
}
