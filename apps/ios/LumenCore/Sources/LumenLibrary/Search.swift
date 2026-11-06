// Full-text and faceted search (LIB-06, NFR-P10: results under 300 ms with
// 100,000 assets). Facets: camera, lens, ISO, date, rating, keyword, location,
// file type; face clusters arrive with face detection (CUL-06, CUL-08).
import Foundation
import GRDB

public struct SearchQuery: Equatable, Sendable {
    /// Free text: every word must match file name, keywords, IPTC text,
    /// camera or lens (prefix match).
    public var text: String?
    public var cameras: [String] = []
    public var lenses: [String] = []
    public var isoRange: ClosedRange<Int>?
    public var dateRange: ClosedRange<Date>?
    public var minStars: Int?
    public var flags: [String] = []
    public var colourLabels: [String] = []
    /// Every keyword must be present (matched by name at any level).
    public var keywords: [String] = []
    /// City, state/province or country (IPTC location fields).
    public var location: String?
    public var fileTypes: [String] = []
    public var jobId: String?
    public var limit = 1000

    public init(text: String? = nil) { self.text = text }
}

public struct FacetValue: Equatable, Sendable {
    public let value: String
    public let count: Int
}

public struct SearchResult: Sendable {
    public let items: [LibraryItem]
    /// Number of matches, which can exceed `items.count` when limited.
    public let total: Int
    public let facets: [String: [FacetValue]]
}

extension PhotoLibrary {
    /// IPTC fields searched by `SearchQuery.location`.
    static let locationFields = ["city", "province_state", "country", "sublocation"]

    public func search(_ query: SearchQuery) throws -> SearchResult {
        let (joinSQL, whereSQL, args) = Self.filter(query)
        let base = """
            FROM edit_state e
            \(joinSQL)
            JOIN asset a ON a.id = e.asset_id
            JOIN rating r ON r.asset_id = e.asset_id AND r.virtual_copy_id = e.virtual_copy_id
            JOIN volume v ON v.id = a.volume_id
            \(whereSQL)
            """
        return try db.read { db in
            // One pass: SQLite groups the matches by every facet column at once
            // and returns only the distinct combinations with their counts;
            // Swift folds those into per-facet totals (NFR-P10).
            var total = 0
            var counts: [String: [String: Int]] = [:]
            let combos = try Row.fetchCursor(
                db,
                sql: """
                    SELECT a.camera, a.lens, r.stars, r.flag, r.colour_label, a.file_type,
                           a.iso, strftime('%Y', a.capture_time, 'unixepoch') AS year, COUNT(*) AS n
                    \(base)
                    GROUP BY 1, 2, 3, 4, 5, 6, 7, 8
                    """, arguments: StatementArguments(args))
            while let row = try combos.next() {
                let n: Int = row[8]
                total += n
                func add(_ facet: String, _ value: String?) {
                    if let value { counts[facet, default: [:]][value, default: 0] += n }
                }
                add("camera", row[0])
                add("lens", row[1])
                add("stars", String(row[2] as Int))
                add("flag", row[3])
                add("colour_label", row[4])
                add("file_type", row[5])
                add("iso", (row[6] as Int?).map(String.init))
                add("year", row[7])
            }
            var facets: [String: [FacetValue]] = [:]
            for (facet, values) in counts {
                facets[facet] = values.map { FacetValue(value: $0.key, count: $0.value) }
                    .sorted { $0.count != $1.count ? $0.count > $1.count : $0.value < $1.value }
                    .prefix(50).map { $0 }
            }
            let items = try Row.fetchAll(
                db,
                sql: Self.itemSelect.replacingOccurrences(
                    of: "FROM edit_state e", with: "FROM edit_state e " + joinSQL) + " " + whereSQL
                    + " ORDER BY a.capture_time, a.path, e.virtual_copy_id LIMIT ?",
                arguments: StatementArguments(args + [query.limit])
            ).map(Self.item)
            facets["keyword"] = try Self.facet(db, select: """
                SELECT k.name AS value, COUNT(*) AS n \(base)
                AND EXISTS (SELECT 1) GROUP BY k.name ORDER BY n DESC, k.name LIMIT 50
                """.replacingOccurrences(
                    of: "FROM edit_state e",
                    with: """
                        FROM asset_keyword ak JOIN keyword k ON k.id = ak.keyword_id
                        JOIN edit_state e ON e.asset_id = ak.asset_id AND e.virtual_copy_id = ak.virtual_copy_id
                        """), args)
            facets["location"] = try Self.facet(db, select: """
                SELECT i.value AS value, COUNT(*) AS n \(base)
                AND i.field IN ('city', 'province_state', 'country') GROUP BY i.value ORDER BY n DESC, i.value LIMIT 50
                """.replacingOccurrences(
                    of: "FROM edit_state e",
                    with: """
                        FROM iptc i
                        JOIN edit_state e ON e.asset_id = i.asset_id AND e.virtual_copy_id = i.virtual_copy_id
                        """), args)
            return SearchResult(items: items, total: total, facets: facets)
        }
    }

