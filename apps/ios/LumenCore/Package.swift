// swift-tools-version: 6.0
// LumenCore: Swift wrapper over the C ABI in core/include/lumen.h (PRD 6.1, ADR-001),
// plus the shared SwiftUI screens (LumenUI) and a macOS dev harness (ADR-006).
// Sources/CLumen/{include,src} symlink to core/ so the engine is built from one source tree.
import PackageDescription

let swift6: [SwiftSetting] = [.swiftLanguageMode(.v6)]

let package = Package(
    name: "LumenCore",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [
        .library(name: "LumenCore", targets: ["LumenCore"]),
        .library(name: "LumenUI", targets: ["LumenUI"]),
        .executable(name: "LumenDevMac", targets: ["LumenDevMac"]),
    ],
    targets: [
        .target(
            name: "CLumen",
            path: "Sources/CLumen",
            publicHeadersPath: "include",
            cxxSettings: [.headerSearchPath("src")]
        ),
        .target(name: "LumenCore", dependencies: ["CLumen"], swiftSettings: swift6),
        .target(name: "LumenUI", dependencies: ["LumenCore"], swiftSettings: swift6),
        .executableTarget(name: "LumenDevMac", dependencies: ["LumenUI"], swiftSettings: swift6),
        .testTarget(name: "LumenCoreTests", dependencies: ["LumenCore"]),
        .testTarget(name: "LumenUITests", dependencies: ["LumenUI"]),
    ],
    cxxLanguageStandard: .cxx20
)
