// swift-tools-version: 6.2
import PackageDescription

// Probes: small programs that try, on a real Mac, what the app will rely on.
// They are evidence, not part of the app: `make check` does not build them.
let package = Package(
    name: "probes",
    platforms: [.macOS("27.0")],
    targets: [
        .target(name: "ProbeKit"),
        .executableTarget(name: "readings", dependencies: ["ProbeKit"]),
        .executableTarget(name: "cost", dependencies: ["ProbeKit"]),
        .executableTarget(name: "scan"),
        .executableTarget(name: "look"),
    ],
    swiftLanguageModes: [.v5]
)
