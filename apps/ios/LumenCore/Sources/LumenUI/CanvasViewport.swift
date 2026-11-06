// Viewport maths for the image canvas: fit, 100% zoom, zoom around a point,
// and pan with clamping (playbook 3.1; NFR-P4 targets 100% zoom in < 150 ms).
// Pure value type so it is unit-tested without a GPU.
import CoreGraphics

public struct CanvasViewport: Equatable, Sendable {
    /// Image size in pixels.
    public var imageSize: CGSize
    /// View size in points.
    public var viewSize: CGSize
    /// Device pixels per point (2 on Retina iPads).
    public var displayScale: CGFloat
    /// Points per image pixel.
    public private(set) var scale: CGFloat
    /// Image centre, in view points.
    public private(set) var center: CGPoint

    /// Largest magnification: 16 device pixels per image pixel.
    public var maxScale: CGFloat { 16 / displayScale }
    /// "100%": one image pixel per device pixel (PRD 7.1, CUL-03).
    public var actualPixelsScale: CGFloat { 1 / displayScale }
    /// Whole image visible.
    public var fitScale: CGFloat {
        guard imageSize.width > 0, imageSize.height > 0 else { return 1 }
        return min(viewSize.width / imageSize.width, viewSize.height / imageSize.height)
    }
    /// Smallest magnification: half the fit size.
    public var minScale: CGFloat { min(fitScale, actualPixelsScale) / 2 }

    public var isFit: Bool { abs(scale - fitScale) < 1e-6 }
    public var isActualPixels: Bool { abs(scale - actualPixelsScale) < 1e-6 }

    public init(imageSize: CGSize, viewSize: CGSize, displayScale: CGFloat) {
        self.imageSize = imageSize
        self.viewSize = viewSize
        self.displayScale = max(displayScale, 1)
        scale = 1
        center = .zero
        fit()
    }

    /// Fits the whole image, centred.
    public mutating func fit() {
        scale = fitScale
        center = CGPoint(x: viewSize.width / 2, y: viewSize.height / 2)
    }

    /// Image-pixel position under a view point.
    public func imagePoint(at view: CGPoint) -> CGPoint {
        CGPoint(x: (view.x - center.x) / scale + imageSize.width / 2,
                y: (view.y - center.y) / scale + imageSize.height / 2)
    }

    /// View point showing an image-pixel position.
    public func viewPoint(for image: CGPoint) -> CGPoint {
        CGPoint(x: (image.x - imageSize.width / 2) * scale + center.x,
                y: (image.y - imageSize.height / 2) * scale + center.y)
    }

    /// The displayed image rectangle in view points.
    public var imageFrame: CGRect {
        CGRect(x: center.x - imageSize.width * scale / 2, y: center.y - imageSize.height * scale / 2,
               width: imageSize.width * scale, height: imageSize.height * scale)
    }

    /// Sets the scale while keeping the image point under `anchor` fixed.
    public mutating func zoom(to newScale: CGFloat, anchor: CGPoint) {
        let target = min(max(newScale, minScale), maxScale)
        let pinned = imagePoint(at: anchor)
        scale = target
        let moved = viewPoint(for: pinned)
        center.x += anchor.x - moved.x
        center.y += anchor.y - moved.y
        clamp()
    }

    public mutating func zoom(by factor: CGFloat, anchor: CGPoint) {
        zoom(to: scale * factor, anchor: anchor)
    }

    /// Double-tap / Z: 100% at the tapped point, or back to fit.
    public mutating func toggleActualPixels(at anchor: CGPoint) {
        if isActualPixels { fit() } else { zoom(to: actualPixelsScale, anchor: anchor) }
    }

    public mutating func pan(by delta: CGSize) {
        center.x += delta.width
        center.y += delta.height
        clamp()
    }

    /// Keeps the image centred on an axis where it is smaller than the view,
    /// and otherwise stops its edges from moving inside the view.
    mutating func clamp() {
        let frame = imageFrame
        if frame.width <= viewSize.width {
            center.x = viewSize.width / 2
        } else {
            center.x = min(max(center.x, viewSize.width - frame.width / 2), frame.width / 2)
        }
        if frame.height <= viewSize.height {
            center.y = viewSize.height / 2
        } else {
            center.y = min(max(center.y, viewSize.height - frame.height / 2), frame.height / 2)
        }
    }

    /// Call when the view resizes (rotation, Stage Manager): keeps fit if it was fit.
    public mutating func resize(to newSize: CGSize) {
        let wasFit = isFit
        let anchor = imagePoint(at: CGPoint(x: viewSize.width / 2, y: viewSize.height / 2))
        viewSize = newSize
        if wasFit {
            fit()
        } else {
            center = CGPoint(x: newSize.width / 2, y: newSize.height / 2)
            let moved = viewPoint(for: anchor)
            center.x += newSize.width / 2 - moved.x
            center.y += newSize.height / 2 - moved.y
            clamp()
        }
    }

    /// Zoom label, e.g. "Fit", "100%", "250%".
    public var zoomPercent: Int { Int((scale / actualPixelsScale * 100).rounded()) }
}
