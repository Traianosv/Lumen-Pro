// Jobs (sessions), manual collections and smart collections (LIB-02).
// Job membership lives in each sidecar; collections are mirrored to
// collections.json so rebuild() restores them (ADR-009).
import Foundation
import GRDB
import LumenCore

public struct Job: Equatable, Sendable {
    public let id: String
    public let name: String
}

/// Identifies a library item: an asset's master edit or a virtual copy.
public struct ItemRef: Hashable, Codable, Sendable {
    public let assetId: String
    public let copyId: String
    public init(assetId: String, copyId: String = "") {
        self.assetId = assetId
        self.copyId = copyId
    }
}

public enum RuleOp: String, Codable, Sendable, CaseIterable {
    case equals, notEquals, lessThan, lessOrEqual, greaterThan, greaterOrEqual, contains
}

/// One smart-collection condition. `field` is one of the fixed fields below,
/// `iptc:<field>` for an IPTC field, or `edit:<JSON path>` for any edit field,
/// e.g. `edit:$.global.tone.exposure_ev`.
public struct CollectionRule: Equatable, Codable, Sendable {
    public let field: String
    public let op: RuleOp
    public let value: String
    public init(field: String, op: RuleOp, value: String) {
        self.field = field
        self.op = op
        self.value = value
    }

    /// Fixed fields and the SQL they read.
    static let columns: [String: String] = [
        "stars": "r.stars", "flag": "r.flag", "colour_label": "r.colour_label",
        "camera": "a.camera", "lens": "a.lens", "iso": "a.iso", "aperture": "a.aperture",
        "shutter": "a.shutter", "focal": "a.focal", "capture_time": "a.capture_time",
        "file_type": "a.file_type", "file_name": "a.path", "job": "a.job_id",
        "is_virtual_copy": "(e.virtual_copy_id != '')", "has_pixels": "e.has_pixels",
    ]
}

public struct LibraryCollection: Equatable, Sendable {
    public let id: String
    public let name: String
    public let jobId: String?
    public let isSmart: Bool
    public let matchAll: Bool
    public let rules: [CollectionRule]
}

extension PhotoLibrary {
    // MARK: Jobs

