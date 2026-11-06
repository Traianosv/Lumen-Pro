// Library tests (playbook 3.2): LIB-01..LIB-06, NFR-R1, NFR-R3, NFR-P10.
import Foundation
import GRDB
import Testing

@testable import LumenLibrary

/// A temporary library with one volume of fake originals.
struct Fixture {
    let dir: URL
    let photos: URL
    let dbURL: URL
    let library: PhotoLibrary
    let volume: Volume

    init(originals: Int = 0) throws {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("lib-\(UUID().uuidString)")
        photos = dir.appendingPathComponent("Photos/Wedding 2026")
        try FileManager.default.createDirectory(at: photos, withIntermediateDirectories: true)
        dbURL = dir.appendingPathComponent("Library/library.sqlite")
        library = try PhotoLibrary(databaseURL: dbURL)
        volume = try library.addVolume(root: dir.appendingPathComponent("Photos"), name: "Photos")
        for i in 0..<originals { _ = try makeOriginal("IMG_\(String(format: "%04d", i)).CR3") }
    }

    func makeOriginal(_ name: String, bytes: String? = nil) throws -> URL {
        let url = photos.appendingPathComponent(name)
        try Data((bytes ?? "RAW \(name)").utf8).write(to: url)
        return url
    }

    /// Adds an original and sets rating / keywords / IPTC / exposure in its sidecar.
    @discardableResult
    func addItem(
        _ name: String, stars: Int = 0, flag: String = "none", keywords: [String] = [],
        iptc: [String: Any] = [:], exposure: Double? = nil
    ) throws -> String {
        let assetId = try library.addOriginal(try makeOriginal(name), volume: volume)
        try update(ItemRef(assetId: assetId)) { edit in
            var meta: [String: Any] = ["rating": stars, "flag": flag]
            if !keywords.isEmpty { meta["keywords"] = keywords }
            if !iptc.isEmpty { meta["iptc"] = iptc }
            edit["meta"] = meta
            if let exposure { edit["global"] = ["tone": ["exposure_ev": exposure]] }
        }
        return assetId
    }

    func update(_ item: ItemRef, _ change: (inout [String: Any]) -> Void) throws {
        var edit = try JSONSerialization.jsonObject(with: Data(try library.editJSON(item).utf8)) as! [String: Any]
        change(&edit)
        let json = String(decoding: try JSONSerialization.data(withJSONObject: edit), as: UTF8.self)
        try library.saveEdit(item, editJSON: json)
    }
}

/// Comparable view of an item, independent of volume ids.
struct ItemKey: Hashable {
    let assetId, copyId, path, flag, colour, hash: String
    let stars: Int
    let job: String?
    init(_ i: LibraryItem) {
        assetId = i.assetId; copyId = i.copyId; path = i.path; flag = i.flag
        colour = i.colourLabel; hash = i.settingsHash; stars = i.stars; job = i.jobId
    }
}

@Suite("Library")
struct LibraryTests {
    @Test func lib01AddOriginalIndexesItemAndNeverWritesOriginal() throws {
        let f = try Fixture()
        let original = try f.makeOriginal("DSC_0001.NEF", bytes: "ORIGINAL BYTES")
        let before = try FileManager.default.attributesOfItem(atPath: original.path)[.modificationDate] as? Date
        let id = try f.library.addOriginal(original, volume: f.volume)
        let items = try f.library.allItems()
        #expect(items.count == 1)
        #expect(items[0].assetId == id && items[0].fileType == "NEF")
        #expect(items[0].path == "Wedding 2026/DSC_0001.NEF")
        #expect(items[0].isOnline)
        // Sidecar package next to the original (PRD 6.4).
        #expect(FileManager.default.fileExists(atPath: f.photos.appendingPathComponent("DSC_0001.lumen/edit.json").path))
        // NFR-R1: the original is byte-for-byte and timestamp unchanged.
        #expect(try Data(contentsOf: original) == Data("ORIGINAL BYTES".utf8))
        let after = try FileManager.default.attributesOfItem(atPath: original.path)[.modificationDate] as? Date
        #expect(before == after)
        // Adding again does not duplicate.
        _ = try f.library.addOriginal(original, volume: f.volume)
        #expect(try f.library.allItems().count == 1)
    }

