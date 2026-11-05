// Lumen Pro iPadOS/iOS app entry point. Screens live in the shared LumenUI
// target so they also run in the macOS dev harness (ADR-006).
import LumenUI
import SwiftUI

@main
struct LumenApp: App {
    var body: some Scene {
        WindowGroup {
            EngineVersionView()
        }
    }
}
