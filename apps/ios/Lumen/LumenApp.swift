// Lumen Pro iPadOS/iOS app entry point. Screens live in the shared LumenUI
// target so they also run in the macOS dev harness (ADR-006).
import LumenUI
import SwiftUI

@main
struct LumenApp: App {
    @State private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            AppShellView(model: model)
        }
        // Registered shortcuts appear in iPadOS's ⌘-hold overlay (PRD 5.6).
        .commands { ShortcutCommands(model: model) }
    }
}
