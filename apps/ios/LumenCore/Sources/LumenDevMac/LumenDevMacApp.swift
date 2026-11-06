// macOS dev harness (ADR-006): runs the shared LumenUI app shell and the real
// engine on this Mac with only the Command Line Tools — `make mac-run`.
// `LumenDevMac --snapshot <dir>` renders the main screens to PNGs and exits
// (`make mac-snapshot`), so UI changes can be checked without a window.
// Not shipped; the product is the iPadOS app built in CI.
//
// ImageRenderer: https://developer.apple.com/documentation/swiftui/imagerenderer
// onModifierKeysChanged (macOS only): https://developer.apple.com/documentation/swiftui/view/onmodifierkeyschanged(mask:initial:_:)
import AppKit
import LumenUI
import SwiftUI

@main
struct LumenDevMacMain {
    static func main() {
        let args = CommandLine.arguments
        if let i = args.firstIndex(of: "--snapshot"), i + 1 < args.count {
            MainActor.assumeIsolated { exit(snapshots(to: URL(fileURLWithPath: args[i + 1]))) }
        }
        LumenDevMacApp.main()
    }

    /// iPad Pro 13" landscape (1376 x 1032 pt) at 2x.
    @MainActor
    static func snapshots(to dir: URL) -> Int32 {
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let shots: [(String, (AppModel) -> Void)] = [
            ("launch", { _ in }),
            ("edit-dark", { $0.workspace = .edit }),
            ("edit-midgrey", { $0.workspace = .edit; $0.tone = .midGrey18; $0.showLeftRail = true }),
            ("library", { $0.workspace = .library }),
            ("cull", { $0.workspace = .cull }),
            ("deliver", { $0.workspace = .deliver }),
            ("shortcuts", { $0.workspace = .edit; $0.showShortcuts = true }),
            ("chrome-hidden", { $0.workspace = .edit; $0.chromeHidden = true }),
        ]
        for (name, configure) in shots {
            let model = AppModel(shortcutsURL: nil)
            configure(model)
            let view: AnyView = name == "launch"
                ? AnyView(EngineVersionView())
                : AnyView(AppShellView(model: model).environment(\.canvasSnapshotMode, true))
            let renderer = ImageRenderer(content: view.frame(width: 1376, height: 1032))
            renderer.scale = 2
            guard let image = renderer.cgImage,
                  let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
            else {
                FileHandle.standardError.write(Data("render failed: \(name)\n".utf8))
                return 1
            }
            let url = dir.appendingPathComponent("\(name).png")
            do {
                try png.write(to: url)
            } catch {
                FileHandle.standardError.write(Data("\(error)\n".utf8))
                return 1
            }
            print("wrote \(url.path)")
        }
        return 0
    }
}

struct LumenDevMacApp: App {
    @State private var model = AppModel()

    init() {
        // A SwiftPM executable has no app bundle; make it a regular app so it
        // gets a Dock icon and a focused window.
        NSApplication.shared.setActivationPolicy(.regular)
        NSApplication.shared.activate()
    }

    var body: some Scene {
        WindowGroup("Lumen Pro (dev harness)") {
            AppShellView(model: model)
                .frame(minWidth: 1024, minHeight: 700)
                // Holding ⌘ shows the overlay (iPadOS does this natively).
                .onModifierKeysChanged(mask: .command) { _, new in
                    model.showShortcuts = new.contains(.command)
                }
        }
        .commands { ShortcutCommands(model: model) }
    }
}
