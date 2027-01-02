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

/// The paths that a document names and that are not there: those of its links and of its pictures, from its own folder,
/// and those in backticks, from the root. A path with a place to fill in is held up to that place. The run folders are made by a
/// build, and git ignores them.
private func missingPaths(in text: String, of document: String, root: URL) -> [String] {
    let prose = blocks(of: text).prose
    let folder = root.appending(path: document).deletingLastPathComponent()
    func isThere(_ path: String, in folder: URL) -> Bool {
        FileManager.default.fileExists(atPath: folder.appending(path: path).path)
    }
    let text = prose.replacing(/`[^`]+`/, with: "")
    // A picture with its width is written as HTML, and its path stands in `src`.
    let targets =
        text.matches(of: /\]\(([^)\s]+)\)/).map { String($0.output.1) }
        + text.matches(of: /\bsrc="([^"]*)"/).map { String($0.output.1) }
    let links =
        targets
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

/// The targets that `.PHONY` names, `$(CHECKS)` put in.
private func phonyTargets(ofMakefile text: String) -> [String] {
    let lines = text.components(separatedBy: "\n")
    let checksLine = lines.first { $0.hasPrefix("CHECKS :=") } ?? ""
    let checks: [String] = checksLine.split(separator: " ").dropFirst(2).map { String($0) }
    var targets: [String] = []
    for line in lines where line.hasPrefix(".PHONY:") {
        for word in line.split(separator: " ").dropFirst() {
            targets += word == "$(CHECKS)" ? checks : [String(word)]
        }
    }
    return targets
}

/// The targets that a Makefile has: those of its rules, and those that `.PHONY` names.
private func targets(ofMakefile text: String) -> Set<String> {
    let rules = text.components(separatedBy: "\n")
        .compactMap { $0.prefixMatch(of: /([a-z][a-z0-9-]*):( |$)/)?.output.1 }
    return Set(phonyTargets(ofMakefile: text) + rules.map { String($0) })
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
        <img src="warp.md" width="300"> <img src="https://example.com/a.png">
        ```
        `Sources/Loom/Gone.swift` [gone](gone.md)
        ```
        """
    #expect(missingPaths(in: right, of: "docs/loom.md", root: folder) == [])
    let wrong = """
        [weft](weft.md) and [`warp`](docs/warp.md): `Sources/Loom/Weav.swift`.
        <img width="300" src="knot.png" alt="a knot">
        """
    #expect(
        missingPaths(in: wrong, of: "docs/loom.md", root: folder)
            == ["weft.md", "docs/warp.md", "knot.png", "Sources/Loom/Weav.swift"])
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

/// The tables of a document, each with the cells of its head and of its rows.
private func tables(of text: String) -> [(head: [String], rows: [[String]])] {
    var tables: [(head: [String], rows: [[String]])] = []
    var isInTable = false
    for line in blocks(of: text).prose.components(separatedBy: "\n") {
        guard line.hasPrefix("|") else {
            isInTable = false
            continue
        }
        let cells = line.split(separator: "|", omittingEmptySubsequences: false)
            .dropFirst().dropLast().map { $0.trimmingCharacters(in: .whitespaces) }
        if !isInTable {
            tables.append((cells, []))
        } else if !cells.allSatisfy({ $0.allSatisfy { "-:".contains($0) } }) {
            tables[tables.count - 1].rows.append(cells)
        }
        isInTable = true
    }
    return tables
}

/// Each folder at these places of a folder and below them, as `Sources/Loom/`. What is hidden is not among them.
private func folders(at places: [String], in root: URL) throws -> [String] {
    try places.flatMap { place in
        let below = try FileManager.default.subpathsOfDirectory(
            atPath: root.appending(path: place).path
        )
        .filter { name in !name.split(separator: "/").contains { $0.hasPrefix(".") } }
        .filter { name in
            var isFolder: ObjCBool = false
            let path = root.appending(path: "\(place)/\(name)").path
            return FileManager.default.fileExists(atPath: path, isDirectory: &isFolder)
                && isFolder.boolValue
        }
        return ["\(place)/"] + below.sorted().map { "\(place)/\($0)/" }
    }
}

/// What a code map has no line for. A folder stands in backticks by its whole path, a target of make as `make` and its
/// name, and a target of the package in the first cell of a row, so that `app` is not found in another name.
private func missingFromTheMap(
    _ map: String, folders: [String], make: [String], targets: [String]
) -> [String] {
    let named = Set(spans(of: blocks(of: map).prose))
    let first = Set(tables(of: map).flatMap { $0.rows.compactMap(\.first) })
    var missing = folders.filter { !named.contains($0) }
    missing += make.map { "make \($0)" }.filter { !named.contains($0) }
    missing += targets.filter { !first.contains("`\($0)`") }
    return missing
}

private func theCodeMap() throws -> String {
    try String(contentsOf: packageFolder.appending(path: "docs/code-map.md"), encoding: .utf8)
}

@Test func everyFolderIsInTheCodeMap() throws {
    let folders = try folders(at: ["Sources", "Tests"], in: packageFolder)
    #expect(folders.contains("Sources/LanternKit/Mac/"))
    #expect(
        try missingFromTheMap(theCodeMap(), folders: folders, make: [], targets: []) == [])
}

@Test func everyTargetOfThePackageIsInTheCodeMap() throws {
    let targets = try targetsOfThePackage().map { String($0.name) }
    #expect(targets.contains("app") && targets.contains("LanternKitTests"))
    #expect(
        try missingFromTheMap(theCodeMap(), folders: [], make: [], targets: targets) == [])
}

@Test func everyPhonyTargetOfTheMakefileIsInTheCodeMap() throws {
    let makefile = packageFolder.appending(path: "Makefile")
    let make = phonyTargets(ofMakefile: try String(contentsOf: makefile, encoding: .utf8))
    #expect(make.contains("check") && make.contains("tests"))
    #expect(try missingFromTheMap(theCodeMap(), folders: [], make: make, targets: []) == [])
}

@Test func aThingThatTheCodeMapLeavesOutIsFound() throws {
    let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: root) }
    for folder in ["Sources/Loom/Warp", "Sources/app", "Sources/.build"] {
        try FileManager.default.createDirectory(
            at: root.appending(path: folder), withIntermediateDirectories: true)
    }
    let folders = try folders(at: ["Sources"], in: root)
    #expect(folders == ["Sources/", "Sources/Loom/", "Sources/Loom/Warp/", "Sources/app/"])
    let map = """
        `Sources/`, `Sources/Loom/Warp/`, `make weave`.

        | target | what it is |
        |---|---|
        | `Loom` | what `app` is made of |
        """
    #expect(
        missingFromTheMap(
            map, folders: folders, make: ["weave", "spin"], targets: ["Loom", "app"])
            == ["Sources/Loom/", "Sources/app/", "make spin", "app"])
}

/// What a document names in a column *shown by* and is neither a path that is there nor a test.
private func missingProofs(in text: String, tests: Set<String>, root: URL) -> [String] {
    tables(of: text).flatMap { table -> [String] in
        guard let column = table.head.firstIndex(of: "shown by") else { return [] }
        return table.rows.flatMap { column < $0.count ? spans(of: $0[column]) : [] }
    }
    .filter {
        !tests.contains($0)
            && !FileManager.default.fileExists(atPath: root.appending(path: $0).path)
    }
}

@Test func everyTestThatADocumentNamesIsThere() throws {
    let tests = Set(
        try texts(at: "Tests", in: packageFolder).flatMap { file in
            file.text.matches(of: /\bfunc ([A-Za-z0-9_]+)/).map { String($0.output.1) }
        })
    #expect(tests.contains("noFileNamesAPlaceThatIsGone"))
    let documents = try documents(in: packageFolder)
    let architecture = try #require(documents.first { $0.name == "docs/architecture.md" })
    #expect(tables(of: architecture.text).contains { $0.head.contains("shown by") })
    for document in documents {
        let missing = missingProofs(in: document.text, tests: tests, root: packageFolder)
        #expect(missing == [], "\(document.name)")
    }
}

@Test func aTestThatIsNotThereIsFound() {
    let text = """
        | rule | shown by |
        |---|---|
        | `notAsked` | `theLoomWeaves`, `theLoomSpins` |
        | no proof | no test, `Package.swift`, `Loom.swift` |

        | a | b |
        |---|---|
        | `gone` | `gone` |
        """
    #expect(
        missingProofs(in: text, tests: ["theLoomWeaves"], root: packageFolder)
            == ["theLoomSpins", "Loom.swift"])
}

/// The lines of a document that are too wide, by their number: over 120 columns, and over 80 in a block of code, such
/// as a diagram (plan 18, D15). A row of a table may be longer.
private func tooWide(in text: String) -> [Int] {
    var isCode = false
    return text.components(separatedBy: "\n").enumerated().compactMap { number, line in
        if line.trimmingCharacters(in: .whitespaces).hasPrefix("```") {
            isCode.toggle()
            return nil
        }
        let isTooWide =
            isCode
            ? line.count > 80
            : line.count > 120 && !line.trimmingCharacters(in: .whitespaces).hasPrefix("|")
        return isTooWide ? number + 1 : nil
    }
}

