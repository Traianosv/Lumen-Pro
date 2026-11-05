// Lumen Pro app entry point (playbook 1.1). Launches to an empty screen that
// shows the core engine version returned through the C ABI, proving
// Swift -> C -> C++ works on device.
import LumenCore
import SwiftUI

@main
struct LumenApp: App {
    var body: some Scene {
        WindowGroup {
            EngineVersionView()
        }
    }
}

struct EngineVersionView: View {
    private let version = Engine.version

    var body: some View {
        ZStack {
            // 18% grey neutral background (PRD 7.1).
            Color(white: 0.46).ignoresSafeArea()
            VStack(spacing: 8) {
                Text("Lumen Pro")
                    .font(.largeTitle.weight(.semibold))
                Text("Engine \(version)")
                    .font(.body.monospaced())
                    .accessibilityIdentifier("engineVersion")
            }
            .foregroundStyle(.white)
        }
        .accessibilityElement(children: .contain)
    }
}
