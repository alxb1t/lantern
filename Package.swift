// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "lantern",
    platforms: [.macOS("27.0")],
    targets: [
        // All that has no looks: what is read from the Mac, what is kept of it, and the rules.
        .target(name: "LanternKit"),
        // What is seen: the tokens and the drawings of the design, the icon in the menu bar, the screens.
        .target(name: "LanternLook", dependencies: ["LanternKit"]),
        // The app: `make app` puts it into a bundle, with its Info.plist and its icon.
        .executableTarget(
            name: "app", dependencies: ["LanternKit", "LanternLook"], exclude: ["Info.plist"]),
        // The pretend Mac: the readers as a test fills them. The app never links it.
        .target(name: "LanternPretend", dependencies: ["LanternKit"]),
        // `make readings`: every value that the app will show, printed once. It is no part of the app.
        .executableTarget(name: "readings", dependencies: ["LanternKit"]),
        // `make services`: the services of this Mac by group, and those that fail. It is no part of the app.
        .executableTarget(name: "services", dependencies: ["LanternKit"]),
        // `make health`: the five values of the health of this Mac with their states. It is no part of the app.
        .executableTarget(name: "health", dependencies: ["LanternKit"]),
        // `make disk`: the places of this Mac that fill up, those that macOS does not guard, set against `du`.
        .executableTarget(name: "disk", dependencies: ["LanternKit"]),
        // `make engine`: the engine by itself. In the app it runs inside the app's own process.
        .executableTarget(name: "engine", dependencies: ["LanternKit"]),
        // `make cost`: what the engine costs, measured while it runs by itself.
        .executableTarget(name: "cost", dependencies: ["LanternKit"]),
        // `make peak`: busy loops make a real peak, and it is printed with its processes. No part of the app.
        .executableTarget(name: "peak", dependencies: ["LanternKit"]),
        // `make pictures`: each screen drawn into a file, to be laid beside its frame of the design. It shows pretend states.
        .executableTarget(
            name: "pictures", dependencies: ["LanternKit", "LanternLook", "LanternPretend"]),
        .testTarget(name: "LanternKitTests", dependencies: ["LanternKit", "LanternPretend"]),
        .testTarget(
            name: "LanternLookTests",
            dependencies: ["LanternKit", "LanternLook", "LanternPretend"]),
    ]
)