@Test func noLineOfADocumentIsTooWide() throws {
    // The steps of a release are commands to be copied whole, and older than the rule.
    for document in try documents(in: packageFolder)
    where document.name.hasPrefix("docs/") && document.name != "docs/release.md" {
        #expect(tooWide(in: document.text) == [], "\(document.name)")
    }
}

@Test func aLineThatIsTooWideIsFound() {
    let wide = String(repeating: "a", count: 121)
    let diagram = String(repeating: "-", count: 81)
    let text = [wide, "| \(wide) |", "```", diagram, "```", diagram].joined(separator: "\n")
    #expect(tooWide(in: text) == [1, 4])
}

/// The constants that a Swift text declares with `static let`: each name with its value as the code writes it, its line
/// breaks and spaces made one. A value that brackets hold open goes on over the lines that follow.
private func constants(in code: String) -> [(name: String, value: String)] {
    var constants: [(name: String, value: String)] = []
    var open: (name: String, value: String)?
    for line in code.components(separatedBy: "\n") {
        let bare = line.trimmingCharacters(in: .whitespaces)
        if open != nil {
            open?.value += " " + bare
        } else if !bare.hasPrefix("//"),
            let found = bare.firstMatch(of: /\bstatic let ([A-Za-z0-9_]+)(?::[^=]+)? =(.*)/)
        {
            open = (String(found.output.1), String(found.output.2))
        }
        guard let one = open, !madeOne(one.value).isEmpty,
            one.value.filter({ "([{".contains($0) }).count
                <= one.value.filter({ ")]}".contains($0) }).count
        else { continue }
        constants.append((one.name, madeOne(one.value)))
        open = nil
    }
    return constants
}