    @Test func nfrR3RebuildFromSidecarsRestoresEverything() throws {
        let f = try Fixture()
        let a = try f.addItem("IMG_0001.CR3", stars: 5, flag: "pick", keywords: ["People|Bride"], iptc: ["city": "Athens"])
        let b = try f.addItem("IMG_0002.CR3", stars: 2, keywords: ["Venue"], exposure: 0.7)
        try f.addItem("IMG_0003.CR3", flag: "reject")
        let job = try f.library.createJob(name: "Smith wedding")
        try f.library.assign(assetIds: [a, b], toJob: job.id)
        let copy = try f.library.createVirtualCopy(assetId: a, name: "B/W")
        try f.library.createSnapshot(ItemRef(assetId: b), name: "Before retouch")
        let manual = try f.library.createCollection(name: "Album")
        try f.library.add([ItemRef(assetId: b), ItemRef(assetId: a, copyId: copy)], to: manual.id)
        let smart = try f.library.createSmartCollection(
            name: "Best", rules: [CollectionRule(field: "stars", op: .greaterOrEqual, value: "4")])

        let items = Set(try f.library.allItems().map(ItemKey.init))
        let manualItems = try f.library.items(inCollection: manual.id).map(ItemKey.init)
        let smartItems = try f.library.items(inCollection: smart.id).map(ItemKey.init)
        #expect(items.count == 4)

        // 1. Rebuild in place.
        let report = try f.library.rebuild()
        #expect(report.packages == 3 && report.items == 4 && report.errors.isEmpty)
        #expect(Set(try f.library.allItems().map(ItemKey.init)) == items)

        // 2. Database deleted: a new library over the same folders restores
        //    items, jobs, collections and snapshots.
        try f.library.close()
        for suffix in ["", "-wal", "-shm"] {
            try? FileManager.default.removeItem(atPath: f.dbURL.path + suffix)
        }
        let fresh = try PhotoLibrary(databaseURL: f.dbURL)
        try fresh.addVolume(root: f.dir.appendingPathComponent("Photos"))
        try fresh.rebuild()
        #expect(Set(try fresh.allItems().map(ItemKey.init)) == items)
        #expect(try fresh.jobs() == [job])
        let collections = try fresh.collections()
        #expect(collections.map(\.name).sorted() == ["Album", "Best"])
        #expect(try fresh.items(inCollection: manual.id).map(ItemKey.init) == manualItems)
        #expect(try fresh.items(inCollection: smart.id).map(ItemKey.init) == smartItems)
        #expect(try fresh.snapshots(ItemRef(assetId: b)).map(\.name) == ["Before retouch"])
        #expect(try fresh.search(SearchQuery(text: "bride")).items.map(\.assetId).contains(a))
    }

    @Test func lib02JobsLiveInSidecars() throws {
        let f = try Fixture()
        let a = try f.addItem("IMG_0001.CR3")
        let job = try f.library.createJob(name: "Match day")
        try f.library.assign(assetIds: [a], toJob: job.id)
        #expect(try f.library.editJSON(ItemRef(assetId: a)).contains(job.id))
        #expect(try f.library.allItems()[0].jobId == job.id)
        try f.library.assign(assetIds: [a], toJob: nil)
        #expect(try f.library.allItems()[0].jobId == nil)
        #expect(!(try f.library.editJSON(ItemRef(assetId: a)).contains("pro.lumen")))
        #expect(throws: LibraryError.self) { try f.library.createJob(name: "  ") }
    }

