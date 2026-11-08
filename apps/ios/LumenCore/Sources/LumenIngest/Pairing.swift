// RAW+JPEG pairing and dual-slot duplicates (PRD 4.1 ING-07).
//
// Cameras with two card slots write either the same file to both cards
// (backup), RAW to one and JPEG to the other, or RAW+JPEG to one card.
// Files are grouped into images by base name and capture second; the user
// then chooses which formats and which slot to copy.
import Foundation

/// One file found on a source, before copying.
public struct IngestCandidate: Sendable, Hashable {
    /// Unique key, e.g. the path relative to the source root plus slot.
    public let key: String
    /// Folder relative to the source root, e.g. "DCIM/100CANON".
    public let folder: String
    public let fileName: String
    public let size: UInt64
    /// EXIF DateTimeOriginal, if known.
    public let captureDate: Date?
    /// Card slot (or source) number, 1-based.
    public let slot: Int

    public init(
        key: String, folder: String, fileName: String, size: UInt64, captureDate: Date?, slot: Int
    ) {
        self.key = key
        self.folder = folder
        self.fileName = fileName
        self.size = size
        self.captureDate = captureDate
        self.slot = slot
    }

    public var baseName: String { (fileName as NSString).deletingPathExtension }
    public var pathExtension: String { (fileName as NSString).pathExtension }
    public var kind: FileKind { FileKind(extension: pathExtension) }
}

public enum FileKind: Sendable {
    case raw, jpeg, other

    /// RAW extensions match PhotoLibrary.originalExtensions (RAW-01); HEIF
    /// counts as the camera's processed file, like JPEG.
    static let rawExtensions: Set<String> = [
        "CR2", "CR3", "NEF", "NRW", "ARW", "SR2", "RAF", "ORF", "RW2", "PEF", "SRW", "IIQ",
        "3FR", "FFF", "RWL", "DNG",
    ]
    static let jpegExtensions: Set<String> = ["JPG", "JPEG", "HEIC", "HEIF", "HIF"]

    init(extension ext: String) {
        let upper = ext.uppercased()
        self = Self.rawExtensions.contains(upper) ? .raw : Self.jpegExtensions.contains(upper) ? .jpeg : .other
    }
}

public enum FormatChoice: Sendable, Equatable {
    /// Copy RAW and JPEG.
    case all
    /// Copy only the RAW of a RAW+JPEG pair. Images without a RAW keep their JPEG.
    case rawOnly
    /// Copy only the JPEG of a RAW+JPEG pair. Images without a JPEG keep their RAW.
    case jpegOnly
}

public enum SlotChoice: Sendable, Equatable {
    /// Copy every file from every slot.
    case all
    /// Copy one file of each set of identical files, from this slot when it
    /// has one. Files that exist on one card only are always copied.
    case prefer(Int)
}

/// One image: every file that shares a base name and capture moment.
public struct ImageGroup: Sendable, Equatable {
    public let baseName: String
    public let files: [IngestCandidate]

    public var hasRawAndJpeg: Bool {
        files.contains { $0.kind == .raw } && files.contains { $0.kind == .jpeg }
    }

    public var slots: Set<Int> { Set(files.map(\.slot)) }

    /// True when at least one file is on two or more cards (same name, size
    /// and capture time).
    public var hasDualSlotDuplicates: Bool { duplicateSets.contains { $0.count > 1 } }

    /// Files that are copies of each other, one set per distinct file.
    var duplicateSets: [[IngestCandidate]] {
        var sets: [DuplicateKey: [IngestCandidate]] = [:]
        var order: [DuplicateKey] = []
        for file in files {
            let key = DuplicateKey(file)
            if sets[key] == nil { order.append(key) }
            sets[key, default: []].append(file)
        }
        return order.compactMap { sets[$0] }
    }

    /// The files to copy for the user's choices.
    public func selected(formats: FormatChoice, slots: SlotChoice) -> [IngestCandidate] {
        var picked: [IngestCandidate] = []
        for set in duplicateSets {
            switch slots {
            case .all:
                picked += set
            case .prefer(let slot):
                if let best = set.first(where: { $0.slot == slot }) ?? set.min(by: { $0.slot < $1.slot }) {
                    picked.append(best)
                }
            }
        }
        guard hasRawAndJpeg else { return picked }
        switch formats {
        case .all: return picked
        case .rawOnly: return picked.filter { $0.kind != .jpeg }
        case .jpegOnly: return picked.filter { $0.kind != .raw }
        }
    }
}

/// Same file on two cards: same name (ignoring case), size and capture second.
struct DuplicateKey: Hashable {
    let name: String
    let size: UInt64
    let second: Int64?

    init(_ file: IngestCandidate) {
        name = file.fileName.lowercased()
        size = file.size
        second = file.captureDate.map { Int64($0.timeIntervalSince1970.rounded(.down)) }
    }
}

public enum Pairing {
    /// Groups files into images, ordered by capture time then name.
    /// With a capture time, files pair across folders and slots when base
    /// name and second match. Without one, only within the same folder and slot.
    public static func group(_ files: [IngestCandidate]) -> [ImageGroup] {
        struct ImageKey: Hashable {
            let base: String
            let second: Int64?
            let place: String
        }
        var groups: [ImageKey: [IngestCandidate]] = [:]
        for file in files {
            let second = file.captureDate.map { Int64($0.timeIntervalSince1970.rounded(.down)) }
            let key = ImageKey(
                base: file.baseName.lowercased(), second: second,
                place: second == nil ? "\(file.slot)/\(file.folder)" : "")
            groups[key, default: []].append(file)
        }
        return groups.values
            .map { members in
                let sorted = members.sorted { ($0.slot, $0.fileName) < ($1.slot, $1.fileName) }
                return ImageGroup(baseName: sorted[0].baseName, files: sorted)
            }
            .sorted { a, b in
                let da = a.files.compactMap(\.captureDate).min() ?? .distantFuture
                let db = b.files.compactMap(\.captureDate).min() ?? .distantFuture
                return da != db ? da < db : a.baseName < b.baseName
            }
    }
}