/// A text with its line breaks and spaces made one.
private func madeOne(_ text: String) -> String {
    text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
}

/// Where the tables of a document do not say of the limits what the code does. A table with the columns *name* and
/// *value* holds limits: those of `limits`, each of which has one row, or with a column *file* those of the file that a
/// row names.
private func limitFaults(
    limits: String, document: String, file: (String) -> String?
) -> [String] {
    var faults: [String] = []
    var rows: [String: [String]] = [:]
    var elsewhere: Set<String> = []
    for table in tables(of: document) {
        guard let nameColumn = table.head.firstIndex(of: "name"),
            let valueColumn = table.head.firstIndex(of: "value")
        else { continue }
        let fileColumn = table.head.firstIndex(of: "file")
        for row in table.rows {
            func span(_ column: Int) -> String? {
                column < row.count ? spans(of: row[column]).first : nil
            }
            guard let name = span(nameColumn), let value = span(valueColumn).map(madeOne) else {
                faults.append("a row without a name or a value: \(row.joined(separator: " | "))")
                continue
            }
            guard let fileColumn else {
                rows[name, default: []].append(value)
                continue
            }
            guard let path = span(fileColumn), let code = file(path) else {
                faults.append("\(name) names no file that is there")
                continue
            }
            if !elsewhere.insert("\(path) \(name)").inserted {
                faults.append("\(name) of \(path) has two rows")
            }
            let found = constants(in: code).filter { $0.name == name }.map(\.value)
            if found.isEmpty {
                faults.append("\(path) has no \(name)")
            } else if !found.contains(value) {
                faults.append("\(name) of \(path) is \(found[0]), and \(value) in its row")
            }
        }
    }
    let kept = constants(in: limits)
    for limit in kept {
        let values = rows[limit.name] ?? []
        if values.isEmpty {
            faults.append("\(limit.name) has no row")
        } else if values.count > 1 {
            faults.append("\(limit.name) has \(values.count) rows")
        } else if values[0] != limit.value {
            faults.append("\(limit.name) is \(limit.value), and \(values[0]) in its row")
        }
    }
    let names = Set(kept.map(\.name))
    faults += rows.keys.filter { !names.contains($0) }.sorted()
        .map { "\($0) has a row, and is no limit" }
    return faults
}

