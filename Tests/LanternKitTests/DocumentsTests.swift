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

/// The documents whose paths and `make` targets are held. The Mac pass and the look are records of what was tried: they
/// are not among them.
private func documents(in folder: URL) throws -> [(name: String, text: String)] {
    let docs = try FileManager.default.contentsOfDirectory(
        atPath: folder.appending(path: "docs").path
    )
    .filter { $0.hasSuffix(".md") && $0 != "mac-pass.md" && $0 != "look.md" }
    .sorted().map { "docs/\($0)" }
    return try (docs + ["README.md", "AGENTS.md"]).map {
        ($0, try String(contentsOf: folder.appending(path: $0), encoding: .utf8))
    }
}

/// The text of a document apart from its blocks of code, and the lines of those blocks.
private func blocks(of text: String) -> (prose: String, code: [String]) {
    var prose: [String] = []
    var code: [String] = []
    var isCode = false
    for line in text.components(separatedBy: "\n") {
        let bare = line.trimmingCharacters(in: .whitespaces)
        if bare.hasPrefix("```") {
            isCode.toggle()
        } else if isCode {
            code.append(bare)
        } else {
            prose.append(line)
        }
    }
    return (prose.joined(separator: "\n"), code)
}

/// What stands between backticks.
private func spans(of prose: String) -> [String] {
    prose.matches(of: /`([^`]+)`/).map { String($0.output.1) }
}

/// A path in backticks that begins so is one of the repo, from its root.
private let startsOfAPath = [
    "Sources/", "Tests/", "docs/", "design/", ".factory/", ".claude/", ".github/",
]

/// The paths that a document names and that are not there: those of its links, from its own folder, and those in
/// backticks, from the root. A path with a place to fill in is held up to that place. The run folders are made by a
/// build, and git ignores them.
private func missingPaths(in text: String, of document: String, root: URL) -> [String] {
    let prose = blocks(of: text).prose
    let folder = root.appending(path: document).deletingLastPathComponent()
    func isThere(_ path: String, in folder: URL) -> Bool {
        FileManager.default.fileExists(atPath: folder.appending(path: path).path)
    }
    let links = prose.replacing(/`[^`]+`/, with: "").matches(of: /\]\(([^)\s]+)\)/)
        .map { String($0.output.1) }
        .filter { !$0.hasPrefix("#") && !$0.hasPrefix("mailto:") && !$0.contains("://") }
        .filter { !isThere(String($0.prefix { $0 != "#" }), in: folder) }
    let named = spans(of: prose)
        .filter { span in startsOfAPath.contains { span.hasPrefix($0) } }
        .filter { !$0.hasPrefix(".factory/.runs/") }
        .filter { span in
            let path = span.replacing(/:[0-9]+$/, with: "")
            let parts = path.split(separator: "/")
                .prefix { !$0.contains("<") && !$0.contains("*") }
            return !isThere(parts.joined(separator: "/"), in: root)
        }
    return links + named
}

/// The targets that a Makefile has: those of its rules, and those that `.PHONY` names.
private func targets(ofMakefile text: String) -> Set<String> {
    let lines = text.components(separatedBy: "\n")
    let checks =
        lines.first { $0.hasPrefix("CHECKS :=") }?.split(separator: " ").dropFirst(2) ?? []
    let phony = lines.filter { $0.hasPrefix(".PHONY:") }
        .flatMap { $0.split(separator: " ").dropFirst() }
        .flatMap { $0 == "$(CHECKS)" ? Array(checks) : [$0] }
    let rules = lines.compactMap { $0.prefixMatch(of: /([a-z][a-z0-9-]*):( |$)/)?.output.1 }
    return Set((phony + rules).map { String($0) })
}

/// The targets that a document gives to `make` and that are none: of each command in backticks, and of each line of a
/// block of code that begins with `make`. Options and variables are passed over, and what follows the targets.
private func missingTargets(in text: String, among targets: Set<String>) -> [String] {
    let (prose, code) = blocks(of: text)
    return (spans(of: prose) + code.filter { $0.hasPrefix("make ") }).flatMap { command in
        let words = command.split(whereSeparator: \.isWhitespace)
        guard let make = words.firstIndex(of: "make") else { return [String]() }
        var named: [String] = []
        for word in words[(make + 1)...] where !word.hasPrefix("-") && !word.contains("=") {
            guard let target = word.prefixMatch(of: /[a-z][a-z0-9-]*/) else { break }
            named.append(String(target.output))
            // A sign behind it ends the command.
            if target.output.count < word.count { break }
        }
        return named.filter { !targets.contains($0) }
    }
}

