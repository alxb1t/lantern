// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "lantern",
    platforms: [.macOS("27.0")],
    targets: [
        // All that has no looks: what is read from the Mac, what is kept of it, and the rules.
        .target(name: "LanternKit"),
        // The pretend Mac: the readers as a test fills them. The app never links it.
        .target(name: "LanternPretend", dependencies: ["LanternKit"]),
        // `make readings`: every value that the app will show, printed once. It is no part of the app.
        .executableTarget(name: "readings", dependencies: ["LanternKit"]),
        // `make engine`: the engine by itself. In the app it runs inside the app's own process.
        .executableTarget(name: "engine", dependencies: ["LanternKit"]),
        // `make cost`: what the engine costs, measured while it runs by itself.
        .executableTarget(name: "cost", dependencies: ["LanternKit"]),
        .testTarget(name: "LanternKitTests", dependencies: ["LanternKit", "LanternPretend"]),
    ]
)
