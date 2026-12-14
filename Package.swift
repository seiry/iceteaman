// swift-tools-version:6.0
import PackageDescription

let languageMode: [SwiftSetting] = [.swiftLanguageMode(.v5)]

let package = Package(
    name: "IceTeaMan",
    platforms: [.macOS(.v13)],
    targets: [
        .target(name: "IceTeaManShared", swiftSettings: languageMode),
        .executableTarget(name: "IceTeaMan", dependencies: ["IceTeaManShared"], swiftSettings: languageMode),
        .executableTarget(name: "IceTeaManHelper", dependencies: ["IceTeaManShared"], swiftSettings: languageMode),
        .testTarget(name: "IceTeaManSharedTests", dependencies: ["IceTeaManShared"]),
    ]
)
