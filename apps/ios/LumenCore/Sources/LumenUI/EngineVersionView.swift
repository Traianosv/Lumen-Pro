// Shared SwiftUI screens (iPadOS app and the macOS dev harness, ADR-006).
// Playbook 1.1: an empty screen that shows the core engine version returned
// through the C ABI, proving Swift -> C -> C++ works.
import LumenCore
import SwiftUI

/// What the launch screen shows, kept separate from the view so it is testable
/// without a UI test runner.
public struct EngineStatus: Equatable, Sendable {
    public let title: String
    public let versionLine: String

    public static func current() -> EngineStatus {
        EngineStatus(title: "Lumen Pro", versionLine: "Engine \(Engine.version)")
    }
}

public struct EngineVersionView: View {
    private let status = EngineStatus.current()

    public init() {}

    public var body: some View {
        ZStack {
            // 18% grey neutral background (PRD 7.1).
            Color(white: 0.46).ignoresSafeArea()
            VStack(spacing: 8) {
                Text(status.title)
                    .font(.largeTitle.weight(.semibold))
                Text(status.versionLine)
                    .font(.body.monospaced())
                    .accessibilityIdentifier("engineVersion")
            }
            .foregroundStyle(.white)
        }
        .accessibilityElement(children: .contain)
    }
}