@Test func everyLimitHasOneRow() throws {
    func text(_ path: String) -> String? {
        try? String(contentsOf: packageFolder.appending(path: path), encoding: .utf8)
    }
    let limits = try #require(text("Sources/LanternKit/Rules/Limits.swift"))
    let document = try #require(text("docs/limits.md"))
    // One whose value is on many lines, and a table of those that are kept elsewhere.
    #expect(constants(in: limits).contains { $0.name == "givingWay" && $0.value.hasSuffix("]") })
    #expect(tables(of: document).contains { $0.head.contains("file") && !$0.rows.isEmpty })
    #expect(limitFaults(limits: limits, document: document, file: text) == [])
}

/// The limits of an invented loom, and the table that says them.
private let loomLimits = """
    enum Limits {
        // A comment: static let threads = 9
        static let threads = 3
        package static let pause = Duration.seconds(60 * 5)
        static let steps: [Step] = [
            Step(at: .seconds(1)),
            Step(at: .seconds(2)),
        ]
    }
    """
private let loomRows = [
    "| name | value |",
    "|---|---|",
    "| `threads` | `3` |",
    "| `pause` | `Duration.seconds(60 * 5)` |",
    "| `steps` | `[ Step(at: .seconds(1)), Step(at: .seconds(2)), ]` |",
]

private func loomFaults(_ limits: String = loomLimits, _ rows: [String] = loomRows) -> [String] {
    limitFaults(limits: limits, document: rows.joined(separator: "\n")) {
        $0 == "Sources/Loom/Warp.swift" ? "struct Warp {\n    static let ends = 0...40\n}" : nil
    }
}

@Test func aLimitThatIsChangedIsFound() {
    #expect(loomFaults() == [])
    #expect(
        loomFaults(loomLimits.replacing("threads = 3", with: "threads = 4"))
            == ["threads is 4, and 3 in its row"])
    #expect(loomFaults(loomLimits.replacing(".seconds(2)", with: ".seconds(3)")).count == 1)
}

@Test func aLimitThatIsAddedOrRemovedIsFound() {
    let added = loomLimits.replacing("threads = 3", with: "threads = 3\n    static let knots = 2")
    #expect(loomFaults(added) == ["knots has no row"])
    let removed = loomLimits.replacing("    static let threads = 3\n", with: "")
    #expect(loomFaults(removed) == ["threads has a row, and is no limit"])
}

@Test func aRowThatStandsTwiceIsFound() {
    #expect(loomFaults(loomLimits, loomRows + ["| `threads` | `3` |"]) == ["threads has 2 rows"])
}