    static func facet(_ db: Database, select sql: String, _ args: [(any DatabaseValueConvertible)?]) throws
        -> [FacetValue]
    {
        try Row.fetchAll(db, sql: sql, arguments: StatementArguments(args)).compactMap { row in
            guard let value: String = row["value"] else { return nil }
            return FacetValue(value: value, count: row["n"])
        }
    }

    /// Join for the text match (evaluated once, then joined by primary key)
    /// and a WHERE clause (always present, so facets can append " AND ...").
    /// Arguments are in SQL order: the join's first.
    static func filter(_ q: SearchQuery) -> (String, String, [(any DatabaseValueConvertible)?]) {
        var clauses = ["1"]
        var args: [(any DatabaseValueConvertible)?] = []
        var join = ""
        func any(_ column: String, _ values: [String]) {
            guard !values.isEmpty else { return }
            clauses.append("\(column) IN (" + values.map { _ in "?" }.joined(separator: ", ") + ")")
            args += values.map { $0 }
        }
        if let fts = ftsQuery(q.text) {
            join = """
                JOIN (SELECT asset_id AS fa, virtual_copy_id AS fc FROM item_fts WHERE item_fts MATCH ?) f
                  ON e.asset_id = f.fa AND e.virtual_copy_id = f.fc
                """
            args.append(fts)
        }
        any("a.camera", q.cameras)
        any("a.lens", q.lenses)
        any("r.flag", q.flags)
        any("r.colour_label", q.colourLabels)
        any("a.file_type", q.fileTypes.map { $0.uppercased() })
        if let iso = q.isoRange {
            clauses.append("a.iso BETWEEN ? AND ?")
            args += [iso.lowerBound, iso.upperBound]
        }
        if let dates = q.dateRange {
            clauses.append("a.capture_time BETWEEN ? AND ?")
            args += [dates.lowerBound.timeIntervalSince1970, dates.upperBound.timeIntervalSince1970]
        }
        if let stars = q.minStars {
            clauses.append("r.stars >= ?")
            args.append(stars)
        }
        for keyword in q.keywords {
            clauses.append("""
                EXISTS (SELECT 1 FROM asset_keyword ak2 JOIN keyword k2 ON k2.id = ak2.keyword_id
                        WHERE ak2.asset_id = e.asset_id AND ak2.virtual_copy_id = e.virtual_copy_id
                        AND k2.name = ? COLLATE NOCASE)
                """)
            args.append(keyword)
        }
        if let place = q.location, !place.isEmpty {
            clauses.append("""
                EXISTS (SELECT 1 FROM iptc i2 WHERE i2.asset_id = e.asset_id
                        AND i2.virtual_copy_id = e.virtual_copy_id
                        AND i2.field IN ('city', 'province_state', 'country', 'sublocation')
                        AND i2.value = ? COLLATE NOCASE)
                """)
            args.append(place)
        }
        if let job = q.jobId {
            clauses.append("a.job_id = ?")
            args.append(job)
        }
        return (join, "WHERE " + clauses.joined(separator: " AND "), args)
    }

    /// Turns user text into a safe FTS5 query: each word quoted, prefix-matched.
    static func ftsQuery(_ text: String?) -> String? {
        let words = (text ?? "")
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
        guard !words.isEmpty else { return nil }
        return words.map { "\"\($0)\"*" }.joined(separator: " ")
    }
}
