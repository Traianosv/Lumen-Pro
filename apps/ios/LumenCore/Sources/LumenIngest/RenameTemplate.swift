// Rename templates for ingest (PRD 4.1 ING-06, PRD 5.7 locale-aware date tokens).
//
// Tokens: {date[:pattern]} {time[:pattern]} {serial} {seq[:digits]} {job} {original}.
// Date and time patterns are Unicode date field patterns, formatted in the
// user's locale, so "d MMMM yyyy" gives "8 Νοεμβρίου 2026" in Greek.
// The original extension is always kept. Names are made safe for exFAT, FAT32,
// APFS and SMB shares.
//
// APIs (docs checked):
// - DateFormatter.dateFormat / locale / timeZone:
//   https://developer.apple.com/documentation/foundation/dateformatter
// - Date field symbols: https://www.unicode.org/reports/tr35/tr35-dates.html#Date_Field_Symbol_Table
import Foundation

/// Values a template is filled from, one file at a time.
public struct RenameContext: Sendable, Equatable {
    /// Name on the card, with extension, e.g. "IMG_0042.CR3".
    public var originalName: String
    /// EXIF DateTimeOriginal, if the file has one.
    public var captureDate: Date?
    /// Used when there is no capture date (file modification date).
    public var fallbackDate: Date
    public var cameraSerial: String?
    /// 1-based position in this import, in capture order.
    public var sequence: Int
    public var jobName: String

    public init(
        originalName: String, captureDate: Date?, fallbackDate: Date, cameraSerial: String?,
        sequence: Int, jobName: String
    ) {
        self.originalName = originalName
        self.captureDate = captureDate
        self.fallbackDate = fallbackDate
        self.cameraSerial = cameraSerial
        self.sequence = sequence
        self.jobName = jobName
    }

    var baseName: String { (originalName as NSString).deletingPathExtension }
    var pathExtension: String { (originalName as NSString).pathExtension }
}

public struct RenameTemplate: Sendable, Equatable {
    public enum Error: Swift.Error, Equatable, Sendable {
        case empty
        case unbalancedBrace
        case unknownToken(String)
        case badArgument(String, String)
    }

    enum Part: Sendable, Equatable {
        case literal(String)
        case date(String)
        case time(String)
        case serial
        case sequence(digits: Int)
        case job
        case original
    }

    public let pattern: String
    let parts: [Part]