@Test func everyPathInADocumentIsThere() throws {
    let documents = try documents(in: packageFolder)
    #expect(documents.contains { $0.name == "docs/readings.md" })
    for document in documents {
        let missing = missingPaths(in: document.text, of: document.name, root: packageFolder)
        #expect(missing == [], "\(document.name)")
    }
}

@Test func everyMakeTargetInADocumentIsOne() throws {
    let makefile = packageFolder.appending(path: "Makefile")
    let targets = targets(ofMakefile: try String(contentsOf: makefile, encoding: .utf8))
    // The first is named by `.PHONY` through `$(CHECKS)`.
    #expect(targets.isSuperset(of: ["format", "check", "readings", "pictures-from-log"]))
    for document in try documents(in: packageFolder) {
        #expect(missingTargets(in: document.text, among: targets) == [], "\(document.name)")
    }
}

@Test func aPathThatIsNotThereIsFound() throws {
    let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: folder) }
    for file in ["Sources/Loom/Weave.swift", "docs/warp.md"] {
        let url = folder.appending(path: file)
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data().write(to: url)
    }
    let right = """
        [warp](warp.md#threads), [the code](../Sources/Loom/), [out](https://example.com/a.md), [here](#here).
        `Sources/Loom/Weave.swift:12`, `Sources/*/Weave.swift`, `docs/<name>.md`, `.factory/.runs/07-loom/`.
        ```
        `Sources/Loom/Gone.swift` [gone](gone.md)
        ```
        """
    #expect(missingPaths(in: right, of: "docs/loom.md", root: folder) == [])
    let wrong = "[weft](weft.md) and [`warp`](docs/warp.md): `Sources/Loom/Weav.swift`."
    #expect(
        missingPaths(in: wrong, of: "docs/loom.md", root: folder)
            == ["weft.md", "docs/warp.md", "Sources/Loom/Weav.swift"])
}

@Test func aTargetThatIsNotOneIsFound() {
    let targets = targets(
        ofMakefile: """
            CHECKS := lint build
            .PHONY: check weave $(CHECKS)
            DYE := red
            spin:
            check: $(CHECKS)
            """)
    #expect(targets == ["check", "weave", "lint", "build", "spin"])
    let right = """
        `make check`, `make -s weave`, `make weave THREAD=2 spin`, `arch -arm64 make …`, `make`; we make do.
        ```
        make lint build; echo "exit $?"
        ```
        """
    #expect(missingTargets(in: right, among: targets) == [])
    let wrong = """
        `make weft` and `make weave dye`.
        ```
           make THREAD=2 knot
        ```
        """
    #expect(missingTargets(in: wrong, among: targets) == ["weft", "dye", "knot"])
}

/// The files that the comments of a text name, a source or a document, and that are not among these names. A comment
/// is a line that begins with this sign.
private func goneFiles(
    inCommentsOf text: String, sign: String, among names: Set<String>
) -> [String] {
    text.components(separatedBy: "\n")
        .map { $0.trimmingCharacters(in: .whitespaces) }
        .filter { $0.hasPrefix(sign) }
        .flatMap { $0.matches(of: /[A-Za-z0-9_+-]+\.(swift|md)\b/).map { String($0.output.0) } }
        .filter { !names.contains($0) }
}

@Test func noCommentNamesAFileThatIsGone() throws {
    var files = try placesThatAreRead.flatMap { try texts(at: $0, in: packageFolder) }
    var names = Set(try FileManager.default.contentsOfDirectory(atPath: packageFolder.path))
    names.formUnion(files.map { URL(filePath: $0.name).lastPathComponent })
    files.removeAll { file in
        !["Sources/", "Tests/", "Makefile", "Package.swift"].contains { file.name.hasPrefix($0) }
    }
    #expect(files.contains { $0.name == "Makefile" })
    for file in files {
        let sign = file.name == "Makefile" ? "#" : "//"
        #expect(
            goneFiles(inCommentsOf: file.text, sign: sign, among: names) == [], "\(file.name)")
    }
}

@Test func aCommentThatNamesAGoneFileIsFound() {
    // Not in a string of many lines: its lines would be comments of this file.
    let text = [
        "/// As in `Weave.swift` and `design/SPEC.md`, section 4.",
        "    // The rest is in Warp.swift, and in docs/weft.md.",
        "let file = \"Knot.swift\"",
    ].joined(separator: "\n")
    #expect(
        goneFiles(inCommentsOf: text, sign: "//", among: ["Weave.swift", "SPEC.md"])
            == ["Warp.swift", "weft.md"])
}
