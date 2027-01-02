import Foundation
import Testing

// Which target depends on which, read from the text of Package.swift: the manifest is the only place that says it.

/// A target as the manifest writes it: its name, and the targets it depends on.
private struct Target {
    /// The word of its call: `target` for a library, `executableTarget` or `testTarget`.
    let kind: Substring
    let name: Substring
    let dependencies: [Substring]
}

/// The targets of a manifest, each read from its own call alone, without the comments.
private func targets(of manifest: String) -> [Target] {
    let code = manifest.replacing(/\/\/[^\n]*/, with: "")
    return code.matches(of: /\.(target|executableTarget|testTarget)\(/).compactMap { call in
        // To the bracket that closes the call.
        var open = 1
        let words = code[call.range.upperBound...].prefix { character in
            open += character == "(" ? 1 : character == ")" ? -1 : 0
            return open > 0
        }
        guard let name = words.firstMatch(of: /name:\s*"([^"]*)"/)?.1 else { return nil }
        let list = words.firstMatch(of: /dependencies:\s*\[([^\]]*)\]/)?.1 ?? ""
        return Target(
            kind: call.1, name: name,
            dependencies: list.matches(of: /"([^"]*)"/).map(\.1))
    }
}

private func targetsOfThePackage() throws -> [Target] {
    targets(
        of: try String(
            contentsOf: packageFolder.appending(path: "Package.swift"), encoding: .utf8))
}

/// Plan 17: the app holds no code that only a command line program runs, and what acts outside it lies in a library of
/// its own, which the program that draws the pictures does not link.
@Test func theAppAndThePicturesLinkWhatIsTheirsAlone() throws {
    let targets = try targetsOfThePackage()
    let app = try #require(targets.first { $0.name == "app" })
    let pictures = try #require(targets.first { $0.name == "pictures" })

    #expect(app.dependencies == ["LanternKit", "LanternLook", "LanternOutside"])
    #expect(pictures.dependencies == ["LanternKit", "LanternLook", "LanternPretend"])
    // A library that depended on the tools would hand them on to whoever links the library.
    let libraries = targets.filter { $0.kind == "target" }
    #expect(libraries.contains { $0.name == "LanternTools" })
    #expect(libraries.filter { $0.dependencies.contains("LanternTools") }.map(\.name) == [])
}

/// The reader of the manifest, on a text of its own.
@Test func aTargetIsReadFromItsOwnCall() {
    let read = targets(
        of: """
            // .target(name: "Gone"),
            .target(name: "Loom"),
            .executableTarget(
                name: "weave", dependencies: ["Loom", "Spool"], exclude: ["Info.plist"]),
            """)

    #expect(read.map(\.name) == ["Loom", "weave"])
    #expect(read.map(\.kind) == ["target", "executableTarget"])
    #expect(read.map(\.dependencies) == [[], ["Loom", "Spool"]])
}