    @Test func lib02SmartCollectionsOnMetadataAndEditFields() throws {
        let f = try Fixture()
        let bright = try f.addItem("A.CR3", stars: 3, keywords: ["Ceremony"], iptc: ["city": "Athens"], exposure: 0.8)
        let best = try f.addItem("B.CR3", stars: 5, keywords: ["Party"], iptc: ["city": "Rome"])
        let rejected = try f.addItem("C.CR3", stars: 1, flag: "reject", exposure: -1.0)

        func ids(_ rules: [CollectionRule], all: Bool = true) throws -> Set<String> {
            let c = try f.library.createSmartCollection(name: "c", rules: rules, matchAll: all)
            return Set(try f.library.items(inCollection: c.id).map(\.assetId))
        }
        #expect(try ids([CollectionRule(field: "stars", op: .greaterOrEqual, value: "3")]) == [bright, best])
        #expect(try ids([CollectionRule(field: "flag", op: .equals, value: "reject")]) == [rejected])
        #expect(try ids([CollectionRule(field: "keyword", op: .equals, value: "Ceremony")]) == [bright])
        #expect(try ids([CollectionRule(field: "iptc:city", op: .equals, value: "Rome")]) == [best])
        #expect(try ids([CollectionRule(field: "edit:$.global.tone.exposure_ev", op: .greaterThan, value: "0.5")]) == [bright])
        #expect(try ids([CollectionRule(field: "file_name", op: .contains, value: "c.cr3")]) == [rejected])
        // Any vs all.
        #expect(try ids([
            CollectionRule(field: "stars", op: .equals, value: "5"),
            CollectionRule(field: "flag", op: .equals, value: "reject"),
        ], all: false) == [best, rejected])
        #expect(try ids([
            CollectionRule(field: "stars", op: .equals, value: "5"),
            CollectionRule(field: "flag", op: .equals, value: "reject"),
        ]) == [])
        // Job-scoped smart collection.
        let job = try f.library.createJob(name: "J")
        try f.library.assign(assetIds: [bright], toJob: job.id)
        let scoped = try f.library.createSmartCollection(
            name: "In job", rules: [CollectionRule(field: "stars", op: .greaterOrEqual, value: "1")], jobId: job.id)
        #expect(try f.library.items(inCollection: scoped.id).map(\.assetId) == [bright])
        // Unknown fields and injection attempts are rejected before reaching SQL.
        for field in ["stars; DROP TABLE asset", "edit:$.x') OR 1=1 --", "iptc:city'--", "nope"] {
            #expect(throws: LibraryError.self) {
                try f.library.createSmartCollection(name: "bad", rules: [CollectionRule(field: field, op: .equals, value: "1")])
            }
        }
    }

    @Test func lib02ManualCollectionsKeepOrder() throws {
        let f = try Fixture()
        let a = try f.addItem("A.CR3"), b = try f.addItem("B.CR3"), c = try f.addItem("C.CR3")
        let col = try f.library.createCollection(name: "Album")
        try f.library.add([ItemRef(assetId: c), ItemRef(assetId: a), ItemRef(assetId: b)], to: col.id)
        #expect(try f.library.items(inCollection: col.id).map(\.assetId) == [c, a, b])
        try f.library.remove([ItemRef(assetId: a)], from: col.id)
        #expect(try f.library.items(inCollection: col.id).map(\.assetId) == [c, b])
    }

    @Test func lib03VirtualCopiesHaveIndependentEdits() throws {
        let f = try Fixture()
        let a = try f.addItem("A.CR3", stars: 4, exposure: 0.3)
        let copy = try f.library.createVirtualCopy(assetId: a, name: "Warm")
        try f.update(ItemRef(assetId: a, copyId: copy)) { edit in
            edit["global"] = ["tone": ["exposure_ev": 1.5]]
        }
        #expect(try f.library.editJSON(ItemRef(assetId: a)).contains("0.3"))
        #expect(try f.library.editJSON(ItemRef(assetId: a, copyId: copy)).contains("1.5"))
        let items = try f.library.allItems()
        #expect(items.count == 2)
        #expect(items.filter(\.isVirtualCopy).count == 1)
        #expect(Set(items.map(\.settingsHash)).count == 2)
    }

    @Test func lib04AndLib05SnapshotsAndHistory() throws {
        let f = try Fixture()
        let a = try f.addItem("A.CR3", exposure: 0.2)
        let item = ItemRef(assetId: a)
        try f.library.createSnapshot(item, name: "Start")
        try f.update(item) { $0["global"] = ["tone": ["exposure_ev": 2.0]] }
        #expect(try f.library.editJSON(item).contains("2"))
        try f.library.restoreSnapshot(item, name: "Start")
        let restored = try f.library.editJSON(item)
        #expect(restored.contains("\"exposure_ev\":0.2"))
        #expect(try f.library.snapshots(item).map(\.name) == ["Start"])
        #expect(throws: LibraryError.self) { try f.library.createSnapshot(item, name: "Start") }
        #expect(throws: LibraryError.self) { try f.library.restoreSnapshot(item, name: "Missing") }
        let steps = try f.library.history(assetId: a)
        #expect(steps.map(\.op) == ["snapshot", "reset"])
        #expect(steps.map(\.seq) == [1, 2])
    }

    @Test func lib06SearchTextFiltersAndFacets() throws {
        let f = try Fixture()
        let bride = try f.addItem("IMG_0001.CR3", stars: 5, keywords: ["People|Bride"], iptc: ["city": "Athens", "headline": "First dance"])
        let groom = try f.addItem("IMG_0002.CR3", stars: 3, keywords: ["People|Groom"], iptc: ["city": "Athens"])
        try f.addItem("IMG_0003.CR3", stars: 1, keywords: ["Venue"], iptc: ["city": "Rome"])
        try f.library.db.write { db in
            try db.execute(sql: "UPDATE asset SET camera = 'Canon EOS R5', iso = 3200 WHERE id = ?", arguments: [bride])
            try db.execute(sql: "UPDATE asset SET camera = 'Nikon Z8', iso = 400 WHERE id != ?", arguments: [bride])
        }
        #expect(try f.library.search(SearchQuery(text: "danc")).items.map(\.assetId) == [bride])
        #expect(Set(try f.library.search(SearchQuery(text: "people")).items.map(\.assetId)) == [bride, groom])
        var q = SearchQuery()
        q.location = "athens"
        q.minStars = 4
        #expect(try f.library.search(q).items.map(\.assetId) == [bride])
        q = SearchQuery()
        q.cameras = ["Nikon Z8"]
        q.isoRange = 100...800
        #expect(try f.library.search(q).total == 2)
        q = SearchQuery()
        q.keywords = ["groom"]
        #expect(try f.library.search(q).items.map(\.assetId) == [groom])
        let all = try f.library.search(SearchQuery())
        #expect(all.total == 3)
        #expect(all.facets["camera"]?.first == FacetValue(value: "Nikon Z8", count: 2))
        #expect(all.facets["location"]?.first == FacetValue(value: "Athens", count: 2))
        #expect(all.facets["keyword"]?.contains(FacetValue(value: "People", count: 2)) == true)
        #expect(all.facets["stars"]?.count == 3)
        // Text with FTS syntax characters is treated as words, not as a query.
        #expect(try f.library.search(SearchQuery(text: "\"bride*")).items.map(\.assetId) == [bride])
        #expect(try f.library.search(SearchQuery(text: "bride OR *")).items.isEmpty)
    }

    @Test func lib01DriveRemovalMarksOfflineThenReconnects() throws {
        let f = try Fixture()
        let a = try f.addItem("A.CR3", stars: 4)
        let root = f.dir.appendingPathComponent("Photos")
        let parked = f.dir.appendingPathComponent("parked-\(UUID().uuidString)")
        // Unplug: the folder disappears (copied away, original deleted).
        try FileManager.default.copyItem(at: root, to: parked)
        try FileManager.default.removeItem(at: root)
        #expect(try f.library.refreshVolumes().first?.isOnline == false)
        let offline = try f.library.allItems()
        #expect(offline.count == 1 && !offline[0].isOnline && offline[0].stars == 4)
        #expect(throws: LibraryError.volumeOffline(f.volume.id)) { try f.library.originalURL(assetId: a) }
        let report = try f.library.rebuild()
        #expect(report.offlineVolumes == 1)
        // Reconnect at the same place.
        try FileManager.default.moveItem(at: parked, to: root)
        #expect(try f.library.refreshVolumes().first?.isOnline == true)
        try f.library.rebuild()
        let back = try f.library.allItems()
        #expect(back.count == 1 && back[0].isOnline && back[0].assetId == a)
    }

    @Test func nfrP10SearchUnder300msWith100kAssets() throws {
        let f = try Fixture()
        let cameras = ["Canon EOS R5", "Nikon Z8", "Sony A7R V", "Fujifilm X-T5"]
        let words = ["bride", "groom", "ceremony", "party", "venue", "portrait", "family", "dance"]
        // Synthetic index rows (sidecars are not needed to measure query speed).
        try f.library.db.write { db in
            let kw = try PhotoLibrary.keywordId(path: "Wedding", db: db)
            for i in 0..<100_000 {
                let id = String(format: "00000000-0000-4000-8000-%012d", i)
                try db.execute(
                    sql: """
                        INSERT INTO asset (id, volume_id, path, xxhash64, file_type, camera, iso, capture_time)
                        VALUES (?, ?, ?, '0000000000000000', 'CR3', ?, ?, ?)
                        """,
                    arguments: [id, f.volume.id, "IMG_\(i).CR3", cameras[i % 4], [100, 400, 1600, 6400][i % 4], 1_780_000_000 + Double(i)])
                try db.execute(
                    sql: "INSERT INTO edit_state (asset_id, settings_hash, updated_at, has_pixels, edit_json) VALUES (?, 'h', 0, 0, '{}')",
                    arguments: [id])
                try db.execute(
                    sql: "INSERT INTO rating (asset_id, stars, flag) VALUES (?, ?, ?)",
                    arguments: [id, i % 6, i % 10 == 0 ? "pick" : "none"])
                if i % 5 == 0 {
                    try db.execute(sql: "INSERT INTO asset_keyword (asset_id, keyword_id) VALUES (?, ?)", arguments: [id, kw])
                }
                try db.execute(
                    sql: "INSERT INTO item_fts (asset_id, virtual_copy_id, text) VALUES (?, '', ?)",
                    arguments: [id, "IMG_\(i) \(words[i % 8]) \(words[(i / 8) % 8])"])
            }
        }
        // Matches i ≡ 40 (mod 120): about 833 of 100,000.
        // The 300 ms gate applies to optimised builds on real hardware
        // (`make perf`). Debug builds and shared CI runners only report:
        // they run 1.5-3x slower and vary run to run (ADR-007, ADR-009).
        #if DEBUG
            let gate = false
        #else
            let gate = ProcessInfo.processInfo.environment["CI"] == nil
        #endif
        var q = SearchQuery(text: "bride")
        q.minStars = 3
        q.cameras = ["Canon EOS R5", "Sony A7R V"]
        q.keywords = ["wedding"]
        let clock = ContinuousClock()
        var result: SearchResult?
        let elapsed = try clock.measure { result = try f.library.search(q) }
        let ms = Double(elapsed.components.attoseconds) / 1e15 + Double(elapsed.components.seconds) * 1000
        print("NFR-P10: 100k assets, \(result?.total ?? 0) matches, results + facets in \(String(format: "%.1f", ms)) ms")
        #expect((result?.total ?? 0) > 0)
        if gate { #expect(ms < 300, "NFR-P10 target is under 300 ms, measured \(ms) ms") }

        // Broad queries: one word (~23k matches) and the whole library.
        for (label, broad) in [("text 'bride'", SearchQuery(text: "bride")), ("no filter", SearchQuery())] {
            var r: SearchResult?
            let t = try clock.measure { r = try f.library.search(broad) }
            let tms = Double(t.components.attoseconds) / 1e15 + Double(t.components.seconds) * 1000
            print("NFR-P10: \(label): \(r?.total ?? 0) matches in \(String(format: "%.1f", tms)) ms")
            if gate { #expect(tms < 300, "NFR-P10 \(label): measured \(tms) ms") }
        }
    }
}
