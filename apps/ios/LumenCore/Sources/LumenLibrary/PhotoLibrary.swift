// File-based photo library (PRD 4.3, LIB-01..LIB-06; NFR-R1, NFR-R3, NFR-P10).
//
// Originals stay in user-visible folders on "volumes" (internal storage,
// external drives). Each library item is an asset's master edit or one of its
// virtual copies, read from OEF sidecars. The SQLite database (GRDB, PRD 6.2)
// is an index that `rebuild()` recreates from sidecars plus collections.json
// (ADR-009). Originals are never opened for writing.
import Foundation
import GRDB
import LumenCore

public enum LibraryError: Error, Equatable, Sendable {
    case volumeOffline(String)
    case notFound(String)
    case invalidRule(String)
    case invalidName(String)
}

/// A folder tree the library reads originals from.
public struct Volume: Equatable, Sendable {
    public let id: String
    public let name: String
    public let rootPath: String
    public let isOnline: Bool
}

/// One library item: an asset's master edit (`copyId == ""`) or a virtual copy.
public struct LibraryItem: Equatable, Sendable {
    public let assetId: String
    public let copyId: String
    public let volumeId: String
    public let path: String
    public let fileType: String
    public let stars: Int
    public let flag: String
    public let colourLabel: String
    public let camera: String?
    public let lens: String?
    public let iso: Int?
    public let captureTime: Date?
    public let jobId: String?
    public let settingsHash: String
    public let isOnline: Bool

    public var fileName: String { (path as NSString).lastPathComponent }
    public var isVirtualCopy: Bool { !copyId.isEmpty }
}

public struct RebuildReport: Equatable, Sendable {
    public var packages = 0
    public var items = 0
    public var offlineVolumes = 0
    public var errors: [String] = []
}

public final class PhotoLibrary: Sendable {
    let db: DatabasePool
    let collectionsFile: URL

    /// File types the library recognises as originals (RAW-01).
    static let originalExtensions: Set<String> = [
        "CR2", "CR3", "NEF", "NRW", "ARW", "SR2", "RAF", "ORF", "RW2", "PEF", "SRW", "IIQ",
        "3FR", "FFF", "RWL", "DNG", "JPG", "JPEG", "HEIC", "HEIF", "TIF", "TIFF", "PNG",
    ]

    /// Opens (creating if needed) the library database at `databaseURL`.
    public init(databaseURL: URL) throws {
        try FileManager.default.createDirectory(
            at: databaseURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        db = try DatabasePool(path: databaseURL.path)
        collectionsFile = databaseURL.deletingLastPathComponent()
            .appendingPathComponent("collections.json")
        try LibrarySchema.migrator.migrate(db)
    }

    /// Closes the database. The library must not be used afterwards.
    public func close() throws {
        try db.close()
    }

    // MARK: - Volumes (LIB-01)

    /// Registers a folder tree. Stores a bookmark so the folder is found again
    /// after relaunch, renames and drive reconnection.
    @discardableResult
    public func addVolume(root: URL, name: String? = nil) throws -> Volume {
        let bookmark = try withAccess(root) {
            try root.bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil)
        }
        let volume = Volume(
            id: UUID().uuidString.lowercased(), name: name ?? root.lastPathComponent,
            rootPath: root.path, isOnline: true)
        try db.write { db in
            try db.execute(
                sql: """
                    INSERT INTO volume (id, name, bookmark, root_path, is_online, last_seen_at)
                    VALUES (?, ?, ?, ?, 1, ?)
                    """,
                arguments: [volume.id, volume.name, bookmark, volume.rootPath, Date().timeIntervalSince1970])
        }
        return volume
    }

    public func volumes() throws -> [Volume] {
        try db.read { db in
            try Row.fetchAll(db, sql: "SELECT * FROM volume ORDER BY name").map(Self.volume)
        }
    }

    /// Resolves every volume's bookmark and marks it online or offline. Items on
    /// an offline volume stay in the library, shown as offline, never deleted.
    @discardableResult
    public func refreshVolumes() throws -> [Volume] {
        let rows = try db.read { db in try Row.fetchAll(db, sql: "SELECT * FROM volume") }
        for row in rows {
            let id: String = row["id"]
            let resolved = Self.resolve(bookmark: row["bookmark"])
            try db.write { db in
                if let (url, fresh) = resolved {
                    try db.execute(
                        sql: """
                            UPDATE volume SET is_online = 1, root_path = ?, last_seen_at = ?,
                              bookmark = COALESCE(?, bookmark) WHERE id = ?
                            """,
                        arguments: [url.path, Date().timeIntervalSince1970, fresh, id])
                } else {
                    try db.execute(sql: "UPDATE volume SET is_online = 0 WHERE id = ?", arguments: [id])
                }
            }
        }
        return try volumes()
    }

