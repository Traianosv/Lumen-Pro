// Rename templates (playbook 3.3b): ING-06, PRD 5.7 locale-aware date tokens.
import Foundation
import Testing

@testable import LumenIngest

@Suite("Rename templates")
struct RenameTemplateTests {
    static let utc = TimeZone(identifier: "UTC")!
    /// 2026-11-08 14:05:09 UTC.
    static let shot = Date(timeIntervalSince1970: 1_794_146_709)

    func context(
        _ original: String = "IMG_0042.CR3", serial: String? = "032021001234", sequence: Int = 7,
        job: String = "Smith Wedding", date: Date? = shot
    ) -> RenameContext {
        RenameContext(
            originalName: original, captureDate: date, fallbackDate: Date(timeIntervalSince1970: 0),
            cameraSerial: serial, sequence: sequence, jobName: job)
    }

    func name(_ pattern: String, _ ctx: RenameContext, locale: String = "en_US_POSIX") throws -> String {
        try RenameTemplate(pattern).fileName(
            for: ctx, locale: Locale(identifier: locale), timeZone: Self.utc)
    }

    @Test func ing06TokensProduceExpectedNames() throws {
        let ctx = context()
        #expect(try name("{date}_{time}_{seq}", ctx) == "20261108_140509_0007.CR3")
        #expect(try name("{job}-{serial}-{seq:3}", ctx) == "Smith Wedding-032021001234-007.CR3")
        #expect(try name("{date:yyyy-MM-dd}/{original}", ctx) == "2026-11-08_IMG_0042.CR3")
        #expect(try name("{original}", ctx) == "IMG_0042.CR3")
    }

    @Test func ing06DateTokensFollowTheLocale() throws {
        let ctx = context()
        #expect(try name("{date:d MMMM yyyy}", ctx, locale: "en_GB") == "8 November 2026.CR3")
        #expect(try name("{date:d MMMM yyyy}", ctx, locale: "el_GR") == "8 Νοεμβρίου 2026.CR3")
        #expect(try name("{date:MMMM}", ctx, locale: "ja_JP") == "11月.CR3")
        #expect(try name("{date:EEEE}", ctx, locale: "de_DE") == "Sonntag.CR3")
    }

    @Test func ing06MissingValuesFallBack() throws {
        // No capture date: the file date is used. No serial: the token is empty
        // and separators around it are not doubled.
        let ctx = context(serial: nil, date: nil)
        #expect(try name("{date}_{serial}_{seq}", ctx) == "19700101_0007.CR3")
        #expect(try name("{serial}", ctx) == "IMG_0042.CR3")
    }

    @Test func ing06IllegalCharactersAreReplaced() throws {
        let ctx = context(job: "Smith: Wedding/Party?*")
        #expect(try name("{job}_{seq}", ctx) == "Smith_ Wedding_Party___0007.CR3")
        #expect(try name("..{seq}..", ctx) == "0007.CR3")
    }

    @Test func ing06UnknownTokensAndBadArgumentsAreRejected() {
        #expect(throws: RenameTemplate.Error.unknownToken("camera")) { try RenameTemplate("{camera}") }
        #expect(throws: RenameTemplate.Error.badArgument("seq", "x")) { try RenameTemplate("{seq:x}") }
        #expect(throws: RenameTemplate.Error.unbalancedBrace) { try RenameTemplate("{date") }
        #expect(throws: RenameTemplate.Error.empty) { try RenameTemplate("  ") }
    }

    @Test func ing06SequenceAndCollisions() throws {
        let template = try RenameTemplate("{job}")
        var names = NameAllocator(existing: ["Smith Wedding.CR3", "smith wedding-2.cr3"])
        let first = names.allocate(
            base: template.baseName(for: context(), locale: Locale(identifier: "en"), timeZone: Self.utc),
            extensions: ["CR3"])
        let second = names.allocate(base: "Smith Wedding", extensions: ["CR3"])
        // Case-insensitive, because exFAT and default APFS are.
        #expect(first == "Smith Wedding-3")
        #expect(second == "Smith Wedding-4")
    }

    @Test func ing07RawJpegPairsShareName() {
        var names = NameAllocator(existing: ["Job_0001.JPG"])
        // The RAW name is free but the JPEG name is not: both move on together.
        let base = names.allocate(base: "Job_0001", extensions: ["CR3", "JPG"])
        #expect(base == "Job_0001-2")
        #expect(names.allocate(base: "Job_0001", extensions: ["CR3"]) == "Job_0001")
    }
}
