// Ingest copy engine through Swift -> C -> Rust (ING-04, ING-05, NFR-R1).
import Foundation
import Testing

@testable import LumenCore

@Suite("Ingest copy bridge")
struct IngestCopyTests {
    func tempDir() throws -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("ingest-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    @Test func ing05CopiesToPrimaryAndBackupVerified() throws {
        let dir = try tempDir()
        let source = dir.appendingPathComponent("IMG_0001.CR3")
        let bytes = Data((0..<300_000).map { UInt8(truncatingIfNeeded: $0 &* 31) })
        try bytes.write(to: source)
        let primary = dir.appendingPathComponent("internal/Job/IMG_0001.CR3")
        let backup = dir.appendingPathComponent("ssd/Job/IMG_0001.CR3")

        let report = try IngestCopy.copy(source: source, to: [primary, backup])

        #expect(report.allVerified)
        #expect(report.bytes == 300_000)
        #expect(report.xxhash64 == (try OEF.xxhash64(file: source)))
        #expect(try Data(contentsOf: primary) == bytes)
        #expect(try Data(contentsOf: backup) == bytes)
    }

    @Test func ing04JournalRecordsAndResumes() throws {
        let dir = try tempDir()
        let source = dir.appendingPathComponent("IMG_0002.CR3")
        try Data("RAW".utf8).write(to: source)
        let journal = dir.appendingPathComponent("internal/.lumen-ingest/s.jsonl")
        let report = try IngestCopy.copy(
            source: source, to: [dir.appendingPathComponent("internal/IMG_0002.CR3")])

        try IngestCopy.record(journal: journal, key: "DCIM/IMG_0002.CR3", source: source, report: report)

        let entries = try IngestCopy.journalEntries(at: journal)
        let stamp = try IngestCopy.stamp(of: source)
        #expect(entries.count == 1)
        #expect(entries[0].state == "verified")
        #expect(entries[0].source == "DCIM/IMG_0002.CR3")
        #expect(IngestSourceStamp(size: entries[0].size, mtimeMs: entries[0].mtimeMs) == stamp)
    }

    @Test func ing04MissingSourceIsSourceLost() throws {
        let dir = try tempDir()
        #expect(throws: IngestCopyError.self) {
            _ = try IngestCopy.copy(
                source: dir.appendingPathComponent("gone.CR3"),
                to: [dir.appendingPathComponent("out/gone.CR3")])
        }
        do {
            _ = try IngestCopy.copy(
                source: dir.appendingPathComponent("gone.CR3"),
                to: [dir.appendingPathComponent("out/gone.CR3")])
        } catch IngestCopyError.sourceLost(let message) {
            #expect(message.contains("source lost"))
        }
    }
}
