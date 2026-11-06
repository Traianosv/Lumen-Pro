// Virtual copies (LIB-03), edit history (LIB-04) and snapshots (LIB-05).
// All state lives in the OEF sidecar; the database is re-read after each change.
import Foundation
import GRDB
import LumenCore

/// One history.jsonl step (spec/oef/README.md section 4).
public struct HistoryStep: Decodable, Equatable, Sendable {
    public let seq: Int
    public let time: String
    public let op: String
    public let path: String
    public let label: String?
    public let ai: Bool?
}

public struct SnapshotInfo: Equatable, Sendable {
    public let name: String
    public let created: String
}

extension PhotoLibrary {
    // MARK: Virtual copies (LIB-03)

    /// Creates a virtual copy that starts from the master edit's settings and
    /// is edited independently from then on. Returns the copy id.
    @discardableResult
    public func createVirtualCopy(assetId: String, name: String) throws -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw LibraryError.invalidName(name) }
        let original = try originalURL(assetId: assetId)
        var edit = try Self.object(try OEF.readEdit(original: original))
        let copyId = "vc-" + UUID().uuidString.lowercased().prefix(8)
        edit["copy"] = ["id": copyId, "name": trimmed]
        edit["snapshots"] = nil  // snapshots belong to the edit they were taken from
        try OEF.writeEdit(original: original, copyId: copyId, editJSON: try Self.json(edit))
        try reindex(assetId: assetId)
        return String(copyId)
    }

    /// The edit document of an item, as JSON.
    public func editJSON(_ item: ItemRef) throws -> String {
        try OEF.readEdit(
            original: try originalURL(assetId: item.assetId),
            copyId: item.copyId.isEmpty ? nil : item.copyId)
    }

    /// Replaces an item's edit (validated by the Rust core) and re-indexes it.
    public func saveEdit(_ item: ItemRef, editJSON: String) throws {
        try OEF.writeEdit(
            original: try originalURL(assetId: item.assetId),
            copyId: item.copyId.isEmpty ? nil : item.copyId, editJSON: editJSON)
        try reindex(assetId: item.assetId)
    }

    // MARK: History (LIB-04)

    /// Every edit step of an asset, oldest first.
    public func history(assetId: String) throws -> [HistoryStep] {
        let json = try OEF.readHistory(original: try originalURL(assetId: assetId))
        return try JSONDecoder().decode([HistoryStep].self, from: Data(json.utf8))
    }

    /// Appends one step to the asset's history.
    func recordStep(assetId: String, op: String, path: String, label: String?, value: Any? = nil) throws {
        let original = try originalURL(assetId: assetId)
        let seq = try history(assetId: assetId).count + 1
        var entry: [String: Any] = [
            "seq": seq, "time": Self.timestamp(), "op": op, "path": path,
        ]
        if let label { entry["label"] = label }
        if let value { entry["value"] = value }
        try OEF.appendHistory(original: original, entryJSON: try Self.json(entry))
    }

    // MARK: Snapshots (LIB-05)

    /// Saves the item's current settings under a name.
    public func createSnapshot(_ item: ItemRef, name: String) throws {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw LibraryError.invalidName(name) }
        var edit = try Self.object(try editJSON(item))
        var snapshots = edit["snapshots"] as? [[String: Any]] ?? []
        guard !snapshots.contains(where: { $0["name"] as? String == trimmed }) else {
            throw LibraryError.invalidName("snapshot '\(trimmed)' already exists")
        }
        var snap: [String: Any] = ["name": trimmed, "created": Self.timestamp(), "global": edit["global"] ?? [:]]
        if let layers = edit["layers"] { snap["layers"] = layers }
        if let crop = edit["crop"] { snap["crop"] = crop }
        snapshots.append(snap)
        edit["snapshots"] = snapshots
        try saveEdit(item, editJSON: try Self.json(edit))
        try recordStep(assetId: item.assetId, op: "snapshot", path: "/snapshots", label: trimmed)
    }

    public func snapshots(_ item: ItemRef) throws -> [SnapshotInfo] {
        try db.read { db in
            try Row.fetchAll(
                db, sql: "SELECT name, created FROM snapshot WHERE asset_id = ? AND virtual_copy_id = ? ORDER BY created, name",
                arguments: [item.assetId, item.copyId]
            ).map { SnapshotInfo(name: $0["name"], created: $0["created"]) }
        }
    }

    /// Restores settings (global, layers, crop) from a snapshot. The restore is
    /// itself recorded in history, so it can be undone.
    public func restoreSnapshot(_ item: ItemRef, name: String) throws {
        var edit = try Self.object(try editJSON(item))
        guard let snap = (edit["snapshots"] as? [[String: Any]])?.first(where: { $0["name"] as? String == name })
        else { throw LibraryError.notFound("snapshot '\(name)'") }
        edit["global"] = snap["global"] ?? [:]
        edit["layers"] = snap["layers"]
        edit["crop"] = snap["crop"]
        try saveEdit(item, editJSON: try Self.json(edit))
        try recordStep(assetId: item.assetId, op: "reset", path: "", label: "Restore snapshot '\(name)'")
    }

    static func timestamp() -> String {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f.string(from: Date())
    }
}