@Test func aLimitThatIsKeptElsewhereIsHeldToItsFile() {
    func elsewhere(_ rows: String...) -> [String] {
        loomFaults(loomLimits, loomRows + ["", "| name | value | file |", "|---|---|---|"] + rows)
    }
    let right = "| `ends` | `0...40` | `Sources/Loom/Warp.swift` |"
    #expect(elsewhere(right) == [])
    #expect(elsewhere(right, right) == ["ends of Sources/Loom/Warp.swift has two rows"])
    #expect(
        elsewhere("| `ends` | `0...41` | `Sources/Loom/Warp.swift` |")
            == ["ends of Sources/Loom/Warp.swift is 0...40, and 0...41 in its row"])
    #expect(
        elsewhere("| `weft` | `1` | `Sources/Loom/Warp.swift` |")
            == ["Sources/Loom/Warp.swift has no weft"])
    #expect(
        elsewhere("| `ends` | `0...40` | `Sources/Loom/Weft.swift` |")
            == ["ends names no file that is there"])
}

/// The decisions of a document whose source is not there: a cell of a column *source* is `plan 07, D1` or `brief, Q3`,
/// and the file of that plan, or the brief, has a row that begins with that number. `text` gives the text of that file.
private func decisionFaults(in document: String, text: (_ plan: String?) -> String?) -> [String] {
    tables(of: document).flatMap { table -> [String] in
        guard let column = table.head.firstIndex(of: "source") else { return [] }
        return table.rows.compactMap { row in
            let source = column < row.count ? row[column] : ""
            guard
                let found = source.wholeMatch(of: /plan ([0-9]{2}), (D[0-9]+)|brief, ([QA][0-9]+)/),
                let number = found.output.2 ?? found.output.3,
                let file = text(found.output.1.map { String($0) }),
                file.contains("\n| \(number) |")
            else { return "no source \"\(source)\": \(row.first ?? "")" }
            return nil
        }
    }
}

@Test func everyDecisionHasItsSource() throws {
    let factory = packageFolder.appending(path: ".factory")
    let plans = factory.appending(path: "iterations")
    let names = try FileManager.default.contentsOfDirectory(atPath: plans.path)
    let document = try String(
        contentsOf: packageFolder.appending(path: "docs/decisions.md"), encoding: .utf8)
    #expect(tables(of: document).contains { $0.head.contains("source") && !$0.rows.isEmpty })
    let faults = decisionFaults(in: document) { plan in
        guard let plan else {
            return try? String(contentsOf: factory.appending(path: "brief.md"), encoding: .utf8)
        }
        return names.first { $0.hasPrefix("\(plan)-") }.flatMap {
            try? String(contentsOf: plans.appending(path: $0), encoding: .utf8)
        }
    }
    #expect(faults == [])
}

@Test func aDecisionWithoutItsSourceIsFound() {
    let document = """
        | decision | source |
        |---|---|
        | weaves | plan 07, D1 |
        | spins | brief, A2 |
        | dyes | plan 07, D9 |
        | knots | plan 08, D1 |
        | mends | the loom |
        """
    let faults = decisionFaults(in: document) { plan in
        switch plan {
        case "07": "\n| D1 | weaves |\n"
        case nil: "\n| A2 | spins |\n"
        default: nil
        }
    }
    #expect(
        faults == [
            "no source \"plan 07, D9\": dyes", "no source \"plan 08, D1\": knots",
            "no source \"the loom\": mends",
        ])
}

/// The documents that `docs/` holds, beside the folder of the README's pictures (plan 18, D2).
private let documentsOfDocs = [
    "README.md", "architecture.md", "code-map.md", "decisions.md", "extending.md",
    "how-it-works.md",
    "limits.md", "readings.md", "release.md", "security.md", "testing.md",
]

/// The records of what was tried on a Mac. They go before the tag, on the MacBook: they may be there or not (D4).
private let recordsOfDocs: Set<String> = ["mac-pass.md", "look.md"]

/// What `docs/` lacks, and what it holds and should not.
private func docsFaults(_ names: [String]) -> [String] {
    let due = Set(documentsOfDocs + ["pictures"])
    return due.subtracting(names).sorted().map { "\($0) is not there" }
        + Set(names).subtracting(due.union(recordsOfDocs)).sorted()
        .map { "\($0) should not be there" }
}

/// The names of a folder, but for what is hidden.
private func names(of folder: String) throws -> [String] {
    try FileManager.default.contentsOfDirectory(
        atPath: packageFolder.appending(path: folder).path
    )
    .filter { !$0.hasPrefix(".") }.sorted()
}