    /// The volume's current root, or nil when it is offline.
    func rootURL(volumeId: String) throws -> URL? {
        let row = try db.read { db in
            try Row.fetchOne(db, sql: "SELECT * FROM volume WHERE id = ?", arguments: [volumeId])
        }
        guard let row else { throw LibraryError.notFound("volume \(volumeId)") }
        guard (row["is_online"] as Int) == 1 else { return nil }
        return Self.resolve(bookmark: row["bookmark"])?.0
    }

    /// Location of an item's original. Throws when its volume is offline.
    public func originalURL(assetId: String) throws -> URL {
        let row = try db.read { db in
            try Row.fetchOne(
                db, sql: "SELECT volume_id, path FROM asset WHERE id = ?", arguments: [assetId])
        }
        guard let row else { throw LibraryError.notFound("asset \(assetId)") }
        guard let root = try rootURL(volumeId: row["volume_id"]) else {
            throw LibraryError.volumeOffline(row["volume_id"])
        }
        return root.appendingPathComponent(row["path"] as String)
    }

    // MARK: - Adding and rebuilding (LIB-01, NFR-R3)

    /// Brings an original into the library in place: hashes it, writes a
    /// neutral sidecar if it has none, and indexes it. Ingest (ING-01..09)
    /// copies files first and then calls this. The original is only read.
    @discardableResult
    public func addOriginal(_ original: URL, volume: Volume, jobId: String? = nil) throws -> String {
        guard let root = try rootURL(volumeId: volume.id) else {
            throw LibraryError.volumeOffline(volume.id)
        }
        return try withAccess(root) {
            let package = try OEF.packageDirectory(for: original)
            if !FileManager.default.fileExists(atPath: package.appendingPathComponent("edit.json").path) {
                var edit: [String: Any] = [
                    "oef_version": OEF.version,
                    "asset": [
                        "id": UUID().uuidString.lowercased(),
                        "source": original.lastPathComponent,
                        "xxhash64": try OEF.xxhash64(file: original),
                    ],
                    "engine": ["name": "lumen", "version": Engine.version, "process": 1],
                    "global": [String: Any](),
                ]
                if let jobId, let found = try self.job(id: jobId) {
                    edit["extensions"] = ["pro.lumen": ["job": ["id": found.id, "name": found.name]]]
                }
                try OEF.writeEdit(original: original, editJSON: try Self.json(edit))
            }
            let rows = try indexPackage(package, volumeId: volume.id, root: root)
            guard let assetId = rows.first?.assetId else { throw LibraryError.notFound(original.path) }
            return assetId
        }
    }

    /// Recreates the whole index from the sidecars on every online volume and
    /// from collections.json. Jobs come from the sidecars themselves.
    @discardableResult
    public func rebuild() throws -> RebuildReport {
        var report = RebuildReport()
        let volumes = try refreshVolumes()
        try db.write { db in
            try db.execute(sql: """
                DELETE FROM asset; DELETE FROM item_fts; DELETE FROM keyword;
                DELETE FROM collection; DELETE FROM job;
                """)
        }
        for volume in volumes {
            guard volume.isOnline, let root = try rootURL(volumeId: volume.id) else {
                report.offlineVolumes += 1
                continue
            }
            withAccess(root) {
                let walker = FileManager.default.enumerator(
                    at: root, includingPropertiesForKeys: [.isDirectoryKey],
                    options: [.skipsHiddenFiles])
                while let url = walker?.nextObject() as? URL {
                    guard url.pathExtension == "lumen" else { continue }
                    walker?.skipDescendants()
                    do {
                        let rows = try indexPackage(url, volumeId: volume.id, root: root)
                        report.packages += 1
                        report.items += rows.count
                    } catch {
                        report.errors.append("\(url.path): \(error)")
                    }
                }
            }
        }
        try importCollections()
        return report
    }

