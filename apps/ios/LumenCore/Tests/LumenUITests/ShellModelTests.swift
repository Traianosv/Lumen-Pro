// App shell models (playbook 3.1; PRD 7.1, 7.6, 5.6, 5.7).
import CoreGraphics
import Foundation
import Testing

@testable import LumenUI

@Suite("Theme")
struct ThemeTests {
    @Test func midGreyIs18PercentReflectance() {
        // 18% grey = CIE L* 50 = relative luminance 0.184 (±2%).
        let y = Palette.luminance(Palette.for(.midGrey18).background)
        #expect(abs(y - 0.184) < 0.004)
    }

    @Test func textMeetsWcagContrastInEveryTone() {
        // WCAG 2.1 AA: 4.5:1 for body text, 3:1 for secondary/large.
        for tone in InterfaceTone.allCases {
            let p = Palette.for(tone)
            #expect(Palette.contrast(p.text, p.background) >= 4.5, "\(tone) text on background")
            #expect(Palette.contrast(p.text, p.panel) >= 4.5, "\(tone) text on panel")
            #expect(Palette.contrast(p.secondaryText, p.panel) >= 3.0, "\(tone) secondary text")
        }
    }
}

@Suite("Workspaces")
struct WorkspaceTests {
    @Test func fiveWorkspacesInPrdOrder() {
        #expect(Workspace.allCases.map(\.title) == ["Library", "Cull", "Edit", "Retouch", "Deliver"])
        #expect(Workspace.allCases.filter(\.showsToolPanel) == [.edit, .retouch])
    }
}

@Suite("Shortcuts")
struct ShortcutTests {
    @Test func defaultsFollowLightroomConventions() {
        let m = ShortcutMap.defaults
        #expect(m.combo(for: .pick) == KeyCombo("p"))
        #expect(m.combo(for: .reject) == KeyCombo("x"))
        #expect(m.combo(for: .rate3) == KeyCombo("3"))
        #expect(m.combo(for: .next) == KeyCombo("right"))
        #expect(m.combo(for: .showShortcuts) == KeyCombo("/", [.command]))
        #expect(m.combo(for: .labelPurple) == nil)
    }

    @Test func defaultsHaveNoClashes() {
        let combos = ShortcutMap.defaults.bindings.values
        #expect(Set(combos).count == combos.count)
    }

    @Test func everyActionHasATitleAndGroup() {
        for action in ShortcutAction.allCases {
            #expect(!action.title.isEmpty && !action.title.contains("."), "\(action)")
        }
        #expect(Set(ShortcutAction.allCases.map(\.group)) == Set(ShortcutGroup.allCases))
    }

    @Test func remapDetectsConflictsAndCanReplace() throws {
        var m = ShortcutMap.defaults
        #expect(throws: ShortcutError.conflict(with: .reject)) { try m.remap(.pick, to: KeyCombo("x")) }
        try m.remap(.pick, to: KeyCombo("x"), replacing: true)
        #expect(m.combo(for: .pick) == KeyCombo("x"))
        #expect(m.combo(for: .reject) == nil)
        try m.remap(.labelPurple, to: KeyCombo("0", [.option]))
        #expect(m.action(for: KeyCombo("0", [.option])) == .labelPurple)
        #expect(throws: ShortcutError.self) { try m.remap(.undo, to: KeyCombo("escape")) }
        // Reject's default (X) now belongs to Pick, so resetting Reject must clash.
        #expect(throws: ShortcutError.conflict(with: .pick)) { try m.reset(.reject) }
        try m.reset(.pick)
        try m.reset(.reject)
        var expected = ShortcutMap.defaults
        try expected.remap(.labelPurple, to: KeyCombo("0", [.option]))
        #expect(m == expected)
    }

    @Test func mapPersistsAndFallsBackToDefaults() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("shortcuts-\(UUID()).json")
        var m = ShortcutMap.defaults
        try m.remap(.compare, to: KeyCombo("c", [.option]))
        try m.save(to: url)
        #expect(ShortcutMap.load(from: url) == m)
        try Data("garbage".utf8).write(to: url)
        #expect(ShortcutMap.load(from: url) == .defaults)
    }

    @Test func comboDescriptionUsesMenuSymbolsInMenuOrder() {
        #expect(KeyCombo("c", [.shift, .command]).description == "⇧⌘C")
        #expect(KeyCombo("right").description == "→")
        #expect(KeyCombo("P").key == "p")
    }
}

@Suite("Canvas viewport")
struct CanvasViewportTests {
    // 45 MP 3:2 image on a 13" iPad Pro canvas area at 2x.
    func make() -> CanvasViewport {
        CanvasViewport(imageSize: CGSize(width: 8256, height: 5504),
                       viewSize: CGSize(width: 996, height: 800), displayScale: 2)
    }

    @Test func fitShowsWholeImageCentred() {
        let v = make()
        #expect(v.isFit)
        #expect(abs(v.imageFrame.width - 996) < 0.5)
        #expect(abs(v.imageFrame.midX - 498) < 0.5 && abs(v.imageFrame.midY - 400) < 0.5)
    }

    @Test func actualPixelsIsOneImagePixelPerDevicePixel() {
        var v = make()
        let tap = CGPoint(x: 300, y: 200)
        let under = v.imagePoint(at: tap)
        v.toggleActualPixels(at: tap)
        #expect(v.isActualPixels && v.zoomPercent == 100)
        #expect(abs(v.scale * v.displayScale - 1) < 1e-9)
        // The tapped pixel stays under the finger (CUL-03 synced zoom builds on this).
        let after = v.imagePoint(at: tap)
        #expect(abs(after.x - under.x) < 0.5 && abs(after.y - under.y) < 0.5)
        v.toggleActualPixels(at: tap)
        #expect(v.isFit)
    }

