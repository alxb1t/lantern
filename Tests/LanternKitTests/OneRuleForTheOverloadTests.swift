import Foundation
import Testing

/// The sources of the package, each by its path from `Sources/`, without the lines that are a comment.
private func sources() throws -> [String: String] {
    let folder = packageFolder.appending(path: "Sources")
    let paths = try FileManager.default.subpathsOfDirectory(atPath: folder.path)
    return try Dictionary(
        uniqueKeysWithValues: paths.filter { $0.hasSuffix(".swift") }.map { path in
            let text = try String(contentsOf: folder.appending(path: path), encoding: .utf8)
            return (path, code(of: text))
        })
}

private func code(of source: String) -> String {
    source.split(separator: "\n").filter { !$0.drop { $0 == " " }.hasPrefix("//") }
        .joined(separator: "\n")
}

private func matches(_ patterns: [String], in text: String) -> Bool {
    patterns.contains { text.range(of: $0, options: .regularExpression) != nil }
}

/// The ways to compare a level with `.overloaded`, or to ask for it in other words. `case .overloaded:` of a switch
/// over all levels is none: `switchesOnOverloaded` finds that.
private func comparesWithOverloaded(_ source: String) -> Bool {
    matches(
        [
            #"(==|!=|~=|<=|>=|(?<!-)>|<)\s*(LoadLevel)?\.overloaded\b"#,
            #"\.overloaded\s*(==|!=|~=|<|>)"#,
            #"\bcase\s+(let\s+)?(LoadLevel)?\.overloaded\s*="#,
            // Above `busy` is `overloaded`.
            #"(?<!-)>\s*(LoadLevel)?\.busy\b"#,
            #"\.busy\s*<(?!=)"#,
            #"\.overloaded\b[^\]\n]*\]\s*\.contains\b"#,
            #"(?i)level\??\.rawValue\b"#,
        ], in: code(of: source))
}

private func switchesOnOverloaded(_ source: String) -> Bool {
    matches([#"\bcase\s+(LoadLevel)?\.overloaded\s*[:,]"#], in: code(of: source))
}

/// What is seen gets the limit as a load: it has no use for the cores, nor for a limit in times of them.
private func reckonsFromTheCores(_ source: String) -> Bool {
    matches([#"(?i)cores"#, #"\bLimits\.(busy|overloaded)Load\b"#], in: code(of: source))
}

/// One place says when a load is overloaded on this Mac (plan 10, D7). A net against a slip, as that of the record's
/// writers is.
@Test func noFileButThatOfTheLoadComparesALevelWithOverloaded() throws {
    let files = try sources()
    #expect(files["LanternKit/Mac/Load.swift"] != nil)
    for (name, text) in files where name != "LanternKit/Mac/Load.swift" {
        #expect(!comparesWithOverloaded(text), "\(name)")
    }
}

/// Only the look of the menu bar icon has a case for each level.
@Test func noFileButThoseOfTheLoadAndTheIconSwitchesOnOverloaded() throws {
    let files = try sources()
    let allowed = ["LanternKit/Mac/Load.swift", "LanternKit/Screens/MenuBarIcon.swift"]
    #expect(files["LanternKit/Screens/MenuBarIcon.swift"].map(switchesOnOverloaded) == true)
    for (name, text) in files where !allowed.contains(name) {
        // A case of another enum of the same name, which draws what the icon's look says.
        if name == "LanternLook/Drawings/IconDrawing.swift" { continue }
        #expect(!switchesOnOverloaded(text), "\(name)")
    }
}

/// The limit as a load of this Mac is worked out in `LanternKit` (plan 10, D8).
@Test func nothingThatIsSeenReckonsALimitFromTheCores() throws {
    let files = try sources().filter { $0.key.hasPrefix("LanternLook/") }
    #expect(files["LanternLook/Drawings/DayChartDrawing.swift"] != nil)
    for (name, text) in files {
        #expect(!reckonsFromTheCores(text), "\(name)")
    }
}

@Test(arguments: [
    "if load.level == .overloaded {",
    "level != .overloaded ? 1 : 2",
    "self == LoadLevel.overloaded",
    "if .overloaded == level {",
    "let run = levelRun, run.level == .overloaded,",
    "level >= .overloaded",
    "if case .overloaded = level {",
    "if load.level > .busy {",
    "if LoadLevel.busy < level {",
    "[.overloaded].contains(level)",
    "[LoadLevel.busy, .overloaded].contains(level)",
    "if level.rawValue == 2 {",
    "now?.load.level.rawValue ?? 0",
])
func aComparisonWithOverloadedIsFound(source: String) {
    #expect(comparesWithOverloaded(source))
}

@Test(arguments: [
    "case .overloaded: frame + [glass, rays]",
    "return overload.end < end ? .busy : .overloaded",
    "public static let overloaded = LoadLevel.overloaded.words",
    "func look() -> LoadLevel { .overloaded }",
    "/// A level == .overloaded is asked for in one place.",
    "if load.level >= .busy {",
    "isBusy = load.level > .calm",
    "func look(_ level: LoadLevel) -> [Look] { [.calm, .busy] }",
])
func whatComparesNothingIsLeftAlone(source: String) {
    #expect(!comparesWithOverloaded(source))
}

@Test func aCaseForOverloadedIsFound() {
    #expect(switchesOnOverloaded("switch level {\ncase .overloaded: rays\ndefault: none\n}"))
    #expect(switchesOnOverloaded("case .busy: 1\n    case .overloaded, .calm: 2"))
    #expect(!switchesOnOverloaded("case .calm: self = .overloaded"))
}

@Test(arguments: [
    "let line = Double(chart.cores ?? 10)", "private static let coresHeight = 10 * pointsPerLoad",
    "load * Limits.overloadedLoad",
])
func aLimitFromTheCoresIsFound(source: String) {
    #expect(reckonsFromTheCores(source))
}
