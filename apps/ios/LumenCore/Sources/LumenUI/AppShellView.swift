// App shell (playbook 3.1, PRD 7 and 7.6): one tab bar with five workspaces,
// a full-bleed image, a collapsible 380 pt tool panel on iPad (a bottom sheet
// at most 30% high on iPhone), top bar, filmstrip and optional left rail.
//
// presentationDetents: https://developer.apple.com/documentation/swiftui/view/presentationdetents(_:)
// presentationBackgroundInteraction: https://developer.apple.com/documentation/swiftui/view/presentationbackgroundinteraction(_:)
import SwiftUI

public struct AppShellView: View {
    @Bindable var model: AppModel
    let image: CanvasImage

    #if os(iOS)
        @Environment(\.horizontalSizeClass) private var sizeClass
        private var compact: Bool { sizeClass == .compact }
    #else
        private let compact = false
    #endif

    /// PRD 7.6: right panel 380 pt.
    public static let panelWidth: CGFloat = 380

    public init(model: AppModel, image: CanvasImage = .testChart) {
        self.model = model
        self.image = image
    }

    private var p: Palette { model.palette }

    public var body: some View {
        ZStack {
            p.backgroundColor.ignoresSafeArea()
            VStack(spacing: 0) {
                if !model.chromeHidden { TopBar(model: model) }
                HStack(spacing: 0) {
                    if model.showLeftRail && !model.chromeHidden && !compact { LeftRail(palette: p) }
                    workspaceContent
                    if showsSidePanel { ToolPanel(model: model).frame(width: Self.panelWidth) }
                }
                if !model.chromeHidden && model.workspace != .library && model.workspace != .deliver {
                    Filmstrip(palette: p)
                }
                if !model.chromeHidden { WorkspaceTabBar(model: model) }
            }
            if model.showShortcuts {
                Color.black.opacity(0.35).ignoresSafeArea()
                    .onTapGesture { model.showShortcuts = false }
                ShortcutOverlay(map: model.shortcuts, palette: p) { model.showShortcuts = false }
            }
        }
        .foregroundStyle(p.textColor)
        .preferredColorScheme(model.tone == .dark ? .dark : .light)
        #if os(iOS)
            .sheet(isPresented: compactSheetBinding) {
                ToolPanel(model: model)
                    // PRD 7.1: controls never cover more than 30% of the canvas.
                    .presentationDetents([.fraction(0.3)])
                    .presentationBackgroundInteraction(.enabled)
                    .presentationDragIndicator(.visible)
            }
        #endif
    }

    private var showsSidePanel: Bool {
        model.workspace.showsToolPanel && !model.chromeHidden && !compact
    }

    #if os(iOS)
        private var compactSheetBinding: Binding<Bool> {
            Binding(
                get: { compact && model.workspace.showsToolPanel && !model.chromeHidden },
                set: { shown in if !shown { model.chromeHidden = true } })
        }
    #endif

    @ViewBuilder private var workspaceContent: some View {
        switch model.workspace {
        case .library:
            VStack {
                EmptyState(symbol: "photo.on.rectangle.angled",
                           title: L10n.string("library.empty.title", "No photos yet"),
                           detail: L10n.string("library.empty.detail", "Import a card or add a folder to start a job."),
                           palette: p)
                // Engine version through the C ABI (playbook 1.1 check).
                Text(EngineStatus.current().versionLine)
                    .font(.caption.monospaced())
                    .foregroundStyle(p.secondaryTextColor)
                    .padding(.bottom, 12)
                    .accessibilityIdentifier("engineVersion")
            }
        case .deliver:
            EmptyState(symbol: "paperplane",
                       title: L10n.string("deliver.empty.title", "Nothing to deliver yet"),
                       detail: L10n.string("deliver.empty.detail", "Pick images, then choose an export preset or FTP destination."),
                       palette: p)
        case .cull, .edit, .retouch:
            CanvasView(image: image, palette: p, zoomToggleRequests: model.zoomToggleRequests) {
                model.chromeHidden.toggle()
            }
        }
    }
}

// MARK: - Bars and panels

struct TopBar: View {
    @Bindable var model: AppModel

    var body: some View {
        let p = model.palette
        HStack(spacing: 14) {
            Text(L10n.string("topbar.job.none", "No job"))
                .font(.headline)
                .accessibilityIdentifier("topbar.job")
            Spacer()
            barButton("arrow.uturn.backward", L10n.string("action.undo", "Undo"), "topbar.undo") {}
            barButton("arrow.uturn.forward", L10n.string("action.redo", "Redo"), "topbar.redo") {}
            barButton("clock.arrow.circlepath", L10n.string("topbar.history", "History"), "topbar.history") {}
            barToggle("rectangle.split.2x1", L10n.string("action.beforeAfter", "Before / after"), "topbar.beforeAfter", $model.beforeAfter)
            barToggle("exclamationmark.triangle", L10n.string("action.clipping", "Clipping warnings"), "topbar.clipping", $model.clipping)
            barToggle("sidebar.left", L10n.string("topbar.leftRail", "Histogram and presets"), "topbar.leftRail", $model.showLeftRail)
            Menu {
                Picker(L10n.string("topbar.tone", "Interface tone"), selection: $model.tone) {
                    ForEach(InterfaceTone.allCases, id: \.self) { tone in
                        Text(L10n.string(tone.titleKey.key, tone.titleKey.english)).tag(tone)
                    }
                }
            } label: {
                Image(systemName: "circle.lefthalf.filled")
            }
            .accessibilityLabel(L10n.string("topbar.tone", "Interface tone"))
            .accessibilityIdentifier("topbar.tone")
            barButton("keyboard", L10n.string("action.showShortcuts", "Keyboard shortcuts"), "topbar.shortcuts") {
                model.showShortcuts = true
            }
            barButton("square.and.arrow.up", L10n.string("topbar.export", "Export"), "topbar.export") {}
        }
        .padding(.horizontal, 16)
        .frame(height: 48)
        .background(p.panelColor)
        .overlay(alignment: .bottom) { p.separatorColor.frame(height: 1) }
    }

