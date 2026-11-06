// App shell UI tests on the iPad simulator (playbook 3.1): navigation,
// precision slider typed input, shortcut overlay. Run in CI (ADR-006).
import XCTest

final class LumenUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launch()
        return app
    }

    /// Playbook 1.1 check, now on the Library screen: engine version via the C ABI.
    @MainActor
    func testLaunchShowsEngineVersion() {
        let app = launch()
        app.buttons["tab.library"].tap()
        let label = app.staticTexts["engineVersion"]
        XCTAssertTrue(label.waitForExistence(timeout: 5))
        XCTAssertEqual(label.label, "Engine 0.1.0")
    }

    /// Five workspaces on one tab bar; the tool panel shows in Edit and Retouch only.
    @MainActor
    func testNavigationBetweenWorkspaces() {
        let app = launch()
        for tab in ["library", "cull", "edit", "retouch", "deliver"] {
            let button = app.buttons["tab.\(tab)"]
            XCTAssertTrue(button.waitForExistence(timeout: 5), tab)
            button.tap()
            XCTAssertTrue(button.isSelected, "\(tab) should be selected")
            let panel = app.descendants(matching: .any)["panel"]
            if tab == "edit" || tab == "retouch" {
                XCTAssertTrue(panel.waitForExistence(timeout: 3), "panel in \(tab)")
            } else {
                XCTAssertFalse(panel.exists, "no panel in \(tab)")
            }
        }
    }

    /// Typed value entry on the precision slider (PRD 7.1).
    @MainActor
    func testSliderAcceptsTypedValue() {
        let app = launch()
        app.buttons["tab.edit"].tap()
        let value = app.staticTexts["slider.exposure.value"]
        XCTAssertTrue(value.waitForExistence(timeout: 5))
        value.tap()
        let field = app.textFields["slider.exposure.field"]
        XCTAssertTrue(field.waitForExistence(timeout: 3))
        field.typeText(XCUIKeyboardKey.delete.rawValue.repeated(10) + "1.25\n")
        let slider = app.descendants(matching: .any)["slider.exposure"]
        XCTAssertTrue(slider.waitForExistence(timeout: 3))
        XCTAssertTrue((slider.value as? String ?? "").contains("1.25"), "value: \(String(describing: slider.value))")
    }

    /// Shortcut overlay opens from the top bar and closes (PRD 5.6).
    @MainActor
    func testShortcutOverlayOpensAndCloses() {
        let app = launch()
        app.buttons["topbar.shortcuts"].tap()
        let overlay = app.descendants(matching: .any)["shortcuts.overlay"]
        XCTAssertTrue(overlay.waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["Pick"].exists)
        app.buttons["shortcuts.close"].tap()
        XCTAssertFalse(overlay.waitForExistence(timeout: 1))
    }
}

extension String {
    func repeated(_ n: Int) -> String { String(repeating: self, count: n) }
}
