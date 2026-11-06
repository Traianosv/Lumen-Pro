// The five workspaces on one tab bar (PRD 7: Library, Cull, Edit, Retouch, Deliver).

public enum Workspace: String, CaseIterable, Identifiable, Sendable {
    case library, cull, edit, retouch, deliver

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .library: L10n.string("workspace.library", "Library")
        case .cull: L10n.string("workspace.cull", "Cull")
        case .edit: L10n.string("workspace.edit", "Edit")
        case .retouch: L10n.string("workspace.retouch", "Retouch")
        case .deliver: L10n.string("workspace.deliver", "Deliver")
        }
    }

    /// SF Symbol name.
    public var symbol: String {
        switch self {
        case .library: "square.grid.3x3"
        case .cull: "rectangle.stack"
        case .edit: "slider.horizontal.3"
        case .retouch: "wand.and.rays"
        case .deliver: "paperplane"
        }
    }

    /// Whether the workspace shows the editing tool panel (PRD 7.6).
    public var showsToolPanel: Bool { self == .edit || self == .retouch }
}
