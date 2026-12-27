// swift-tools-version: 5.9
import PackageDescription

var targets: [Target] = [
    // Pure logic: no AppKit, so it can be built and tested anywhere.
    .target(name: "BoopCore"),
    .testTarget(name: "BoopCoreTests", dependencies: ["BoopCore"]),
]

#if os(macOS)
targets.append(.executableTarget(name: "Boop", dependencies: ["BoopCore"]))
#endif

let package = Package(name: "Boop", platforms: [.macOS(.v13)], targets: targets)
