// Metal renderer for the image canvas (playbook 3.1). Draws the image as one
// textured quad placed by CanvasViewport, over the neutral surround.
//
// APIs (Apple documentation):
// - MTLDevice.makeLibrary(source:options:) — runtime shader compilation:
//   https://developer.apple.com/documentation/metal/mtldevice/makelibrary(source:options:)
// - MTLTexture.replace(region:mipmapLevel:withBytes:bytesPerRow:):
//   https://developer.apple.com/documentation/metal/mtltexture/replace(region:mipmaplevel:withbytes:bytesperrow:)
// - MTLTexture.getBytes(_:bytesPerRow:from:mipmapLevel:) (test read-back):
//   https://developer.apple.com/documentation/metal/mtltexture/getbytes(_:bytesperrow:from:mipmaplevel:)
//
// Pixels are passed through unchanged (sRGB-encoded in, 8-bit unorm out).
// The colour-managed display transform replaces this in CLR-01.
import CoreGraphics
import Foundation
import Metal

/// An RGBA float image ready for display (values 0..1, sRGB-encoded).
public struct CanvasImage: Sendable {
    public let width: Int
    public let height: Int
    public let rgba: [Float]

    public init(width: Int, height: Int, rgba: [Float]) {
        precondition(rgba.count == width * height * 4, "rgba must hold width * height * 4 floats")
        self.width = width
        self.height = height
        self.rgba = rgba
    }

    public var size: CGSize { CGSize(width: width, height: height) }

    /// 3000 x 2000 test chart (grey ramp over 16 colour patches), used until
    /// RAW decode feeds real images (RAW-01).
    public static let testChart: CanvasImage = makeTestChart()

    static let chartPatches: [SIMD3<Float>] = [
        SIMD3(0.45, 0.32, 0.27), SIMD3(0.76, 0.58, 0.51), SIMD3(0.37, 0.48, 0.61), SIMD3(0.35, 0.42, 0.26),
        SIMD3(0.51, 0.50, 0.69), SIMD3(0.40, 0.74, 0.67), SIMD3(0.84, 0.48, 0.17), SIMD3(0.29, 0.36, 0.65),
        SIMD3(0.76, 0.33, 0.38), SIMD3(0.36, 0.24, 0.42), SIMD3(0.62, 0.73, 0.25), SIMD3(0.88, 0.64, 0.18),
        SIMD3(0.18, 0.24, 0.58), SIMD3(0.27, 0.58, 0.29), SIMD3(0.69, 0.20, 0.23), SIMD3(0.93, 0.78, 0.12),
    ]

    static func makeTestChart() -> CanvasImage {
        let w = 3000
        let h = 2000
        var px = [Float](repeating: 1, count: w * h * 4)
        let dark = SIMD3<Float>(0.1, 0.1, 0.1)
        for y in 0..<h {
            for x in 0..<w {
                var c: SIMD3<Float>
                if y < h / 2 {
                    let v = Float(x) / Float(w - 1)
                    c = SIMD3<Float>(v, v, v)
                } else {
                    let row = (y - h / 2) * 2 / (h / 2)
                    c = chartPatches[row * 8 + x * 8 / w]
                    // 1 px dark grid lines make 100% zoom easy to judge.
                    let onLine: Bool = x % (w / 8) == 0 || (y - h / 2) % (h / 4) == 0
                    if onLine { c = dark }
                }
                let i = (y * w + x) * 4
                px[i] = c.x
                px[i + 1] = c.y
                px[i + 2] = c.z
            }
        }
        return CanvasImage(width: w, height: h, rgba: px)
    }

    /// CGImage of the pixels, for snapshots and accessibility previews.
    public func makeCGImage() -> CGImage? {
        var bytes = [UInt8](repeating: 255, count: width * height * 4)
        for i in 0..<(width * height * 4) where i % 4 != 3 {
            bytes[i] = UInt8(max(0, min(1, rgba[i])) * 255 + 0.5)
        }
        guard let provider = CGDataProvider(data: Data(bytes) as CFData) else { return nil }
        return CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32,
                       bytesPerRow: width * 4, space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
                       bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue),
                       provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
    }
}

public enum CanvasRendererError: Error {
    case noDevice, shader(String), texture
}

@MainActor
public final class CanvasRenderer {
    public let device: MTLDevice
    let queue: MTLCommandQueue
    let pipeline: MTLRenderPipelineState
    let linearSampler: MTLSamplerState
    let nearestSampler: MTLSamplerState
    private(set) var texture: MTLTexture?
    public static let pixelFormat = MTLPixelFormat.bgra8Unorm