    /// Indexes one sidecar package (master edit and virtual copies).
    @discardableResult
    func indexPackage(_ package: URL, volumeId: String, root: URL) throws -> [OEFIndexRow] {
        let rows = try OEF.indexRows(packageDirectory: package)
        guard let master = rows.first(where: { $0.virtualCopyId == nil }) else { return rows }
        let original = package.deletingLastPathComponent().appendingPathComponent(master.source)
        let relative = Self.relativePath(original, root: root)
        let masterEdit = try Self.object(master.editJSON)
        let job = ((masterEdit["extensions"] as? [String: Any])?["pro.lumen"] as? [String: Any])?["job"]
            as? [String: Any]
        try db.write { db in
            if let id = job?["id"] as? String {
                try db.execute(
                    sql: "INSERT OR IGNORE INTO job (id, name, created_at) VALUES (?, ?, ?)",
                    arguments: [id, job?["name"] as? String ?? id, Date().timeIntervalSince1970])
            }
            try db.execute(
                sql: """
                    INSERT INTO asset (id, volume_id, path, xxhash64, file_type, job_id)
                    VALUES (?, ?, ?, ?, ?, ?)
                    ON CONFLICT(id) DO UPDATE SET volume_id = excluded.volume_id,
                      path = excluded.path, xxhash64 = excluded.xxhash64,
                      file_type = excluded.file_type, job_id = excluded.job_id
                    """,
                arguments: [
                    master.assetId, volumeId, relative, master.xxhash64,
                    original.pathExtension.uppercased(), job?["id"] as? String,
                ])
            try db.execute(sql: "DELETE FROM edit_state WHERE asset_id = ?", arguments: [master.assetId])
            try db.execute(sql: "DELETE FROM item_fts WHERE asset_id = ?", arguments: [master.assetId])
            for row in rows {
                try Self.insertItem(row, fileName: original.lastPathComponent, db: db)
            }
        }
        return rows
    }

    static func insertItem(_ row: OEFIndexRow, fileName: String, db: Database) throws {
        let copy = row.virtualCopyId ?? ""
        let edit = try object(row.editJSON)
        try db.execute(
            sql: """
                INSERT INTO edit_state (asset_id, virtual_copy_id, settings_hash, updated_at,
                  has_pixels, edit_json) VALUES (?, ?, ?, ?, ?, ?)
                """,
            arguments: [row.assetId, copy, row.settingsHash, Date().timeIntervalSince1970, row.hasPixels, row.editJSON])
        try db.execute(
            sql: "INSERT INTO rating (asset_id, virtual_copy_id, stars, flag, colour_label) VALUES (?, ?, ?, ?, ?)",
            arguments: [row.assetId, copy, row.stars, row.flag, row.colorLabel])

        var text = [fileName]
        let iptc = (edit["meta"] as? [String: Any])?["iptc"] as? [String: Any] ?? [:]
        for (field, value) in iptc {
            for v in (value as? [String]) ?? [value as? String].compactMap({ $0 }) {
                try db.execute(
                    sql: "INSERT INTO iptc (asset_id, virtual_copy_id, field, value) VALUES (?, ?, ?, ?)",
                    arguments: [row.assetId, copy, field, v])
                text.append(v)
            }
        }
        for keyword in row.keywords {
            // Every level of "A|B|C" applies, so searching "A" finds children (META-06).
            for id in try keywordPathIds(path: keyword, db: db) {
                try db.execute(
                    sql: "INSERT OR IGNORE INTO asset_keyword (asset_id, virtual_copy_id, keyword_id) VALUES (?, ?, ?)",
                    arguments: [row.assetId, copy, id])
            }
            text.append(keyword.replacingOccurrences(of: "|", with: " "))
        }
        for snap in edit["snapshots"] as? [[String: Any]] ?? [] {
            try db.execute(
                sql: "INSERT INTO snapshot (asset_id, virtual_copy_id, name, created) VALUES (?, ?, ?, ?)",
                arguments: [row.assetId, copy, snap["name"] as? String ?? "", snap["created"] as? String ?? ""])
        }
        try db.execute(
            sql: "INSERT INTO item_fts (asset_id, virtual_copy_id, text) VALUES (?, ?, ?)",
            arguments: [row.assetId, copy, text.joined(separator: " ")])
    }

    /// Keyword id for a hierarchical path "A|B|C", creating missing levels (META-06).
    static func keywordId(path: String, db: Database) throws -> Int64 {
        guard let leaf = try keywordPathIds(path: path, db: db).last else {
            throw LibraryError.invalidName("empty keyword")
        }
        return leaf
    }

