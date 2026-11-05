import LumenCore
import Testing

@testable import Lumen

struct LumenAppTests {
    @Test func appLinksTheCoreEngine() {
        #expect(Engine.version == "0.1.0")
    }
}
