// swift-tools-version: 6.0
// LumenCore: Swift wrapper over the C ABI in core/include/lumen.h (PRD 6.1, ADR-001).
// Sources/CLumen symlinks to core/ so the engine is built from one source tree.
import PackageDescription

let package = Package(
    name: "LumenCore",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [
        .library(name: "LumenCore", targets: ["LumenCore"])
    ],
    targets: [
        .target(
            name: "CLumen",
            path: "Sources/CLumen",
            publicHeadersPath: "include"
        ),
        .target(
            name: "LumenCore",
            dependencies: ["CLumen"],
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
        .testTarget(
            name: "LumenCoreTests",
            dependencies: ["LumenCore"]
        ),
    ],
    cxxLanguageStandard: .cxx20
)