    /// Parses and validates `pattern`. Throws on unknown tokens or arguments.
    public init(_ pattern: String) throws {
        guard !pattern.trimmingCharacters(in: .whitespaces).isEmpty else { throw Error.empty }
        self.pattern = pattern
        var parts: [Part] = []
        var rest = Substring(pattern)
        while let open = rest.firstIndex(of: "{") {
            if open > rest.startIndex { parts.append(.literal(String(rest[..<open]))) }
            guard let close = rest[open...].firstIndex(of: "}") else { throw Error.unbalancedBrace }
            let body = rest[rest.index(after: open)..<close]
            let pieces = body.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false)
            let name = String(pieces[0])
            let argument = pieces.count > 1 ? String(pieces[1]) : nil
            parts.append(try Self.part(name: name, argument: argument))
            rest = rest[rest.index(after: close)...]
        }
        if rest.contains("}") { throw Error.unbalancedBrace }
        if !rest.isEmpty { parts.append(.literal(String(rest))) }
        self.parts = parts
    }

    private static func part(name: String, argument: String?) throws -> Part {
        switch name {
        case "date": return .date(argument.flatMap { $0.isEmpty ? nil : $0 } ?? "yyyyMMdd")
        case "time": return .time(argument.flatMap { $0.isEmpty ? nil : $0 } ?? "HHmmss")
        case "serial": return .serial
        case "job": return .job
        case "original": return .original
        case "seq":
            guard let argument else { return .sequence(digits: 4) }
            guard let digits = Int(argument), (1...9).contains(digits) else {
                throw Error.badArgument(name, argument)
            }
            return .sequence(digits: digits)
        default: throw Error.unknownToken(name)
        }
    }

    /// The new name without extension. Never empty: falls back to the original.
    public func baseName(for context: RenameContext, locale: Locale, timeZone: TimeZone) -> String {
        let date = context.captureDate ?? context.fallbackDate
        var raw = ""
        for part in parts {
            switch part {
            case .literal(let text): raw += text
            case .date(let format), .time(let format):
                raw += Self.format(date, format, locale: locale, timeZone: timeZone)
            case .serial: raw += context.cameraSerial.flatMap { $0.isEmpty ? nil : $0 } ?? Self.emptyMark
            case .sequence(let digits): raw += Self.padded(context.sequence, digits: digits)
            case .job: raw += context.jobName.isEmpty ? Self.emptyMark : context.jobName
            case .original: raw += context.baseName
            }
        }
        let name = Self.sanitise(Self.dropEmptyTokens(raw))
        return name.isEmpty ? Self.sanitise(context.baseName) : name
    }

    /// The new name with the original extension.
    public func fileName(for context: RenameContext, locale: Locale, timeZone: TimeZone) -> String {
        let base = baseName(for: context, locale: locale, timeZone: timeZone)
        let ext = context.pathExtension
        return ext.isEmpty ? base : "\(base).\(ext)"
    }

    // MARK: - Helpers

    /// Stands in for an empty token until it is removed with one neighbouring
    /// separator, so "{date}_{serial}_{seq}" without a serial is "date_seq".
    private static let emptyMark = "\u{1}"

    private static func dropEmptyTokens(_ raw: String) -> String {
        var s = raw
        for sep in ["_", "-", " ", "."] {
            s = s.replacingOccurrences(of: sep + emptyMark, with: "")
            s = s.replacingOccurrences(of: emptyMark + sep, with: "")
        }
        return s.replacingOccurrences(of: emptyMark, with: "")
    }

    /// ASCII digits always: file names must sort the same on every device
    /// and tool (ADR-012).
    private static func padded(_ n: Int, digits: Int) -> String {
        let s = String(max(n, 0))
        return s.count >= digits ? s : String(repeating: "0", count: digits - s.count) + s
    }

    private static func format(_ date: Date, _ pattern: String, locale: Locale, timeZone: TimeZone) -> String {
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.timeZone = timeZone
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.dateFormat = pattern
        return formatter.string(from: date)
    }

    /// Characters not allowed in names on exFAT/FAT32/SMB, plus control
    /// characters, become "_". Leading/trailing spaces and dots are removed,
    /// and names are capped at 200 characters.
    static func sanitise(_ name: String) -> String {
        let illegal = Set("/\\:*?\"<>|")
        let mapped = String(
            name.map { c -> Character in
                if illegal.contains(c) { return "_" }
                if c.unicodeScalars.contains(where: { $0.properties.generalCategory == .control }) {
                    return "_"
                }
                return c
            })
        let trimmed = mapped.trimmingCharacters(in: CharacterSet(charactersIn: " ."))
        return String(trimmed.prefix(200))
    }
}

/// Hands out names that do not collide with files already in the destination
/// or with names handed out earlier in the same import. Comparison ignores
/// case, as exFAT and default APFS do. A RAW+JPEG pair asks for one base name
/// that is free for every extension, so the pair keeps matching names.
public struct NameAllocator: Sendable {
    private var taken: Set<String>

    public init(existing: some Sequence<String>) {
        taken = Set(existing.map { $0.lowercased() })
    }

    public mutating func allocate(base: String, extensions: [String]) -> String {
        var candidate = base
        var n = 1
        while extensions.contains(where: { taken.contains(Self.key(candidate, $0)) }) {
            n += 1
            candidate = "\(base)-\(n)"
        }
        for ext in extensions { taken.insert(Self.key(candidate, ext)) }
        return candidate
    }

    private static func key(_ base: String, _ ext: String) -> String {
        (ext.isEmpty ? base : "\(base).\(ext)").lowercased()
    }
}
