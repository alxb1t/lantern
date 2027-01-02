// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "lantern",
    platforms: [.macOS("27.0")],
    targets: [
        // All that has no looks: what is read from the Mac, what is kept of it, and the rules.
        .target(name: "LanternKit"),
        // The bodies of the command line programs: the report of the readings, the check of the disk, what the engine
        // and the app cost, the peak and its loops, and the engine's lines. The app never links it: what only a program
        // runs goes here.
        .target(name: "LanternTools", dependencies: ["LanternKit"]),
        // What is seen: the tokens and the drawings of the design, the icon in the menu bar, the screens.
        .target(name: "LanternLook", dependencies: ["LanternKit"]),
        // All that acts outside the app: Finder, the clipboard and System Settings, the login item, the notifications, the
        // Dock and the other things that macOS is told or asked, the port of the one copy, and the app's delegate. A new
        // thing that does goes here. `pictures` does not link it.
        .target(name: "LanternOutside", dependencies: ["LanternKit", "LanternLook"]),
        // The app: `make app` puts it into a bundle, with its Info.plist and its icon.
        .executableTarget(
            name: "app", dependencies: ["LanternKit", "LanternLook", "LanternOutside"],
            exclude: ["Info.plist"]),
        // The pretend Mac: the readers as a test fills them. The app never links it.
        .target(name: "LanternPretend", dependencies: ["LanternKit"]),
        // `make readings`: every value that the app will show, printed once. It is no part of the app.
        .executableTarget(name: "readings", dependencies: ["LanternKit", "LanternTools"]),
        // `make disk`: the places of this Mac that fill up, those that macOS does not guard, set against `du`.
        .executableTarget(name: "disk", dependencies: ["LanternKit", "LanternTools"]),
        // `make engine`: the engine by itself. In the app it runs inside the app's own process.
        .executableTarget(name: "engine", dependencies: ["LanternKit", "LanternTools"]),
        // `make cost`: what the engine costs, measured while it runs by itself.
        .executableTarget(name: "cost", dependencies: ["LanternKit", "LanternTools"]),
        // `make peak`: busy loops make a real peak, and it is printed with its processes. No part of the app.
        .executableTarget(name: "peak", dependencies: ["LanternKit", "LanternTools"]),
        // `make pictures`: each screen drawn into a file, to be laid beside its frame of the design. It shows pretend states.
        .executableTarget(
            name: "pictures", dependencies: ["LanternKit", "LanternLook", "LanternPretend"]),
        .testTarget(
            name: "LanternKitTests", dependencies: ["LanternKit", "LanternTools", "LanternPretend"]),
        .testTarget(
            name: "LanternLookTests",
            dependencies: ["LanternKit", "LanternLook", "LanternOutside", "LanternPretend"]),
    ]
)
