// Swift access to Open Edit Format sidecars through the Rust core
// (core-rs/ffi/include/lumen_rs.h, PRD 6.4, AUT-03). Validation, atomic
// writes and history live in Rust; Swift only moves JSON across.
import Foundation
import LumenRS

/// Errors mapped from `lumen_rs_status`, carrying `lumen_rs_last_error()`.
public enum OEFError: Error, Equatable, Sendable {
    case invalidArgument(String)
    case io(String)
    case invalidJSON(String)
    case schema(String)
    case unsupportedVersion(String)
    case corrupt(String)
    case wouldTouchOriginal(String)
    case internalError(String)

    static func check(_ status: lumen_rs_status) throws {
        guard status != LUMEN_RS_OK else { return }
        let message = String(cString: lumen_rs_last_error())
        switch status {
        case LUMEN_RS_E_INVALID_ARGUMENT: throw OEFError.invalidArgument(message)
        case LUMEN_RS_E_IO: throw OEFError.io(message)
        case LUMEN_RS_E_INVALID_JSON: throw OEFError.invalidJSON(message)
        case LUMEN_RS_E_SCHEMA: throw OEFError.schema(message)
        case LUMEN_RS_E_UNSUPPORTED_VERSION: throw OEFError.unsupportedVersion(message)
        case LUMEN_RS_E_CORRUPT: throw OEFError.corrupt(message)
        case LUMEN_RS_E_WOULD_TOUCH_ORIGINAL: throw OEFError.wouldTouchOriginal(message)
        default: throw OEFError.internalError(message)
        }
    }
}

/// One library index row rebuilt from a sidecar package (NFR-R3).
public struct OEFIndexRow: Codable, Equatable, Sendable {
    public let assetId: String
    public let source: String
    public let xxhash64: String
    public let virtualCopyId: String?
    public let settingsHash: String
    public let hasPixels: Bool
    public let stars: Int
    public let flag: String
    public let colorLabel: String
    public let keywords: [String]
    /// The whole edit document as JSON (any edit field, snapshots).
    public var editJSON: String = "{}"

    enum CodingKeys: String, CodingKey {
        case assetId = "asset_id"
        case source, xxhash64
        case virtualCopyId = "virtual_copy_id"
        case settingsHash = "settings_hash"
        case hasPixels = "has_pixels"
        case stars, flag
        case colorLabel = "color_label"
        case keywords
    }
}

/// Stateless OEF operations. Thread-safe (lumen_rs.h).
public enum OEF {
    /// OEF version this build writes.
    public static var version: String { String(cString: lumen_rs_oef_version()) }

    /// `IMG_0001.CR3` -> `IMG_0001.lumen` in the same folder.
    public static func packageDirectory(for original: URL) throws -> URL {
        URL(fileURLWithPath: try takeString { lumen_rs_oef_package_dir(original.path, $0) })
    }

    public static func validate(editJSON: String) throws {
        try OEFError.check(lumen_rs_oef_validate(editJSON))
    }

    /// Reads the master edit, or a virtual copy, as validated JSON.
    public static func readEdit(original: URL, copyId: String? = nil) throws -> String {
        try takeString { out in
            withOptionalCString(copyId) { lumen_rs_oef_read_edit(original.path, $0, out) }
        }
    }

    /// Validates and atomically writes the master edit or a virtual copy.
    public static func writeEdit(original: URL, copyId: String? = nil, editJSON: String) throws {
        try OEFError.check(withOptionalCString(copyId) {
            lumen_rs_oef_write_edit(original.path, $0, editJSON)
        })
    }

    public static func appendHistory(original: URL, entryJSON: String) throws {
        try OEFError.check(lumen_rs_oef_append_history(original.path, entryJSON))
    }

    /// All history entries as a JSON array.
    public static func readHistory(original: URL) throws -> String {
        try takeString { lumen_rs_oef_read_history(original.path, $0) }
    }

    /// Index rows (master edit plus every virtual copy) for a package folder.
    public static func indexRows(packageDirectory: URL) throws -> [OEFIndexRow] {
        let json = try takeString { lumen_rs_oef_index_package(packageDirectory.path, $0) }
        var rows = try JSONDecoder().decode([OEFIndexRow].self, from: Data(json.utf8))
        // Keep each row's edit document as JSON text (Codable has no "any JSON").
        let raw = try JSONSerialization.jsonObject(with: Data(json.utf8)) as? [[String: Any]] ?? []
        for i in rows.indices where i < raw.count {
            if let edit = raw[i]["edit"],
                let data = try? JSONSerialization.data(withJSONObject: edit, options: [.sortedKeys])
            {
                rows[i].editJSON = String(decoding: data, as: UTF8.self)
            }
        }
        return rows
    }

    /// XXH64 (seed 0) of a file as 16 lower-case hex digits (ING-04).
    public static func xxhash64(file: URL) throws -> String {
        try takeString { lumen_rs_xxhash64_file(file.path, $0) }
    }

    private static func takeString(
        _ call: (UnsafeMutablePointer<UnsafeMutablePointer<CChar>?>) -> lumen_rs_status
    ) throws -> String {
        var out: UnsafeMutablePointer<CChar>?
        try OEFError.check(call(&out))
        guard let out else { throw OEFError.internalError("NULL result") }
        defer { lumen_rs_string_free(out) }
        return String(cString: out)
    }

    private static func withOptionalCString<R>(
        _ s: String?, _ body: (UnsafePointer<CChar>?) -> R
    ) -> R {
        guard let s else { return body(nil) }
        return s.withCString { body($0) }
    }
}
