// swift-tools-version:5.10
import PackageDescription

// Note: the GAdd app is built by Xcode (see project.yml). This Package.swift
// only describes the pure-Swift parser core and its unit tests so that
// `swift test` works without needing a full Xcode toolchain.
let package = Package(
    name: "GAddCore",
    platforms: [.macOS(.v14)],
    targets: [
        .target(
            name: "GAddCore",
            path: "GAdd",
            sources: ["Parsing/ParsedEvent.swift", "Parsing/LocalParser.swift", "Calendar/RRuleMapper.swift"]
        ),
        .testTarget(
            name: "GAddTests",
            dependencies: ["GAddCore"],
            path: "Tests/GAddTests"
        )
    ]
)
