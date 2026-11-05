import Testing

@testable import LumenUI

struct EngineStatusTests {
    @Test func launchScreenShowsEngineVersionFromCore() {
        let status = EngineStatus.current()
        #expect(status.title == "Lumen Pro")
        #expect(status.versionLine == "Engine 0.1.0")
    }
}
