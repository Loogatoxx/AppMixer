// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "AppMixer",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "AppMixer",
            path: "Sources/AppMixer",
            swiftSettings: [
                .unsafeFlags(["-parse-as-library"])
            ]
        )
    ]
)
