// RAW+JPEG and dual-slot pairing (playbook 3.3b): ING-07.
import Foundation
import Testing

@testable import LumenIngest

@Suite("Pairing")
struct PairingTests {
    static let t0 = Date(timeIntervalSince1970: 1_794_146_709)

    func file(
        _ name: String, folder: String = "DCIM/100CANON", slot: Int = 1, size: UInt64 = 1000,
        at seconds: Double? = 0
    ) -> IngestCandidate {
        IngestCandidate(
            key: "slot\(slot)/\(folder)/\(name)", folder: folder, fileName: name, size: size,
            captureDate: seconds.map { Self.t0.addingTimeInterval($0) }, slot: slot)
    }

    @Test func ing07RawJpegSameFolderArePaired() {
        let groups = Pairing.group([
            file("IMG_0001.CR3"), file("IMG_0001.JPG", size: 400), file("IMG_0002.CR3", at: 1),
        ])
        #expect(groups.count == 2)
        let pair = groups[0]
        #expect(pair.baseName == "IMG_0001")
        #expect(pair.hasRawAndJpeg)
        #expect(!pair.hasDualSlotDuplicates)
        #expect(!groups[1].hasRawAndJpeg)
    }

    @Test func ing07RawToSlot1JpegToSlot2ArePaired() {
        // Common pro setting: RAW to card 1, JPEG to card 2, same name and time.
        let groups = Pairing.group([
            file("IMG_0001.CR3", slot: 1), file("IMG_0001.JPG", slot: 2, size: 400),
        ])
        #expect(groups.count == 1)
        #expect(groups[0].hasRawAndJpeg)
        #expect(groups[0].slots == [1, 2])
    }

    @Test func ing07DualSlotDuplicatesDetected() {
        // Backup mode: the same RAW on both cards.
        let groups = Pairing.group([
            file("IMG_0001.CR3", slot: 1), file("IMG_0001.CR3", slot: 2),
            file("IMG_0002.CR3", slot: 1, at: 1), file("IMG_0002.CR3", slot: 2, size: 999, at: 1),
        ])
        #expect(groups.count == 2)
        #expect(groups[0].hasDualSlotDuplicates)
        // Different size: not the same file, so not a duplicate (and kept).
        #expect(!groups[1].hasDualSlotDuplicates)
    }

    @Test func ing07SameNameDifferentTimeIsNotAPair() {
        // Folder roll-over or two bodies: same name, different moment.
        let groups = Pairing.group([
            file("IMG_0001.CR3"), file("IMG_0001.JPG", folder: "DCIM/101CANON", at: 3600),
        ])
        #expect(groups.count == 2)
    }

    @Test func ing07WithoutCaptureTimePairsOnlyInTheSameFolderAndSlot() {
        let groups = Pairing.group([
            file("A.NEF", at: nil), file("A.JPG", at: nil), file("A.JPG", slot: 2, at: nil),
        ])
        #expect(groups.count == 2)
        #expect(groups.contains { $0.hasRawAndJpeg && $0.files.count == 2 })
    }

    @Test func ing07UserChoiceDecidesWhatIsCopied() {
        let group = Pairing.group([
            file("IMG_0001.CR3", slot: 1), file("IMG_0001.JPG", slot: 1, size: 400),
            file("IMG_0001.CR3", slot: 2), file("IMG_0001.JPG", slot: 2, size: 400),
        ])[0]
        func names(_ formats: FormatChoice, _ slots: SlotChoice) -> [String] {
            group.selected(formats: formats, slots: slots).map { "\($0.slot):\($0.fileName)" }.sorted()
        }
        #expect(names(.all, .all).count == 4)
        #expect(names(.rawOnly, .prefer(1)) == ["1:IMG_0001.CR3"])
        #expect(names(.jpegOnly, .prefer(2)) == ["2:IMG_0001.JPG"])
        #expect(names(.all, .prefer(2)) == ["2:IMG_0001.CR3", "2:IMG_0001.JPG"])
    }

    @Test func ing07PreferredSlotFallsBackWhenAFileIsOnlyOnTheOtherCard() {
        let group = Pairing.group([
            file("IMG_0001.CR3", slot: 1), file("IMG_0001.JPG", slot: 2, size: 400),
        ])[0]
        let picked = group.selected(formats: .all, slots: .prefer(1)).map(\.fileName).sorted()
        #expect(picked == ["IMG_0001.CR3", "IMG_0001.JPG"])
    }
}
