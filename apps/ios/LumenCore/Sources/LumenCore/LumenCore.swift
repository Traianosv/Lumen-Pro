// Swift API over the Lumen core engine C ABI (PRD 6.1, ADR-001, playbook 1.2).
// Handles are destroyed automatically in deinit. Images keep their engine
// alive, so the engine is always destroyed last.
import CLumen
import Foundation

/// Errors mapped from `lumen_status`, carrying `lumen_last_error()`.
public enum LumenError: Error, Equatable, Sendable {
    case invalidArgument(String)
    case outOfMemory(String)
    case invalidState(String)
    case internalError(String)

    static func check(_ status: lumen_status) throws {
        guard status != LUMEN_OK else { return }
        let message = String(cString: lumen_last_error())
        switch status {
        case LUMEN_E_INVALID_ARGUMENT: throw LumenError.invalidArgument(message)
        case LUMEN_E_OUT_OF_MEMORY: throw LumenError.outOfMemory(message)
        case LUMEN_E_INVALID_STATE: throw LumenError.invalidState(message)
        default: throw LumenError.internalError(message)
        }
    }
}

/// The core engine. Creating images and render jobs is thread-safe
/// (lumen.h), so one engine can be shared across tasks.
public final class Engine: @unchecked Sendable {
    // @unchecked: the C engine is documented thread-safe for every call made
    // through this class; the handle itself is immutable.
    let handle: OpaquePointer

    /// Engine version string returned through the C ABI.
    public static var version: String { String(cString: lumen_version()) }

    /// ABI version of the linked core (LUMEN_ABI_VERSION).
    public static var abiVersion: Int { Int(lumen_abi_version()) }

    public init() throws {
        var out: OpaquePointer?
        try LumenError.check(lumen_engine_create(&out))
        guard let out else { throw LumenError.internalError("engine create returned NULL") }
        handle = out
    }

    deinit {
        // Images and jobs retain the engine, so none are alive here.
        lumen_engine_destroy(handle)
    }

    /// Number of live images and render jobs owned by this engine.
    public func liveObjects() throws -> UInt64 {
        var count: UInt64 = 0
        try LumenError.check(lumen_engine_live_objects(handle, &count))
        return count
    }

    /// A zero-filled 32-bit float image with 1, 3 or 4 interleaved channels.
    public func makeImage(width: Int, height: Int, channels: Int) throws -> Image {
        guard let w = UInt32(exactly: width), let h = UInt32(exactly: height),
            let c = UInt32(exactly: channels)
        else { throw LumenError.invalidArgument("dimensions out of range") }
        var out: OpaquePointer?
        try LumenError.check(lumen_image_create(handle, w, h, c, &out))
        guard let out else { throw LumenError.internalError("image create returned NULL") }
        return Image(engine: self, handle: out, width: width, height: height, channels: channels)
    }

    /// Renders `source` into a new image of the same size, off the calling
    /// task's executor. Currently the identity pipeline (PRD 6.3 lands in Phase 2).
    public func render(_ source: Image) async throws -> Image {
        let dest = try makeImage(width: source.width, height: source.height, channels: source.channels)
        try await Task.detached(priority: .userInitiated) { [self] in
            try source.lock.withLock {
                try dest.lock.withLock {
                    var job: OpaquePointer?
                    try LumenError.check(lumen_render_job_create(self.handle, source.handle, &job))
                    defer { lumen_render_job_destroy(job) }
                    try LumenError.check(lumen_render_job_run(job, dest.handle))
                }
            }
        }.value
        return dest
    }
}

/// A float image owned by the engine. Pixel access is serialised by a lock.
public final class Image: @unchecked Sendable {
    // @unchecked: all access to the pixel buffer goes through `lock`.
    let engine: Engine
    let handle: OpaquePointer
    let lock = NSLock()
    public let width: Int
    public let height: Int
    public let channels: Int

    init(engine: Engine, handle: OpaquePointer, width: Int, height: Int, channels: Int) {
        self.engine = engine
        self.handle = handle
        self.width = width
        self.height = height
        self.channels = channels
    }

    deinit {
        lumen_image_destroy(handle)
    }

    /// Runs `body` with exclusive access to the pixel buffer
    /// (width * height * channels floats, row-major, interleaved).
    public func withPixels<R>(_ body: (UnsafeMutableBufferPointer<Float>) throws -> R) throws -> R {
        try lock.withLock {
            var pointer: UnsafeMutablePointer<Float>?
            try LumenError.check(lumen_image_pixels(handle, &pointer))
            guard let pointer else { throw LumenError.internalError("pixels returned NULL") }
            return try body(UnsafeMutableBufferPointer(start: pointer, count: width * height * channels))
        }
    }
}