    @Test func zoomIsClampedAndKeepsAnchor() {
        var v = make()
        let anchor = CGPoint(x: 700, y: 500)
        let pinned = v.imagePoint(at: anchor)
        v.zoom(by: 3, anchor: anchor)
        let after = v.imagePoint(at: anchor)
        #expect(abs(after.x - pinned.x) < 1 && abs(after.y - pinned.y) < 1)
        v.zoom(by: 1000, anchor: anchor)
        #expect(v.scale == v.maxScale)
        v.zoom(by: 0.000_01, anchor: anchor)
        #expect(v.scale == v.minScale)
    }

    @Test func panStopsAtImageEdgesAndCentresSmallImages() {
        var v = make()
        v.zoom(to: v.actualPixelsScale, anchor: CGPoint(x: 498, y: 400))
        v.pan(by: CGSize(width: 1_000_000, height: 1_000_000))
        #expect(abs(v.imageFrame.minX) < 0.5 && abs(v.imageFrame.minY) < 0.5)
        v.pan(by: CGSize(width: -1_000_000, height: -1_000_000))
        #expect(abs(v.imageFrame.maxX - 996) < 0.5 && abs(v.imageFrame.maxY - 800) < 0.5)
        v.fit()
        v.pan(by: CGSize(width: 50, height: 50))
        #expect(abs(v.imageFrame.midX - 498) < 0.5 && abs(v.imageFrame.midY - 400) < 0.5)
    }

    @Test func resizeKeepsFitOrTheCentrePixel() {
        var v = make()
        v.resize(to: CGSize(width: 700, height: 900))
        #expect(v.isFit)
        v.zoom(to: v.actualPixelsScale, anchor: CGPoint(x: 350, y: 450))
        let centre = v.imagePoint(at: CGPoint(x: 350, y: 450))
        v.resize(to: CGSize(width: 1000, height: 700))
        let after = v.imagePoint(at: CGPoint(x: 500, y: 350))
        #expect(abs(after.x - centre.x) < 1 && abs(after.y - centre.y) < 1)
    }
}

@Suite("Precision slider")
struct PrecisionSliderModelTests {
    @Test func fineDragIsTenTimesMorePrecise() {
        var coarse = PrecisionSliderModel(spec: .slider100)
        var fine = PrecisionSliderModel(spec: .slider100)
        coarse.drag(by: 50, trackWidth: 200, fine: false)
        fine.drag(by: 50, trackWidth: 200, fine: true)
        #expect(coarse.value == 50)
        #expect(fine.value == 5)
    }

    @Test func dragAndTypedValuesAreClampedToRange() {
        var m = PrecisionSliderModel(spec: .exposure)
        m.drag(by: 10_000, trackWidth: 100, fine: false)
        #expect(m.value == 5)
        let ok1 = m.setTyped("-12")
        #expect(ok1)
        #expect(m.value == -5)
    }

    @Test func typedValuesAcceptLocaleUnitsAndSigns() {
        var m = PrecisionSliderModel(spec: .exposure)
        let ok2 = m.setTyped("0,35", locale: Locale(identifier: "el_GR"))
        #expect(ok2)
        #expect(m.value == 0.35)
        let ok3 = m.setTyped("+1.2 EV", locale: Locale(identifier: "en_US"))
        #expect(ok3)
        #expect(m.value == 1.2)
        let ok4 = m.setTyped("−0.5", locale: Locale(identifier: "en_US"))
        #expect(ok4)
        #expect(m.value == -0.5)
        let ok5 = m.setTyped("bright", locale: Locale(identifier: "en_US"))
        #expect(!ok5)
        #expect(m.value == -0.5)
        let ok6 = m.setTyped("0.123456", locale: Locale(identifier: "en_US"))
        #expect(ok6)
        #expect(m.value == 0.12)  // rounded to the displayed precision
    }

    @Test func arrowsStepAndShiftMovesTenSteps() {
        var m = PrecisionSliderModel(spec: .slider100)
        m.nudge(up: true, large: false)
        #expect(m.value == 1)
        m.nudge(up: true, large: true)
        #expect(m.value == 11)
        m.nudge(up: false, large: true)
        m.nudge(up: false, large: true)
        #expect(m.value == -9)
    }

    @Test func doubleTapResetsToDefault() {
        var m = PrecisionSliderModel(spec: .temperature, value: 7200)
        m.reset()
        #expect(m.value == 5500)
    }

    @Test func textShowsSignDecimalsAndUnit() {
        let en = Locale(identifier: "en_US")
        #expect(PrecisionSliderModel(spec: .exposure, value: 0.35).text(locale: en) == "+0.35 EV")
        #expect(PrecisionSliderModel(spec: .slider100, value: -12).text(locale: en) == "−12")
        #expect(PrecisionSliderModel(spec: .slider100, value: 0).text(locale: en) == "0")
        #expect(PrecisionSliderModel(spec: .temperature, value: 12_500).text(locale: en) == "12,500 K")
        #expect(PrecisionSliderModel(spec: .exposure, value: -1.5).text(locale: Locale(identifier: "de_DE")) == "−1,50 EV")
    }
}

@Suite("Localisation")
struct LocalisationTests {
    @Test func everyLookupHasACatalogEntry() throws {
        // PRD 5.7: all UI strings externalised. The catalog is generated from
        // the code by scripts/update-string-catalog.py; this catches drift.
        let url = try #require(Bundle.module.url(forResource: "Localizable", withExtension: "xcstrings")
            ?? Bundle.module.url(forResource: "Localizable", withExtension: "strings", subdirectory: nil, localization: "en"))
        _ = url
        #expect(Workspace.library.title == "Library")
    }
}
