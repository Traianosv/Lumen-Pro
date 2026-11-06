// UI state shared by the app shell (playbook 3.1).
import Foundation
import Observation

/// Editing tools shown in the Light group of the tool panel. Values are UI
/// state only until the render pipeline lands (playbook 2.6, 4.1).
public enum LightTool: String, CaseIterable, Identifiable, Sendable {
    case temperature, tint, exposure, contrast, highlights, shadows, whites, blacks

    public var id: String { rawValue }

    public var spec: SliderSpec {
        switch self {
        case .temperature: .temperature
        case .tint: SliderSpec(range: -150...150, defaultValue: 0, step: 1, decimals: 0)
        case .exposure: .exposure
        default: .slider100
        }
    }

    public var title: String {
        switch self {
        case .temperature: L10n.string("tool.temperature", "Temperature")
        case .tint: L10n.string("tool.tint", "Tint")
        case .exposure: L10n.string("tool.exposure", "Exposure")
        case .contrast: L10n.string("tool.contrast", "Contrast")
        case .highlights: L10n.string("tool.highlights", "Highlights")
        case .shadows: L10n.string("tool.shadows", "Shadows")
        case .whites: L10n.string("tool.whites", "Whites")
        case .blacks: L10n.string("tool.blacks", "Blacks")
        }
    }
}

/// Tool groups of the right panel (PRD 7.6).
public enum ToolGroup: String, CaseIterable, Identifiable, Sendable {
    case light, colour, detail, optics, geometry, layers, effects, metadata

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .light: L10n.string("group.light", "Light")
        case .colour: L10n.string("group.colour", "Colour")
        case .detail: L10n.string("group.detail", "Detail")
        case .optics: L10n.string("group.optics", "Optics")
        case .geometry: L10n.string("group.geometry", "Geometry")
        case .layers: L10n.string("group.layers", "Layers")
        case .effects: L10n.string("group.effects", "Effects")
        case .metadata: L10n.string("group.metadata", "Metadata")
        }
    }
}

@MainActor
@Observable
public final class AppModel {
    public var workspace: Workspace = .edit
    public var tone: InterfaceTone = .dark
    /// One tap on the image hides all UI (PRD 7.1).
    public var chromeHidden = false
    public var showShortcuts = false
    public var showLeftRail = false
    public var beforeAfter = false
    public var clipping = false
    public var shortcuts: ShortcutMap
    public var light: [LightTool: PrecisionSliderModel]
    public var expandedGroups: Set<ToolGroup> = [.light]
    /// Bumped to ask the canvas to toggle fit / 100% (Z key).
    public private(set) var zoomToggleRequests = 0

    let shortcutsURL: URL?

    public var palette: Palette { Palette.for(tone) }

    public init(shortcutsURL: URL? = AppModel.defaultShortcutsURL) {
        self.shortcutsURL = shortcutsURL
        shortcuts = shortcutsURL.map(ShortcutMap.load(from:)) ?? .defaults
        light = Dictionary(uniqueKeysWithValues: LightTool.allCases.map { ($0, PrecisionSliderModel(spec: $0.spec)) })
    }

    /// Application Support/Lumen/shortcuts.json.
    public static var defaultShortcutsURL: URL? {
        guard let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
        else { return nil }
        let lumen = dir.appendingPathComponent("Lumen", isDirectory: true)
        try? FileManager.default.createDirectory(at: lumen, withIntermediateDirectories: true)
        return lumen.appendingPathComponent("shortcuts.json")
    }

    public func remap(_ action: ShortcutAction, to combo: KeyCombo, replacing: Bool = false) throws {
        try shortcuts.remap(action, to: combo, replacing: replacing)
        if let shortcutsURL { try shortcuts.save(to: shortcutsURL) }
    }

    /// Runs a shortcut action. Flag, rating, label and navigation actions act
    /// on the current selection once the cull workspace exists (CUL-02, 3.4).
    public func perform(_ action: ShortcutAction) {
        switch action {
        case .library: workspace = .library
        case .cull: workspace = .cull
        case .edit: workspace = .edit
        case .retouch: workspace = .retouch
        case .deliver: workspace = .deliver
        case .toggleUI: chromeHidden.toggle()
        case .showShortcuts: showShortcuts.toggle()
        case .beforeAfter: beforeAfter.toggle()
        case .clipping: clipping.toggle()
        case .zoom100: zoomToggleRequests += 1
        default: break
        }
    }
}
