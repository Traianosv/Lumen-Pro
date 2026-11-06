// Metal canvas renders through the viewport (playbook 3.1). Runs on the Mac GPU.
import CoreGraphics
import Testing

@testable import LumenUI

@MainActor
@Suite("Canvas renderer")
struct CanvasRendererTests {
    /// 4 x 2 image: left half red, right half blue.
    func twoColour() -> CanvasImage {
        var px = [Float]()
        for _ in 0..<2 {
            for x in 0..<4 {
                px += x < 2 ? [1, 0, 0, 1] : [0, 0, 1, 1]
            }
        }
        return CanvasImage(width: 4, height: 2, rgba: px)
    }

    func pixel(_ bgra: [UInt8], width: Int, _ x: Int, _ y: Int) -> (r: UInt8, g: UInt8, b: UInt8) {
        let i = (y * width + x) * 4
        return (bgra[i + 2], bgra[i + 1], bgra[i])
    }

    @Test func fitDrawsImageCentredOnNeutralSurround() throws {
        let r = try CanvasRenderer()
        try r.setImage(twoColour())
        // 100 x 100 view, image fits to 100 x 50 in the middle band.
        let vp = CanvasViewport(imageSize: CGSize(width: 4, height: 2), viewSize: CGSize(width: 100, height: 100), displayScale: 1)
        let out = try r.renderOffscreen(width: 100, height: 100, viewport: vp, background: 0.466)
        let surround = pixel(out, width: 100, 50, 5)
        #expect(surround.r == surround.g && surround.g == surround.b)
        #expect(abs(Int(surround.r) - 119) <= 1)  // 0.466 * 255
        let left = pixel(out, width: 100, 10, 50)
        let right = pixel(out, width: 100, 90, 50)
        #expect(left.r > 240 && left.b < 15)
        #expect(right.b > 240 && right.r < 15)
    }

    @Test func zoomedPanMovesImage() throws {
        let r = try CanvasRenderer()
        try r.setImage(twoColour())
        // 40 x 40 view; zoom is capped at 16 px per image pixel, so the image
        // becomes 64 x 32 points: wider than the view, so it can pan.
        var vp = CanvasViewport(imageSize: CGSize(width: 4, height: 2), viewSize: CGSize(width: 40, height: 40), displayScale: 1)
        vp.zoom(to: 16, anchor: CGPoint(x: 20, y: 20))
        #expect(vp.scale == vp.maxScale)
        vp.pan(by: CGSize(width: 1000, height: 0))  // clamped: left edge at the view's left edge
        #expect(vp.imageFrame.minX == 0)
        let out = try r.renderOffscreen(width: 40, height: 40, viewport: vp, background: 0.11)
        let c = pixel(out, width: 40, 20, 20)  // image x = 1.25: red half
        #expect(c.r > 240 && c.b < 15)
    }

    @Test func testChartHasExpectedSize() {
        #expect(CanvasImage.testChart.width == 3000)
        #expect(CanvasImage.testChart.makeCGImage()?.width == 3000)
    }
}
