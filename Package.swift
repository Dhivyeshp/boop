// swift-tools-version: 5.9
import PackageDescription

let targets: [Target] = [
    // Pure logic: no AppKit, so it can be built and tested anywhere.
    .target(name: "BoopCore"),
    .testTarget(name: "BoopCoreTests", dependencies: ["BoopCore"]),
]

let package = Package(name: "Boop", platforms: [.macOS(.v13)], targets: targets)
