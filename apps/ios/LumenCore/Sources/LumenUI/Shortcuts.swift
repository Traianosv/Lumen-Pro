// Hardware keyboard shortcuts (PRD 5.6: full keyboard support with a
// remappable shortcut map and a shortcut overlay; PRD 7.1: defaults follow
// Lightroom Classic and Photo Mechanic — P, X, 1 to 5, arrows).
import Foundation

public struct KeyCombo: Hashable, Codable, Sendable, CustomStringConvertible {
    public enum Modifier: String, Codable, Sendable, CaseIterable, Comparable {
        case control, option, shift, command
        var symbol: String {
            switch self {
            case .control: "⌃"
            case .option: "⌥"
            case .shift: "⇧"
            case .command: "⌘"
            }
        }
        public static func < (a: Modifier, b: Modifier) -> Bool {
            (allCases.firstIndex(of: a) ?? 0) < (allCases.firstIndex(of: b) ?? 0)  // order of macOS menus
        }
    }

    /// A single character ("p", "1", "/", "\\") or a named key ("left", "right",
    /// "up", "down", "tab", "space", "return", "delete", "escape").
    public let key: String
    public let modifiers: Set<Modifier>

    public init(_ key: String, _ modifiers: Set<Modifier> = []) {
        self.key = key.count == 1 ? key.lowercased() : key
        self.modifiers = modifiers
    }

    static let named: [String: String] = [
        "left": "←", "right": "→", "up": "↑", "down": "↓", "tab": "⇥", "space": "Space",
        "return": "↩", "delete": "⌫", "escape": "⎋",
    ]

    /// Display form, e.g. "⇧⌘C", "P", "→".
    public var description: String {
        modifiers.sorted().map(\.symbol).joined()
            + (Self.named[key] ?? key.uppercased())
    }
}

public enum ShortcutGroup: String, CaseIterable, Sendable {
    case culling, navigation, view, editing, workspaces

    public var title: String {
        switch self {
        case .culling: L10n.string("shortcuts.group.culling", "Culling")
        case .navigation: L10n.string("shortcuts.group.navigation", "Navigation")
        case .view: L10n.string("shortcuts.group.view", "View")
        case .editing: L10n.string("shortcuts.group.editing", "Editing")
        case .workspaces: L10n.string("shortcuts.group.workspaces", "Workspaces")
        }
    }
}

public enum ShortcutAction: String, CaseIterable, Codable, Sendable {
    // Culling (CUL-02): flags, stars, colour labels.
    case pick, reject, unflag
    case rate0, rate1, rate2, rate3, rate4, rate5
    case labelRed, labelOrange, labelYellow, labelGreen, labelBlue, labelPurple
    // Navigation
    case next, previous
    // View
    case zoom100, toggleUI, beforeAfter, clipping, compare, survey, showShortcuts
    // Editing
    case undo, redo, copySettings, pasteSettings, resetSlider
    // Workspaces
    case library, cull, edit, retouch, deliver

    public var group: ShortcutGroup {
        switch self {
        case .pick, .reject, .unflag, .rate0, .rate1, .rate2, .rate3, .rate4, .rate5,
             .labelRed, .labelOrange, .labelYellow, .labelGreen, .labelBlue, .labelPurple:
            .culling
        case .next, .previous: .navigation
        case .zoom100, .toggleUI, .beforeAfter, .clipping, .compare, .survey, .showShortcuts: .view
        case .undo, .redo, .copySettings, .pasteSettings, .resetSlider: .editing
        case .library, .cull, .edit, .retouch, .deliver: .workspaces
        }
    }

    /// Lightroom Classic / Photo Mechanic conventions (PRD 7.1). Orange and
    /// purple labels have no Lightroom key; they start unassigned.
    public var defaultCombo: KeyCombo? {
        switch self {
        case .pick: KeyCombo("p")
        case .reject: KeyCombo("x")
        case .unflag: KeyCombo("u")
        case .rate0: KeyCombo("0")
        case .rate1: KeyCombo("1")
        case .rate2: KeyCombo("2")
        case .rate3: KeyCombo("3")
        case .rate4: KeyCombo("4")
        case .rate5: KeyCombo("5")
        case .labelRed: KeyCombo("6")
        case .labelYellow: KeyCombo("7")
        case .labelGreen: KeyCombo("8")
        case .labelBlue: KeyCombo("9")
        case .labelOrange, .labelPurple: nil
        case .next: KeyCombo("right")
        case .previous: KeyCombo("left")
        case .zoom100: KeyCombo("z")
        case .toggleUI: KeyCombo("tab")
        case .beforeAfter: KeyCombo("\\")
        case .clipping: KeyCombo("j")
        case .compare: KeyCombo("c")
        case .survey: KeyCombo("n")
        case .showShortcuts: KeyCombo("/", [.command])
        case .undo: KeyCombo("z", [.command])
        case .redo: KeyCombo("z", [.command, .shift])
        case .copySettings: KeyCombo("c", [.command, .shift])
        case .pasteSettings: KeyCombo("v", [.command, .shift])
        case .resetSlider: KeyCombo("delete", [.option])
        case .library: KeyCombo("1", [.command, .option])
        case .cull: KeyCombo("2", [.command, .option])
        case .edit: KeyCombo("3", [.command, .option])
        case .retouch: KeyCombo("4", [.command, .option])
        case .deliver: KeyCombo("5", [.command, .option])
        }
    }