    static let shaderSource = """
        #include <metal_stdlib>
        using namespace metal;
        struct V { float4 position [[position]]; float2 uv; };
        // Quad corners (NDC) come from the viewport; uv spans the texture.
        vertex V canvas_vertex(uint vid [[vertex_id]], constant float4 &rect [[buffer(0)]]) {
            float2 corner = float2(vid & 1, vid >> 1);
            V out;
            out.position = float4(mix(rect.xy, rect.zw, corner), 0, 1);
            out.uv = float2(corner.x, 1 - corner.y);
            return out;
        }
        fragment float4 canvas_fragment(V in [[stage_in]], texture2d<float> image [[texture(0)]],
                                        sampler s [[sampler(0)]]) {
            return float4(image.sample(s, in.uv).rgb, 1);
        }
        """

    public init() throws {
        guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue() else {
            throw CanvasRendererError.noDevice
        }
        self.device = device
        self.queue = queue
        let library: MTLLibrary
        do {
            library = try device.makeLibrary(source: Self.shaderSource, options: nil)
        } catch {
            throw CanvasRendererError.shader("\(error)")
        }
        let desc = MTLRenderPipelineDescriptor()
        desc.vertexFunction = library.makeFunction(name: "canvas_vertex")
        desc.fragmentFunction = library.makeFunction(name: "canvas_fragment")
        desc.colorAttachments[0].pixelFormat = Self.pixelFormat
        do {
            pipeline = try device.makeRenderPipelineState(descriptor: desc)
        } catch {
            throw CanvasRendererError.shader("\(error)")
        }
        func sampler(_ filter: MTLSamplerMinMagFilter) throws -> MTLSamplerState {
            let d = MTLSamplerDescriptor()
            d.minFilter = .linear
            d.magFilter = filter
            d.sAddressMode = .clampToEdge
            d.tAddressMode = .clampToEdge
            guard let s = device.makeSamplerState(descriptor: d) else { throw CanvasRendererError.texture }
            return s
        }
        linearSampler = try sampler(.linear)
        nearestSampler = try sampler(.nearest)
    }

    /// Uploads an image (RGBA32Float texture).
    public func setImage(_ image: CanvasImage) throws {
        let d = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: .rgba32Float, width: image.width, height: image.height, mipmapped: false)
        d.usage = .shaderRead
        guard let tex = device.makeTexture(descriptor: d) else { throw CanvasRendererError.texture }
        image.rgba.withUnsafeBytes { raw in
            if let base = raw.baseAddress {
                tex.replace(region: MTLRegionMake2D(0, 0, image.width, image.height), mipmapLevel: 0,
                            withBytes: base, bytesPerRow: image.width * 16)
            }
        }
        texture = tex
    }

    /// Encodes one frame into `target` (a drawable's texture or an offscreen one).
    public func encode(to target: MTLTexture, viewport: CanvasViewport, background: Double,
                       commandBuffer: MTLCommandBuffer)
    {
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = target
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].storeAction = .store
        pass.colorAttachments[0].clearColor = MTLClearColor(red: background, green: background, blue: background, alpha: 1)
        guard let enc = commandBuffer.makeRenderCommandEncoder(descriptor: pass) else { return }
        if let texture {
            // View points -> normalised device coordinates (y up).
            let f = viewport.imageFrame
            let w = viewport.viewSize.width, h = viewport.viewSize.height
            var rect = SIMD4<Float>(Float(f.minX / w * 2 - 1), Float(1 - f.maxY / h * 2),
                                    Float(f.maxX / w * 2 - 1), Float(1 - f.minY / h * 2))
            enc.setRenderPipelineState(pipeline)
            enc.setVertexBytes(&rect, length: MemoryLayout<SIMD4<Float>>.size, index: 0)
            enc.setFragmentTexture(texture, index: 0)
            // At 100% and above, show real pixels instead of a blur (pixel peeping).
            let sharp = viewport.scale >= viewport.actualPixelsScale - 1e-6
            enc.setFragmentSamplerState(sharp ? nearestSampler : linearSampler, index: 0)
            enc.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4)
        }
        enc.endEncoding()
    }

    /// Renders offscreen and returns BGRA8 pixels (tests, snapshots).
    public func renderOffscreen(width: Int, height: Int, viewport: CanvasViewport, background: Double)
        throws -> [UInt8]
    {
        let d = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: Self.pixelFormat, width: width, height: height, mipmapped: false)
        d.usage = [.renderTarget, .shaderRead]
        d.storageMode = .shared
        guard let target = device.makeTexture(descriptor: d), let cb = queue.makeCommandBuffer() else {
            throw CanvasRendererError.texture
        }
        encode(to: target, viewport: viewport, background: background, commandBuffer: cb)
        cb.commit()
        cb.waitUntilCompleted()
        var out = [UInt8](repeating: 0, count: width * height * 4)
        out.withUnsafeMutableBytes { raw in
            if let base = raw.baseAddress {
                target.getBytes(base, bytesPerRow: width * 4, from: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0)
            }
        }
        return out
    }

    func makeCommandBuffer() -> MTLCommandBuffer? { queue.makeCommandBuffer() }
}
