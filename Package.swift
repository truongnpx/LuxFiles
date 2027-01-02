// swift-tools-version: 5.9
import PackageDescription

// NOTE: XCTest is shipped with Xcode.app, not the Command Line Tools SDK.
// `swift test` only works when Xcode's SDK is the active toolchain.
// For a runnable smoke check in this environment, use:
//   swift build      # compile the app
//   bash scripts/build_app.sh   # produce dist/LuxFiles.app

let package = Package(
    name: "LuxFiles",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "LuxFiles",
            path: "Sources/LuxFiles",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("UniformTypeIdentifiers"),
                .linkedFramework("DiskArbitration"),
                // SwiftPM records the deployment target (14.0) as the SDK version in
                // LC_BUILD_VERSION, which makes macOS 26+ run the app in layout
                // compatibility mode (clicks offset by the toolbar height). Record the
                // real SDK version so SwiftUI uses the native layout and hit-testing.
                .unsafeFlags([
                    "-Xlinker", "-platform_version",
                    "-Xlinker", "macos",
                    "-Xlinker", "14.0",
                    "-Xlinker", "27.3"
                ])
            ]
        ),
        .testTarget(
            name: "LuxFilesTests",
            dependencies: ["LuxFiles"],
            path: "Tests/LuxFilesTests"
        )
    ]
)
