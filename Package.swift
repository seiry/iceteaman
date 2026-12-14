// swift-tools-version:6.0
import PackageDescription

let languageMode: [SwiftSetting] = [.swiftLanguageMode(.v5)]

let package = Package(
    name: "Doppio",
    platforms: [.macOS(.v13)],
    targets: [
        .target(name: "DoppioShared", swiftSettings: languageMode),
        .executableTarget(name: "Doppio", dependencies: ["DoppioShared"], swiftSettings: languageMode),
        .executableTarget(name: "DoppioHelper", dependencies: ["DoppioShared"], swiftSettings: languageMode),
        .testTarget(name: "DoppioSharedTests", dependencies: ["DoppioShared"]),
    ]
)
