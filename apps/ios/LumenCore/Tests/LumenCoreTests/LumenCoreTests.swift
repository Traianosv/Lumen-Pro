// Swift bridge tests (playbook 1.2): creation, destruction, error paths and
// concurrent use from 8 tasks, through Swift -> C -> C++.
import Testing

@testable import LumenCore

@Suite("LumenCore C ABI bridge")
struct LumenCoreTests {
    @Test func abiVersionStringCrossesTheBridge() {
        #expect(Engine.version == "0.1.0")
        #expect(Engine.abiVersion == 1)
    }

    @Test func abiImageCreateAndAutomaticCleanup() throws {
        let engine = try Engine()
        do {
            let image = try engine.makeImage(width: 16, height: 8, channels: 4)
            #expect(image.width == 16 && image.height == 8 && image.channels == 4)
            #expect(try engine.liveObjects() == 1)
        }
        // The image went out of scope, so deinit destroyed its handle.
        #expect(try engine.liveObjects() == 0)
    }

    @Test func abiInvalidArgumentsThrowWithMessage() throws {
        let engine = try Engine()
        #expect(throws: LumenError.self) { try engine.makeImage(width: 0, height: 8, channels: 4) }
        #expect(throws: LumenError.self) { try engine.makeImage(width: 8, height: 8, channels: 2) }
        #expect(throws: LumenError.self) { try engine.makeImage(width: -1, height: 8, channels: 4) }
        do {
            _ = try engine.makeImage(width: 70_000, height: 1, channels: 1)
            Issue.record("expected an error")
        } catch let LumenError.invalidArgument(message) {
            #expect(message.contains("65535"))
        }
    }

    @Test func abiRenderIdentity() async throws {
        let engine = try Engine()
        let source = try engine.makeImage(width: 8, height: 4, channels: 3)
        try source.withPixels { px in
            for i in px.indices { px[i] = Float(i) / 100 }
        }
        let result = try await engine.render(source)
        let same = try result.withPixels { out in
            try source.withPixels { src in Array(out) == Array(src) }
        }
        #expect(same)
    }

    @Test func abiConcurrentUseFrom8Tasks() async throws {
        let engine = try Engine()
        try await withThrowingTaskGroup(of: Bool.self) { group in
            for t in 0..<8 {
                group.addTask {
                    for i in 0..<50 {
                        let image = try engine.makeImage(width: 32, height: 16, channels: 4)
                        let marker = Float(t * 1000 + i)
                        try image.withPixels { $0[0] = marker }
                        let out = try await engine.render(image)
                        if try out.withPixels({ $0[0] }) != marker { return false }
                    }
                    return true
                }
            }
            for try await ok in group { #expect(ok) }
        }
        #expect(try engine.liveObjects() == 0)
    }
}