    /// Ids of every level of "A|B|C", root first, creating missing levels.
    static func keywordPathIds(path: String, db: Database) throws -> [Int64] {
        var ids: [Int64] = []
        var parent: Int64?
        for name in path.split(separator: "|").map({ $0.trimmingCharacters(in: .whitespaces) })
        where !name.isEmpty {
            if let id = try Int64.fetchOne(
                db, sql: "SELECT id FROM keyword WHERE name = ? AND parent_id IS ?",
                arguments: [name, parent])
            {
                parent = id
            } else {
                try db.execute(
                    sql: "INSERT INTO keyword (name, parent_id) VALUES (?, ?)", arguments: [name, parent])
                parent = db.lastInsertedRowID
            }
            if let parent { ids.append(parent) }
        }
        return ids
    }

    // MARK: - Items

    static let itemSelect = """
        SELECT e.asset_id, e.virtual_copy_id, e.settings_hash, a.volume_id, a.path, a.file_type,
               a.camera, a.lens, a.iso, a.capture_time, a.job_id,
               r.stars, r.flag, r.colour_label, v.is_online
        FROM edit_state e
        JOIN asset a ON a.id = e.asset_id
        JOIN rating r ON r.asset_id = e.asset_id AND r.virtual_copy_id = e.virtual_copy_id
        JOIN volume v ON v.id = a.volume_id
        """

    static func item(_ row: Row) -> LibraryItem {
        let time: Double? = row["capture_time"]
        return LibraryItem(
            assetId: row["asset_id"], copyId: row["virtual_copy_id"], volumeId: row["volume_id"],
            path: row["path"], fileType: row["file_type"], stars: row["stars"], flag: row["flag"],
            colourLabel: row["colour_label"], camera: row["camera"], lens: row["lens"],
            iso: row["iso"], captureTime: time.map(Date.init(timeIntervalSince1970:)),
            jobId: row["job_id"], settingsHash: row["settings_hash"],
            isOnline: (row["is_online"] as Int) == 1)
    }

    /// Every item, ordered by capture time then path.
    public func allItems() throws -> [LibraryItem] {
        try db.read { db in
            try Row.fetchAll(
                db, sql: Self.itemSelect + " ORDER BY a.capture_time, a.path, e.virtual_copy_id"
            ).map(Self.item)
        }
    }

    /// Re-reads one asset's sidecar after it changed.
    func reindex(assetId: String) throws {
        let original = try originalURL(assetId: assetId)
        let volumeId = try db.read { db in
            try String.fetchOne(db, sql: "SELECT volume_id FROM asset WHERE id = ?", arguments: [assetId])
        }
        guard let volumeId, let root = try rootURL(volumeId: volumeId) else {
            throw LibraryError.notFound(assetId)
        }
        try withAccess(root) {
            _ = try indexPackage(try OEF.packageDirectory(for: original), volumeId: volumeId, root: root)
        }
    }

    // MARK: - Helpers

    static func volume(_ row: Row) -> Volume {
        Volume(
            id: row["id"], name: row["name"], rootPath: row["root_path"],
            isOnline: (row["is_online"] as Int) == 1)
    }

    /// Resolves a bookmark; returns the URL and a refreshed bookmark if stale.
    static func resolve(bookmark: Data) -> (URL, Data?)? {
        var stale = false
        guard
            let url = try? URL(
                resolvingBookmarkData: bookmark, options: [], relativeTo: nil,
                bookmarkDataIsStale: &stale)
        else { return nil }
        var isDir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir), isDir.boolValue
        else { return nil }
        let fresh = stale ? try? url.bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil) : nil
        return (url, fresh)
    }

    /// Security-scoped access for folders chosen through the document picker
    /// (iPadOS). A no-op for folders the app can already read.
    func withAccess<T>(_ url: URL, _ body: () throws -> T) rethrows -> T {
        let started = url.startAccessingSecurityScopedResource()
        defer { if started { url.stopAccessingSecurityScopedResource() } }
        return try body()
    }

    static func relativePath(_ url: URL, root: URL) -> String {
        let r = root.standardizedFileURL.resolvingSymlinksInPath().path
        let p = url.standardizedFileURL.resolvingSymlinksInPath().path
        return p.hasPrefix(r + "/") ? String(p.dropFirst(r.count + 1)) : p
    }

    static func object(_ json: String) throws -> [String: Any] {
        try JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any] ?? [:]
    }

    static func json(_ object: Any) throws -> String {
        String(decoding: try JSONSerialization.data(withJSONObject: object, options: [.sortedKeys]), as: UTF8.self)
    }
}
