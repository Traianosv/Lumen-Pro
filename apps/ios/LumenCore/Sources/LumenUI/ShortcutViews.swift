// Shortcut overlay and menu commands (PRD 5.6). On iPadOS, holding ⌘ shows
// the system's keyboard-shortcut overlay for everything registered here; the
// in-app overlay (⌘/) also lists remapped and unassigned actions.
//
// keyboardShortcut(_:modifiers:): https://developer.apple.com/documentation/swiftui/view/keyboardshortcut(_:modifiers:)
// CommandMenu: https://developer.apple.com/documentation/swiftui/commandmenu
import SwiftUI

extension KeyCombo {
    var keyEquivalent: KeyEquivalent? {
        switch key {
        case "left": .leftArrow
        case "right": .rightArrow
        case "up": .upArrow
        case "down": .downArrow
        case "tab": .tab
        case "space": .space
        case "return": .return
        case "delete": .delete
        case "escape": .escape
        default: key.count == 1 ? KeyEquivalent(Character(key)) : nil
        }
    }

    var eventModifiers: EventModifiers {
        var m: EventModifiers = []
        if modifiers.contains(.command) { m.insert(.command) }
        if modifiers.contains(.shift) { m.insert(.shift) }
        if modifiers.contains(.option) { m.insert(.option) }
        if modifiers.contains(.control) { m.insert(.control) }
        return m
    }
}

/// Menu commands for every bound shortcut, grouped as in the overlay.
public struct ShortcutCommands: Commands {
    let model: AppModel

    public init(model: AppModel) { self.model = model }

    public var body: some Commands {
        CommandMenu(ShortcutGroup.culling.title) { buttons(.culling) }
        CommandMenu(ShortcutGroup.navigation.title) { buttons(.navigation) }
        CommandMenu(ShortcutGroup.view.title) { buttons(.view) }
        CommandMenu(ShortcutGroup.editing.title) { buttons(.editing) }
        CommandMenu(ShortcutGroup.workspaces.title) { buttons(.workspaces) }
    }

    @ViewBuilder
    func buttons(_ group: ShortcutGroup) -> some View {
        ForEach(ShortcutAction.allCases.filter { $0.group == group }, id: \.self) { action in
            if let combo = model.shortcuts.combo(for: action), let key = combo.keyEquivalent {
                Button(action.title) { model.perform(action) }
                    .keyboardShortcut(key, modifiers: combo.eventModifiers)
            } else {
                Button(action.title) { model.perform(action) }
            }
        }
    }
}

/// In-app list of every action and its current key (PRD 5.6 shortcut overlay).
public struct ShortcutOverlay: View {
    let map: ShortcutMap
    let palette: Palette
    let onClose: () -> Void
    @Environment(\.canvasSnapshotMode) private var snapshotMode

    public init(map: ShortcutMap, palette: Palette, onClose: @escaping () -> Void) {
        self.map = map
        self.palette = palette
        self.onClose = onClose
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text(L10n.string("shortcuts.title", "Keyboard shortcuts")).font(.title2.weight(.semibold))
                Spacer()
                Button(action: onClose) { Image(systemName: "xmark.circle.fill").imageScale(.large) }
                    .buttonStyle(.plain)
                    .keyboardShortcut(.escape, modifiers: [])
                    .accessibilityLabel(L10n.string("common.close", "Close"))
                    .accessibilityIdentifier("shortcuts.close")
            }
            // ImageRenderer (dev snapshots) cannot draw ScrollView contents.
            if snapshotMode { grid } else { ScrollView { grid } }
        }
        .foregroundStyle(palette.textColor)
        .padding(24)
        .frame(maxWidth: 900, maxHeight: 640, alignment: .top)
        .background(palette.panelColor, in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(palette.separatorColor))
        .padding(24)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("shortcuts.overlay")
        .accessibilityAddTraits(.isModal)
    }

    /// Three columns: culling | navigation + view | editing + workspaces.
    static let columns: [[ShortcutGroup]] = [[.culling], [.navigation, .view], [.editing, .workspaces]]

    private var grid: some View {
        HStack(alignment: .top, spacing: 32) {
            ForEach(Self.columns.indices, id: \.self) { i in
                VStack(alignment: .leading, spacing: 20) {
                    ForEach(Self.columns[i], id: \.self) { group in section(group) }
                }
                .frame(maxWidth: .infinity, alignment: .topLeading)
            }
        }
    }

    private func section(_ group: ShortcutGroup) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(group.title).font(.headline)
            ForEach(ShortcutAction.allCases.filter { $0.group == group }, id: \.self) { action in
                HStack {
                    Text(action.title)
                    Spacer()
                    Text(map.combo(for: action)?.description ?? "—")
                        .monospaced()
                        .foregroundStyle(palette.secondaryTextColor)
                }
                .font(.callout)
                .accessibilityElement(children: .combine)
            }
        }
    }
}
