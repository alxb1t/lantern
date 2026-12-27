// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "lantern",
    platforms: [.macOS("27.0")],
    targets: [
        // All that has no looks: what is read from the Mac, what is kept of it, and the rules.
        .target(name: "LanternKit"),
        .testTarget(name: "LanternKitTests", dependencies: ["LanternKit"]),
    ]
)
