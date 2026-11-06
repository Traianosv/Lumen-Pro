// The image canvas: Metal view with pan, pinch-zoom and 100% zoom (playbook 3.1).
// Gestures: pinch zooms around the pinch point, drag pans, double-tap toggles
// fit / 100% at the tapped point, single tap hides all UI (PRD 7.1).
//
// MTKView: https://developer.apple.com/documentation/metalkit/mtkview
// MagnifyGesture: https://developer.apple.com/documentation/swiftui/magnifygesture
// SpatialTapGesture: https://developer.apple.com/documentation/swiftui/spatialtapgesture
import MetalKit
import SwiftUI

public struct CanvasView: View {
    let image: CanvasImage
    let palette: Palette
    let zoomToggleRequests: Int
    let onSingleTap: () -> Void

    @State private var viewport: CanvasViewport?
    @State private var pinchStart: CanvasViewport?
    @State private var lastDrag: CGSize = .zero
    @Environment(\.displayScale) private var displayScale
    @Environment(\.canvasSnapshotMode) private var snapshotMode

    public init(image: CanvasImage, palette: Palette, zoomToggleRequests: Int = 0,
                onSingleTap: @escaping () -> Void = {})
    {
        self.image = image
        self.palette = palette
        self.zoomToggleRequests = zoomToggleRequests
        self.onSingleTap = onSingleTap
    }

    public var body: some View {
        GeometryReader { geo in
            let vp = viewport ?? CanvasViewport(imageSize: image.size, viewSize: geo.size, displayScale: displayScale)
            ZStack(alignment: .bottomLeading) {
                if snapshotMode {
                    SnapshotCanvas(image: image, viewport: vp, palette: palette)
                } else {
                    MetalCanvas(image: image, viewport: vp, background: palette.background)
                }
                Text(vp.isFit ? L10n.string("canvas.fit", "Fit") : "\(vp.zoomPercent)%")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(palette.secondaryTextColor)
                    .padding(8)
                    .accessibilityIdentifier("canvas.zoom")
            }
            .contentShape(Rectangle())
            .gesture(magnify(vp))
            .simultaneousGesture(pan(vp))
            .gesture(
                SpatialTapGesture(count: 2).onEnded { tap in
                    var v = vp
                    v.toggleActualPixels(at: tap.location)
                    viewport = v
                }.exclusively(before: TapGesture().onEnded { onSingleTap() }))
            .onChange(of: geo.size) { _, size in
                var v = vp
                v.resize(to: size)
                viewport = v
            }
            .onChange(of: zoomToggleRequests) { _, _ in
                var v = vp
                v.toggleActualPixels(at: CGPoint(x: geo.size.width / 2, y: geo.size.height / 2))
                viewport = v
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(L10n.string("canvas.label", "Image"))
            .accessibilityValue(vp.isFit ? L10n.string("canvas.fit", "Fit") : "\(vp.zoomPercent)%")
            .accessibilityHint(L10n.string("canvas.hint", "Double-tap to zoom to 100% or back to fit"))
            .accessibilityAddTraits(.isImage)
            .accessibilityIdentifier("canvas")
        }
    }

    private func magnify(_ vp: CanvasViewport) -> some Gesture {
        MagnifyGesture()
            .onChanged { g in
                let start = pinchStart ?? vp
                if pinchStart == nil { pinchStart = vp }
                var v = start
                v.zoom(to: start.scale * g.magnification, anchor: g.startLocation)
                viewport = v
            }
            .onEnded { _ in pinchStart = nil }
    }

    private func pan(_ vp: CanvasViewport) -> some Gesture {
        DragGesture(minimumDistance: 4)
            .onChanged { g in
                var v = vp
                v.pan(by: CGSize(width: g.translation.width - lastDrag.width,
                                 height: g.translation.height - lastDrag.height))
                lastDrag = g.translation
                viewport = v
            }
            .onEnded { _ in lastDrag = .zero }
    }
}

// MARK: - Snapshot mode

private struct CanvasSnapshotModeKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// ImageRenderer cannot capture platform views such as MTKView, so dev
    /// snapshots (make mac-snapshot) draw the canvas with Core Graphics.
    public var canvasSnapshotMode: Bool {
        get { self[CanvasSnapshotModeKey.self] }
        set { self[CanvasSnapshotModeKey.self] = newValue }
    }
}

private struct SnapshotCanvas: View {
    let image: CanvasImage
    let viewport: CanvasViewport
    let palette: Palette

    var body: some View {
        ZStack(alignment: .topLeading) {
            palette.backgroundColor
            if let cg = image.makeCGImage() {
                Image(decorative: cg, scale: 1)
                    .resizable()
                    .frame(width: viewport.imageFrame.width, height: viewport.imageFrame.height)
                    .offset(x: viewport.imageFrame.minX, y: viewport.imageFrame.minY)
            }
        }
        .clipped()
    }
}

// MARK: - Metal view

@MainActor
final class CanvasCoordinator: NSObject, MTKViewDelegate {
    let renderer: CanvasRenderer?
    var viewport: CanvasViewport?
    var background = 0.11
    private var uploaded: Int?

    override init() {
        renderer = try? CanvasRenderer()
        super.init()
    }

    func update(image: CanvasImage, viewport: CanvasViewport, background: Double) {
        if uploaded != image.rgba.count ^ image.width {
            try? renderer?.setImage(image)
            uploaded = image.rgba.count ^ image.width
        }
        self.viewport = viewport
        self.background = background
    }

    nonisolated func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

    nonisolated func draw(in view: MTKView) {
        MainActor.assumeIsolated {
            guard let renderer, let viewport, let drawable = view.currentDrawable,
                  let cb = renderer.makeCommandBuffer()
            else { return }
            renderer.encode(to: drawable.texture, viewport: viewport, background: background, commandBuffer: cb)
            cb.present(drawable)
            cb.commit()
        }
    }
}

#if os(iOS)
    struct MetalCanvas: UIViewRepresentable {
        let image: CanvasImage
        let viewport: CanvasViewport
        let background: Double

        func makeCoordinator() -> CanvasCoordinator { CanvasCoordinator() }

        func makeUIView(context: Context) -> MTKView {
            let view = MTKView(frame: .zero, device: context.coordinator.renderer?.device)
            configure(view, context.coordinator)
            return view
        }

        func updateUIView(_ view: MTKView, context: Context) {
            context.coordinator.update(image: image, viewport: viewport, background: background)
            view.setNeedsDisplay()
        }
    }
#else
    struct MetalCanvas: NSViewRepresentable {
        let image: CanvasImage
        let viewport: CanvasViewport
        let background: Double

        func makeCoordinator() -> CanvasCoordinator { CanvasCoordinator() }

        func makeNSView(context: Context) -> MTKView {
            let view = MTKView(frame: .zero, device: context.coordinator.renderer?.device)
            configure(view, context.coordinator)
            return view
        }

        func updateNSView(_ view: MTKView, context: Context) {
            context.coordinator.update(image: image, viewport: viewport, background: background)
            view.needsDisplay = true
        }
    }
#endif

@MainActor
private func configure(_ view: MTKView, _ coordinator: CanvasCoordinator) {
    view.colorPixelFormat = CanvasRenderer.pixelFormat
    view.framebufferOnly = true
    // Draw on demand only: no work while nothing changes (battery, NFR-R6).
    view.isPaused = true
    view.enableSetNeedsDisplay = true
    view.delegate = coordinator
}