    func barButton(_ symbol: String, _ label: String, _ id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { Image(systemName: symbol).frame(minWidth: 28, minHeight: 28) }
            .buttonStyle(.plain)
            .accessibilityLabel(label)
            .accessibilityIdentifier(id)
    }

    func barToggle(_ symbol: String, _ label: String, _ id: String, _ on: Binding<Bool>) -> some View {
        Button { on.wrappedValue.toggle() } label: {
            Image(systemName: symbol)
                .frame(minWidth: 28, minHeight: 28)
                .background(on.wrappedValue ? model.palette.controlColor : .clear, in: RoundedRectangle(cornerRadius: 6))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityAddTraits(on.wrappedValue ? .isSelected : [])
        .accessibilityIdentifier(id)
    }
}

struct WorkspaceTabBar: View {
    @Bindable var model: AppModel

    var body: some View {
        let p = model.palette
        HStack(spacing: 0) {
            ForEach(Workspace.allCases) { ws in
                Button { model.workspace = ws } label: {
                    VStack(spacing: 3) {
                        Image(systemName: ws.symbol).font(.system(size: 18))
                        Text(ws.title).font(.caption)
                    }
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .foregroundStyle(model.workspace == ws ? p.textColor : p.secondaryTextColor)
                    .background(model.workspace == ws ? p.controlColor : .clear)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(ws.title)
                .accessibilityAddTraits(model.workspace == ws ? [.isSelected, .isButton] : .isButton)
                .accessibilityIdentifier("tab.\(ws.rawValue)")
            }
        }
        .background(p.panelColor)
        .overlay(alignment: .top) { p.separatorColor.frame(height: 1) }
    }
}

struct ToolPanel: View {
    @Bindable var model: AppModel

    @Environment(\.canvasSnapshotMode) private var snapshotMode

    var body: some View {
        let p = model.palette
        // ImageRenderer (dev snapshots) cannot draw ScrollView contents.
        Group {
            if snapshotMode { groups } else { ScrollView { groups } }
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .background(p.panelColor)
        .overlay(alignment: .leading) { p.separatorColor.frame(width: 1) }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("panel")
    }

    private var groups: some View {
        let p = model.palette
        return VStack(alignment: .leading, spacing: 0) {
                ForEach(ToolGroup.allCases) { group in
                    DisclosureGroup(isExpanded: expanded(group)) {
                        groupContent(group).padding(.top, 6)
                    } label: {
                        Text(group.title).font(.headline).foregroundStyle(p.textColor)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    // A plain container would stamp its identifier onto every child.
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier("panel.group.\(group.rawValue)")
                    p.separatorColor.frame(height: 1)
                }
        }
    }

    func expanded(_ group: ToolGroup) -> Binding<Bool> {
        Binding(
            get: { model.expandedGroups.contains(group) },
            set: { open in
                if open { model.expandedGroups.insert(group) } else { model.expandedGroups.remove(group) }
            })
    }

    @ViewBuilder
    func groupContent(_ group: ToolGroup) -> some View {
        if group == .light {
            ForEach(LightTool.allCases) { tool in
                PrecisionSlider(title: tool.title, identifier: tool.rawValue,
                                model: sliderBinding(tool), palette: model.palette)
            }
        } else {
            Text(L10n.string("panel.pending", "These tools arrive with the edit workspace."))
                .font(.callout)
                .foregroundStyle(model.palette.secondaryTextColor)
        }
    }

    func sliderBinding(_ tool: LightTool) -> Binding<PrecisionSliderModel> {
        Binding(
            get: { model.light[tool] ?? PrecisionSliderModel(spec: tool.spec) },
            set: { model.light[tool] = $0 })
    }
}

struct Filmstrip: View {
    let palette: Palette

    var body: some View {
        HStack {
            Text(L10n.string("filmstrip.empty", "No images in this job"))
                .font(.callout)
                .foregroundStyle(palette.secondaryTextColor)
            Spacer()
        }
        .padding(.horizontal, 16)
        .frame(height: 64)
        .background(palette.panelColor)
        .overlay(alignment: .top) { palette.separatorColor.frame(height: 1) }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("filmstrip")
    }
}

struct LeftRail: View {
    let palette: Palette

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L10n.string("rail.histogram", "Histogram")).font(.headline)
            RoundedRectangle(cornerRadius: 6).fill(palette.controlColor).frame(height: 90)
                .accessibilityLabel(L10n.string("rail.histogram", "Histogram"))
            Text(L10n.string("rail.presets", "Presets")).font(.headline)
            Text(L10n.string("rail.snapshots", "Snapshots")).font(.headline)
            Spacer()
        }
        .padding(16)
        .frame(width: 240)
        .background(palette.panelColor)
        .overlay(alignment: .trailing) { palette.separatorColor.frame(width: 1) }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("leftRail")
    }
}

struct EmptyState: View {
    let symbol: String
    let title: String
    let detail: String
    let palette: Palette

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: symbol).font(.system(size: 44)).foregroundStyle(palette.secondaryTextColor)
            Text(title).font(.title3.weight(.semibold))
            Text(detail).font(.callout).foregroundStyle(palette.secondaryTextColor).multilineTextAlignment(.center)
        }
        .padding(40)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .combine)
    }
}
