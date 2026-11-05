import XCTest

final class LumenUITests: XCTestCase {
    /// Playbook 1.1 done-check: the app launches and shows the engine version.
    @MainActor
    func testLaunchShowsEngineVersion() {
        let app = XCUIApplication()
        app.launch()
        let label = app.staticTexts["engineVersion"]
        XCTAssertTrue(label.waitForExistence(timeout: 5))
        XCTAssertEqual(label.label, "Engine 0.1.0")
    }
}