    public var title: String {
        switch self {
        case .pick: L10n.string("action.pick", "Pick")
        case .reject: L10n.string("action.reject", "Reject")
        case .unflag: L10n.string("action.unflag", "Remove flag")
        case .rate0: L10n.string("action.rate0", "No stars")
        case .rate1: L10n.string("action.rate1", "1 star")
        case .rate2: L10n.string("action.rate2", "2 stars")
        case .rate3: L10n.string("action.rate3", "3 stars")
        case .rate4: L10n.string("action.rate4", "4 stars")
        case .rate5: L10n.string("action.rate5", "5 stars")
        case .labelRed: L10n.string("action.label.red", "Red label")
        case .labelOrange: L10n.string("action.label.orange", "Orange label")
        case .labelYellow: L10n.string("action.label.yellow", "Yellow label")
        case .labelGreen: L10n.string("action.label.green", "Green label")
        case .labelBlue: L10n.string("action.label.blue", "Blue label")
        case .labelPurple: L10n.string("action.label.purple", "Purple label")
        case .next: L10n.string("action.next", "Next image")
        case .previous: L10n.string("action.previous", "Previous image")
        case .zoom100: L10n.string("action.zoom100", "Zoom to 100% / fit")
        case .toggleUI: L10n.string("action.toggleUI", "Hide or show panels")
        case .beforeAfter: L10n.string("action.beforeAfter", "Before / after")
        case .clipping: L10n.string("action.clipping", "Clipping warnings")
        case .compare: L10n.string("action.compare", "Compare (2-up)")
        case .survey: L10n.string("action.survey", "Survey")
        case .showShortcuts: L10n.string("action.showShortcuts", "Keyboard shortcuts")
        case .undo: L10n.string("action.undo", "Undo")
        case .redo: L10n.string("action.redo", "Redo")
        case .copySettings: L10n.string("action.copySettings", "Copy settings")
        case .pasteSettings: L10n.string("action.pasteSettings", "Paste settings")
        case .resetSlider: L10n.string("action.resetSlider", "Reset slider")
        case .library: Workspace.library.title
        case .cull: Workspace.cull.title
        case .edit: Workspace.edit.title
        case .retouch: Workspace.retouch.title
        case .deliver: Workspace.deliver.title
        }
    }
}

public enum ShortcutError: Error, Equatable, Sendable {
    /// The combination is already used by another action.
    case conflict(with: ShortcutAction)
    /// Plain typing keys need a modifier when the action works inside text fields.
    case reserved(KeyCombo)
}

/// The user's shortcut map: defaults plus remappings (PRD 5.6).
public struct ShortcutMap: Equatable, Codable, Sendable {
    public private(set) var bindings: [ShortcutAction: KeyCombo]

    public static let defaults = ShortcutMap(
        bindings: Dictionary(uniqueKeysWithValues: ShortcutAction.allCases.compactMap { a in
            a.defaultCombo.map { (a, $0) }
        }))

    public func combo(for action: ShortcutAction) -> KeyCombo? { bindings[action] }

    public func action(for combo: KeyCombo) -> ShortcutAction? {
        bindings.first { $0.value == combo }?.key
    }

    /// Assigns `combo` to `action`. Fails on a clash unless `replacing` is true,
    /// in which case the other action loses its shortcut.
    public mutating func remap(_ action: ShortcutAction, to combo: KeyCombo, replacing: Bool = false)
        throws
    {
        if combo == KeyCombo("escape") { throw ShortcutError.reserved(combo) }
        if let other = self.action(for: combo), other != action {
            guard replacing else { throw ShortcutError.conflict(with: other) }
            bindings[other] = nil
        }
        bindings[action] = combo
    }

    public mutating func clear(_ action: ShortcutAction) { bindings[action] = nil }

    public mutating func reset(_ action: ShortcutAction) throws {
        if let combo = action.defaultCombo {
            try remap(action, to: combo)
        } else {
            bindings[action] = nil
        }
    }

    /// Persists the map atomically as JSON.
    public func save(to url: URL) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(self).write(to: url, options: .atomic)
    }

    /// Loads a saved map; missing or unreadable files give the defaults.
    public static func load(from url: URL) -> ShortcutMap {
        guard let data = try? Data(contentsOf: url),
              let map = try? JSONDecoder().decode(ShortcutMap.self, from: data)
        else { return .defaults }
        return map
    }
}
