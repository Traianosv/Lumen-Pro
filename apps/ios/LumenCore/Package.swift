// swift-tools-version: 6.0
// LumenCore: Swift wrapper over the C ABI in core/include/lumen.h (PRD 6.1, ADR-001),
// the photo library (LumenLibrary, PRD 4.3 / 6.5), the shared SwiftUI screens
// (LumenUI) and a macOS dev harness (ADR-006).
// Sources/CLumen/{include,src} symlink to core/ so the engine is built from one source tree.
import PackageDescription

let swift6: [SwiftSetting] = [.swiftLanguageMode(.v6)]

let package = Package(
    name: "LumenCore",
    defaultLocalization: "en",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [
        .library(name: "LumenCore", targets: ["LumenCore"]),
        .library(name: "LumenLibrary", targets: ["LumenLibrary"]),
        .library(name: "LumenIngest", targets: ["LumenIngest"]),
        .library(name: "LumenUI", targets: ["LumenUI"]),
        .executable(name: "LumenDevMac", targets: ["LumenDevMac"]),
    ],
    dependencies: [
        // SQLite toolkit named in PRD 6.2. MIT. Pinned (CLAUDE.md, THIRD_PARTY_LICENSES.md).
        .package(url: "https://github.com/groue/GRDB.swift", exact: "7.12.0")
    ],
    targets: [
        .target(
            name: "CLumen",
            path: "Sources/CLumen",
            publicHeadersPath: "include",
            cxxSettings: [.headerSearchPath("src")]
        ),
        // Rust core (OEF; later C2PA, net, crypto), built by
        // scripts/build-rust-xcframework.sh (ADR-008).
        .binaryTarget(name: "LumenRS", path: "Frameworks/LumenRS.xcframework"),
        .target(name: "LumenCore", dependencies: ["CLumen", "LumenRS"], swiftSettings: swift6),
        .target(
            name: "LumenLibrary",
            dependencies: ["LumenCore", .product(name: "GRDB", package: "GRDB.swift")],
            swiftSettings: swift6
        ),
        // Ingest planning (PRD 4.1, playbook 3.3): rename, pairing; later
        // sources, previews and the import session (ADR-011).
        .target(name: "LumenIngest", swiftSettings: swift6),
        .target(
            name: "LumenUI", dependencies: ["LumenCore"],
            resources: [.process("Resources")], swiftSettings: swift6),
        .executableTarget(name: "LumenDevMac", dependencies: ["LumenUI"], swiftSettings: swift6),
        .testTarget(name: "LumenCoreTests", dependencies: ["LumenCore"]),
        .testTarget(name: "LumenLibraryTests", dependencies: ["LumenLibrary"]),
        .testTarget(name: "LumenIngestTests", dependencies: ["LumenIngest"]),
        .testTarget(name: "LumenUITests", dependencies: ["LumenUI"]),
    ],
    cxxLanguageStandard: .cxx20
)
