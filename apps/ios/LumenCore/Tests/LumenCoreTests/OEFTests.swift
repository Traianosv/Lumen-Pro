// OEF through Swift -> C -> Rust (AUT-03, LIB-04, NFR-R1).
import Foundation
import Testing

@testable import LumenCore

@Suite("OEF bridge")
struct OEFTests {
    static let edit = """
        {"oef_version":"1.0",
         "asset":{"id":"0b7e1c2d-3e4f-4a5b-8c6d-7e8f9a0b1c2d","source":"IMG_0001.CR3","xxhash64":"9f1c2b3a4d5e6f70"},
         "engine":{"name":"lumen","version":"0.1.0","process":1},
         "global":{"tone":{"exposure_ev":0.35}},
         "meta":{"rating":5,"flag":"pick","keywords":["bride","first dance"]}}
        """

    func tempOriginal(_ name: String = "IMG_0001.CR3") throws -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("oef-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent(name)
        try Data("RAW BYTES".utf8).write(to: url)
        return url
    }

    @Test func aut03VersionCrossesTheBridge() {
        #expect(OEF.version == "1.0")
    }

    @Test func aut03WriteReadIndexRoundTrip() throws {
        let original = try tempOriginal()
        try OEF.writeEdit(original: original, editJSON: Self.edit)
        let back = try OEF.readEdit(original: original)
        #expect(back.contains("\"exposure_ev\":0.35"))
        let pkg = try OEF.packageDirectory(for: original)
        #expect(pkg.lastPathComponent == "IMG_0001.lumen")
        let rows = try OEF.indexRows(packageDirectory: pkg)
        #expect(rows.count == 1)
        #expect(rows[0].stars == 5 && rows[0].flag == "pick")
        #expect(rows[0].keywords == ["bride", "first dance"])
        #expect(rows[0].virtualCopyId == nil)
        // NFR-R1: the original is untouched.
        #expect(try Data(contentsOf: original) == Data("RAW BYTES".utf8))
    }

    @Test func aut03SchemaViolationThrows() throws {
        let original = try tempOriginal()
        let bad = Self.edit.replacingOccurrences(of: "0.35", with: "99")
        #expect(throws: OEFError.self) { try OEF.validate(editJSON: bad) }
        #expect(throws: OEFError.self) { try OEF.writeEdit(original: original, editJSON: bad) }
    }

    @Test func lib04HistoryRoundTrip() throws {
        let original = try tempOriginal()
        #expect(try OEF.readHistory(original: original) == "[]")
        try OEF.appendHistory(
            original: original,
            entryJSON: #"{"seq":1,"time":"2026-11-06T10:00:00Z","op":"set","path":"/global/tone/exposure_ev","value":0.5}"#)
        #expect(try OEF.readHistory(original: original).contains("\"seq\":1"))
    }
}
