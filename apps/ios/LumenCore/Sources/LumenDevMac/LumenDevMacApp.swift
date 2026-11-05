// macOS dev harness (ADR-006): runs the shared LumenUI screens and the real
// engine on this Mac with only the Command Line Tools — `make mac-run`.
// `LumenDevMac --snapshot out.png` renders the screen to a PNG and exits
// (`make mac-snapshot`), so UI changes can be checked without a window.
// Not shipped; the product is the iPadOS app built in CI.
import AppKit
import LumenUI
import SwiftUI

@main
struct LumenDevMacMain {
    static func main() {
        let args = CommandLine.arguments
        if let i = args.firstIndex(of: "--snapshot"), i + 1 < args.count {
            MainActor.assumeIsolated { exit(snapshot(to: URL(fileURLWithPath: args[i + 1]))) }
        }
        LumenDevMacApp.main()
    }

    /// Renders the launch screen at iPad Pro 13" landscape size (1376 x 1032 pt), 2x.
    @MainActor
    static func snapshot(to url: URL) -> Int32 {
        let renderer = ImageRenderer(content: EngineVersionView().frame(width: 1376, height: 1032))
        renderer.scale = 2
        guard let image = renderer.cgImage else {
            FileHandle.standardError.write(Data("render failed\n".utf8))
            return 1
        }
        let rep = NSBitmapImageRep(cgImage: image)
        guard let png = rep.representation(using: .png, properties: [:]) else { return 1 }
        do {
            try png.write(to: url)
            print("wrote \(url.path) (\(image.width)x\(image.height))")
            return 0
        } catch {
            FileHandle.standardError.write(Data("\(error)\n".utf8))
            return 1
        }
    }
}

struct LumenDevMacApp: App {
    init() {
        // A SwiftPM executable has no app bundle; make it a regular app so it
        // gets a Dock icon and a focused window.
        NSApplication.shared.setActivationPolicy(.regular)
        NSApplication.shared.activate()
    }

    var body: some Scene {
        WindowGroup("Lumen Pro (dev harness)") {
            EngineVersionView()
                .frame(minWidth: 1024, minHeight: 700)
        }
    }
}
