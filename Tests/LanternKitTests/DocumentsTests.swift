import Foundation
import Testing

// What the documents and the comments say of the repo is held here against the repo. They are read as text.

/// The places that were moved or removed: no file names one any more. Each is put together from parts, so that this file
/// does not name it (plan 18).
private let placesThatAreGone = [
    "docs/" + "design", "docs/" + "sources.md", "docs/" + "probes", "probe" + ".yml",
]

/// What is read for such a name: the code, the documents and what builds them. The plans are a record and keep theirs.
private let placesThatAreRead = [
    "Sources", "Tests", "docs", "design", ".claude", ".github",
    "Makefile", "Package.swift", "AGENTS.md", "README.md", ".factory/brief.md",
]

/// What a machine keeps of its own below `.claude`: no part of the repo, and it may name anything.
private let keptByOneMachine: Set<Substring> = ["settings.local.json", "worktrees"]

/// Every file of text at a place of a folder, or below it, by its path from that folder. What is hidden below the place,
/// such as a cache, is not read, nor what one machine keeps, nor a file that is no UTF-8 text, such as a picture.
private func texts(at place: String, in folder: URL) throws -> [(name: String, text: String)] {
    var isFolder: ObjCBool = false
    let path = folder.appending(path: place).path
    guard FileManager.default.fileExists(atPath: path, isDirectory: &isFolder) else { return [] }
    let names =
        isFolder.boolValue
        ? try FileManager.default.subpathsOfDirectory(atPath: path)
            .filter { name in
                !name.split(separator: "/").contains {
                    $0.hasPrefix(".") || keptByOneMachine.contains($0)
                }
            }
            .sorted().map { "\(place)/\($0)" }
        : [place]
    return try names.compactMap { name in
        let file = folder.appending(path: name)
        guard try file.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile == true,
            let text = String(data: try Data(contentsOf: file), encoding: .utf8)
        else { return nil }
        return (name, text)
    }
}

/// Where a file of a folder names a place that is gone, as `file: place`.
private func namesOfGonePlaces(at place: String, in folder: URL) throws -> [String] {
    try texts(at: place, in: folder).flatMap { file in
        placesThatAreGone.filter { file.text.contains($0) }.map { "\(file.name): \($0)" }
    }
}

@Test func noFileNamesAPlaceThatIsGone() throws {
    for place in placesThatAreRead {
        // A place that is not there would be read as one that names nothing.
        #expect(try !texts(at: place, in: packageFolder).isEmpty, "\(place)")
        #expect(try namesOfGonePlaces(at: place, in: packageFolder) == [], "\(place)")
    }
}

@Test func aNameOfAGonePlaceIsFound() throws {
    let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: folder) }
    let old = "docs/" + "design"
    let files: [String: Data] = [
        "Sources/Loom/Weave.swift": Data("// The weave: `\(old)/SPEC.md`.\n".utf8),
        "Sources/Loom/Warp.swift": Data("// The warp: `design/SPEC.md`.\n".utf8),
        "Sources/.build/Weave.swift": Data(old.utf8),
        "Sources/settings.local.json": Data(old.utf8),
        "Sources/Loom/weave.png": Data([0xFF, 0xFE]) + Data(old.utf8),
        "Makefile": Data("DESIGN := \(old)\n".utf8),
    ]
    for (name, data) in files {
        let file = folder.appending(path: name)
        try FileManager.default.createDirectory(
            at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: file)
    }
    #expect(
        try namesOfGonePlaces(at: "Sources", in: folder) == ["Sources/Loom/Weave.swift: \(old)"])
    #expect(try namesOfGonePlaces(at: "Makefile", in: folder) == ["Makefile: \(old)"])
}