@Test func docsHoldsTheDocumentsAndNothingElse() throws {
    #expect(try docsFaults(names(of: "docs")) == [])
}

@Test func aDocumentThatIsMissingOrTooManyIsFound() {
    let right = documentsOfDocs + ["pictures"]
    #expect(docsFaults(right) == [])
    #expect(docsFaults(right + ["mac-pass.md", "look.md"]) == [])
    #expect(
        docsFaults(right.filter { $0 != "limits.md" } + ["sources.md"])
            == ["limits.md is not there", "sources.md should not be there"])
}

/// The documents that the map of `docs/` does not link.
private func notLinked(in map: String) -> [String] {
    let links = Set(
        blocks(of: map).prose.matches(of: /\]\(([^)\s#]+)(#[^)\s]*)?\)/)
            .map { String($0.output.1) })
    return documentsOfDocs.filter { $0 != "README.md" && !links.contains($0) }
}

@Test func theMapOfTheDocumentsLinksEachOfThem() throws {
    let map = packageFolder.appending(path: "docs/README.md")
    #expect(try notLinked(in: String(contentsOf: map, encoding: .utf8)) == [])
}

@Test func aDocumentThatTheMapDoesNotLinkIsFound() {
    let map = documentsOfDocs.filter { $0 != "limits.md" }
        .map { "[\($0)](\($0)#here)" }.joined(separator: " ")
    #expect(notLinked(in: map + " `limits.md`") == ["limits.md"])
}

/// The names that `README_PICTURES` of a Makefile lists, over as many lines as it goes on.
private func readmePictures(ofMakefile text: String) -> [String] {
    let lines = text.replacing("\\\n", with: " ").components(separatedBy: "\n")
    let line = lines.first { $0.hasPrefix("README_PICTURES :=") } ?? ""
    return line.split(whereSeparator: \.isWhitespace).dropFirst(2).map { String($0) }
}

/// Where the list of the Makefile, the files of the folder of the pictures and what the README shows do not agree.
private func pictureFaults(listed: [String], files: [String], readme: String) -> [String] {
    let due = Set(listed.map { "\($0).png" })
    let shown = Set(
        blocks(of: readme).prose.matches(of: /<img[^>]*\bsrc="docs\/pictures\/([^"]+)"/)
            .map { String($0.output.1) })
    return due.subtracting(files).sorted().map { "\($0) is not in docs/pictures" }
        + Set(files).subtracting(due).sorted().map { "\($0) is not in README_PICTURES" }
        + due.subtracting(shown).sorted().map { "\($0) is not shown by README.md" }
}

@Test func theReadmeShowsThePicturesThatTheMakefileLists() throws {
    func text(_ path: String) throws -> String {
        try String(contentsOf: packageFolder.appending(path: path), encoding: .utf8)
    }
    let listed = try readmePictures(ofMakefile: text("Makefile"))
    #expect(listed.contains("popover-normal.dark"))
    #expect(
        try pictureFaults(
            listed: listed, files: names(of: "docs/pictures"), readme: text("README.md")) == [])
}

@Test func aPictureThatIsNotThereOrNotShownIsFound() {
    let listed = readmePictures(
        ofMakefile: "README_PICTURES := loom.dark \\\n\twarp.light\nOTHER := knot")
    #expect(listed == ["loom.dark", "warp.light"])
    let readme = """
        <img src="docs/pictures/loom.dark.png" width="300" alt="a loom">
        <img width="300" src="docs/pictures/warp.light.png">
        """
    let files = ["loom.dark.png", "warp.light.png"]
    #expect(pictureFaults(listed: listed, files: files, readme: readme) == [])
    #expect(
        pictureFaults(
            listed: listed, files: ["loom.dark.png", "knot.png"],
            readme: "<img src=\"docs/pictures/loom.dark.png\">")
            == [
                "warp.light.png is not in docs/pictures", "knot.png is not in README_PICTURES",
                "warp.light.png is not shown by README.md",
            ])
}