    public func createJob(name: String) throws -> Job {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw LibraryError.invalidName(name) }
        let job = Job(id: UUID().uuidString.lowercased(), name: trimmed)
        try db.write { db in
            try db.execute(
                sql: "INSERT INTO job (id, name, created_at) VALUES (?, ?, ?)",
                arguments: [job.id, job.name, Date().timeIntervalSince1970])
        }
        return job
    }

    public func jobs() throws -> [Job] {
        try db.read { db in
            try Row.fetchAll(db, sql: "SELECT id, name FROM job ORDER BY created_at, name").map {
                Job(id: $0["id"], name: $0["name"])
            }
        }
    }

    func job(id: String) throws -> Job? {
        try db.read { db in
            try Row.fetchOne(db, sql: "SELECT id, name FROM job WHERE id = ?", arguments: [id]).map {
                Job(id: $0["id"], name: $0["name"])
            }
        }
    }

    /// Puts assets in a job (nil removes them). Written to each sidecar so
    /// membership survives a rebuild and travels with the files.
    public func assign(assetIds: [String], toJob jobId: String?) throws {
        let job = try jobId.map { id -> Job in
            guard let job = try self.job(id: id) else { throw LibraryError.notFound("job \(id)") }
            return job
        }
        for assetId in assetIds {
            let original = try originalURL(assetId: assetId)
            var edit = try Self.object(try OEF.readEdit(original: original))
            var extensions = edit["extensions"] as? [String: Any] ?? [:]
            var ours = extensions["pro.lumen"] as? [String: Any] ?? [:]
            ours["job"] = job.map { ["id": $0.id, "name": $0.name] }
            extensions["pro.lumen"] = ours.isEmpty ? nil : ours
            edit["extensions"] = extensions.isEmpty ? nil : extensions
            try OEF.writeEdit(original: original, editJSON: try Self.json(edit))
            try reindex(assetId: assetId)
        }
    }

    // MARK: Collections

    public func createCollection(name: String, jobId: String? = nil) throws -> LibraryCollection {
        try insertCollection(name: name, jobId: jobId, isSmart: false, matchAll: true, rules: [])
    }

    public func createSmartCollection(
        name: String, rules: [CollectionRule], matchAll: Bool = true, jobId: String? = nil
    ) throws -> LibraryCollection {
        for rule in rules { _ = try Self.condition(for: rule) }  // validate before saving
        return try insertCollection(name: name, jobId: jobId, isSmart: true, matchAll: matchAll, rules: rules)
    }

    public func add(_ items: [ItemRef], to collectionId: String) throws {
        try db.write { db in
            var position = try Int.fetchOne(
                db, sql: "SELECT COALESCE(MAX(position), -1) FROM collection_item WHERE collection_id = ?",
                arguments: [collectionId]) ?? -1
            for item in items {
                position += 1
                try db.execute(
                    sql: """
                        INSERT OR IGNORE INTO collection_item (collection_id, asset_id, virtual_copy_id, position)
                        VALUES (?, ?, ?, ?)
                        """,
                    arguments: [collectionId, item.assetId, item.copyId, position])
            }
        }
        try exportCollections()
    }

    public func remove(_ items: [ItemRef], from collectionId: String) throws {
        try db.write { db in
            for item in items {
                try db.execute(
                    sql: "DELETE FROM collection_item WHERE collection_id = ? AND asset_id = ? AND virtual_copy_id = ?",
                    arguments: [collectionId, item.assetId, item.copyId])
            }
        }
        try exportCollections()
    }

    public func deleteCollection(id: String) throws {
        try db.write { db in try db.execute(sql: "DELETE FROM collection WHERE id = ?", arguments: [id]) }
        try exportCollections()
    }

    public func collections() throws -> [LibraryCollection] {
        try db.read { db in try Self.fetchCollections(db) }
    }

    /// Items in a collection: manual order for manual collections, capture
    /// order for smart ones (evaluated live).
    public func items(inCollection id: String) throws -> [LibraryItem] {
        guard let collection = try collections().first(where: { $0.id == id }) else {
            throw LibraryError.notFound("collection \(id)")
        }
        if !collection.isSmart {
            return try db.read { db in
                try Row.fetchAll(
                    db,
                    sql: Self.itemSelect + """
                         JOIN collection_item ci ON ci.asset_id = e.asset_id
                           AND ci.virtual_copy_id = e.virtual_copy_id
                         WHERE ci.collection_id = ? ORDER BY ci.position
                        """, arguments: [id]
                ).map(Self.item)
            }
        }
        var clauses: [String] = []
        var args: [(any DatabaseValueConvertible)?] = []
        for rule in collection.rules {
            let (sql, a) = try Self.condition(for: rule)
            clauses.append(sql)
            args += a
        }
        if let job = collection.jobId {
            clauses = ["(" + (clauses.isEmpty ? "1" : clauses.joined(separator: collection.matchAll ? " AND " : " OR ")) + ")", "a.job_id = ?"]
            args.append(job)
        }
        let whereSQL = clauses.isEmpty
            ? "" : " WHERE " + clauses.joined(separator: collection.jobId != nil ? " AND " : (collection.matchAll ? " AND " : " OR "))
        return try db.read { db in
            try Row.fetchAll(
                db, sql: Self.itemSelect + whereSQL + " ORDER BY a.capture_time, a.path, e.virtual_copy_id",
                arguments: StatementArguments(args)
            ).map(Self.item)
        }
    }

    /// SQL for one rule, with bound arguments. Only whitelisted columns and
    /// validated JSON paths reach the SQL text.
    static func condition(for rule: CollectionRule) throws -> (String, [(any DatabaseValueConvertible)?]) {
        let number = Double(rule.value)
        let value: (any DatabaseValueConvertible)? = number ?? rule.value
        func compare(_ lhs: String) -> String {
            switch rule.op {
            case .equals: return "\(lhs) = ?"
            case .notEquals: return "\(lhs) IS NOT ?"
            case .lessThan: return "\(lhs) < ?"
            case .lessOrEqual: return "\(lhs) <= ?"
            case .greaterThan: return "\(lhs) > ?"
            case .greaterOrEqual: return "\(lhs) >= ?"
            case .contains: return "instr(lower(\(lhs)), lower(?)) > 0"
            }
        }
        if rule.field == "keyword" {
            return ("""
                EXISTS (SELECT 1 FROM asset_keyword ak JOIN keyword k ON k.id = ak.keyword_id
                        WHERE ak.asset_id = e.asset_id AND ak.virtual_copy_id = e.virtual_copy_id
                        AND \(compare("k.name")))
                """, [rule.value])
        }
        if rule.field.hasPrefix("iptc:") {
            let field = String(rule.field.dropFirst(5))
            guard field.range(of: #"^[A-Za-z][A-Za-z0-9_]*$"#, options: .regularExpression) != nil else {
                throw LibraryError.invalidRule(rule.field)
            }
            return ("""
                EXISTS (SELECT 1 FROM iptc i WHERE i.asset_id = e.asset_id
                        AND i.virtual_copy_id = e.virtual_copy_id AND i.field = ? AND \(compare("i.value")))
                """, [field, rule.value])
        }
        if rule.field.hasPrefix("edit:") {
            let path = String(rule.field.dropFirst(5))
            guard path.range(of: #"^\$(\.[A-Za-z_][A-Za-z0-9_]*|\[[0-9]+\])+$"#, options: .regularExpression) != nil
            else { throw LibraryError.invalidRule(rule.field) }
            return (compare("json_extract(e.edit_json, ?)"), [path, value])
        }
        guard let column = CollectionRule.columns[rule.field] else {
            throw LibraryError.invalidRule(rule.field)
        }
        if rule.op == .contains { return (compare(column), [rule.value]) }
        return (compare(column), [value])
    }

    // MARK: Persistence (collections.json)

    private func insertCollection(
        name: String, jobId: String?, isSmart: Bool, matchAll: Bool, rules: [CollectionRule]
    ) throws -> LibraryCollection {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw LibraryError.invalidName(name) }
        let collection = LibraryCollection(
            id: UUID().uuidString.lowercased(), name: trimmed, jobId: jobId, isSmart: isSmart,
            matchAll: matchAll, rules: rules)
        try db.write { db in try Self.insert(collection, items: [], db: db) }
        try exportCollections()
        return collection
    }

    static func insert(_ c: LibraryCollection, items: [ItemRef], db: Database) throws {
        try db.execute(
            sql: "INSERT INTO collection (id, name, job_id, is_smart, match_all, created_at) VALUES (?, ?, ?, ?, ?, ?)",
            arguments: [c.id, c.name, c.jobId, c.isSmart, c.matchAll, Date().timeIntervalSince1970])
        for (i, rule) in c.rules.enumerated() {
            try db.execute(
                sql: "INSERT INTO collection_rule (collection_id, position, field, op, value) VALUES (?, ?, ?, ?, ?)",
                arguments: [c.id, i, rule.field, rule.op.rawValue, rule.value])
        }
        for (i, item) in items.enumerated() {
            try db.execute(
                sql: "INSERT OR IGNORE INTO collection_item (collection_id, asset_id, virtual_copy_id, position) VALUES (?, ?, ?, ?)",
                arguments: [c.id, item.assetId, item.copyId, i])
        }
    }

    static func fetchCollections(_ db: Database) throws -> [LibraryCollection] {
        try Row.fetchAll(db, sql: "SELECT * FROM collection ORDER BY created_at, name").map { row in
            let id: String = row["id"]
            let rules = try Row.fetchAll(
                db, sql: "SELECT field, op, value FROM collection_rule WHERE collection_id = ? ORDER BY position",
                arguments: [id]
            ).map { CollectionRule(field: $0["field"], op: RuleOp(rawValue: $0["op"]) ?? .equals, value: $0["value"]) }
            return LibraryCollection(
                id: id, name: row["name"], jobId: row["job_id"], isSmart: row["is_smart"],
                matchAll: row["match_all"], rules: rules)
        }
    }

    private struct CollectionFile: Codable {
        struct Entry: Codable {
            let id: String
            let name: String
            let jobId: String?
            let isSmart: Bool
            let matchAll: Bool
            let rules: [CollectionRule]
            let items: [ItemRef]
        }
        var version = 1
        var collections: [Entry]
    }

    /// Mirrors collections to collections.json (atomic write).
    func exportCollections() throws {
        let entries = try db.read { db -> [CollectionFile.Entry] in
            try Self.fetchCollections(db).map { c in
                let items = try Row.fetchAll(
                    db, sql: "SELECT asset_id, virtual_copy_id FROM collection_item WHERE collection_id = ? ORDER BY position",
                    arguments: [c.id]
                ).map { ItemRef(assetId: $0["asset_id"], copyId: $0["virtual_copy_id"]) }
                return .init(id: c.id, name: c.name, jobId: c.jobId, isSmart: c.isSmart, matchAll: c.matchAll, rules: c.rules, items: items)
            }
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(CollectionFile(collections: entries)).write(to: collectionsFile, options: .atomic)
    }

    func importCollections() throws {
        guard let data = try? Data(contentsOf: collectionsFile) else { return }
        let file = try JSONDecoder().decode(CollectionFile.self, from: data)
        try db.write { db in
            for e in file.collections {
                // A job collection whose job no longer exists in any sidecar keeps its items, unscoped.
                let jobExists = try e.jobId.map {
                    try Bool.fetchOne(db, sql: "SELECT EXISTS(SELECT 1 FROM job WHERE id = ?)", arguments: [$0]) ?? false
                } ?? true
                try Self.insert(
                    LibraryCollection(id: e.id, name: e.name, jobId: jobExists ? e.jobId : nil, isSmart: e.isSmart, matchAll: e.matchAll, rules: e.rules),
                    items: e.items, db: db)
            }
        }
    }
}
