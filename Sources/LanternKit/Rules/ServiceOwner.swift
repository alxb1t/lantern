import Foundation

/// Who installed a service.
public enum ServiceOwner: CaseIterable, Sendable {
    /// Defined in one's own agents, and it runs what lies in one's own home and no developer has signed.
    case mine
    case otherSoftware
    case apple
}

/// Tells whether a service that is not Apple's is one's own (plan 04, D5).
struct OwnerRule {
    /// The home folder.
    let home: String

    /// `isSigned` says whether a developer has signed the program at a path, or nothing when that could not be read:
    /// then it is not taken for one's own. It is asked only when that decides, and never for a script, or for a file in
    /// a folder that macOS guards.
    func isMine(
        definition: String?, program: String?, arguments: [String],
        isSigned: (String) -> Bool?
    ) -> Bool {
        guard let definition, definition.hasPrefix(home + "/Library/LaunchAgents/"),
            let program
        else { return false }
        return runs(program, with: arguments.dropFirst(), isSigned: isSigned)
    }

    private func runs(
        _ program: String, with arguments: ArraySlice<String>, isSigned: (String) -> Bool?
    ) -> Bool {
        let name = Self.name(of: program)
        if name == "env" {
            // Past its own options and variables stands what it runs.
            let rest = arguments.drop { $0.hasPrefix("-") || $0.contains("=") }
            guard let next = rest.first else { return false }
            return runs(next, with: rest.dropFirst(), isSigned: isSigned)
        }
        if let flag = Self.commandFlags[name] {
            let script = arguments.firstIndex { $0.hasPrefix("/") || $0.hasPrefix("~/") }
            // What stands behind the script is the script's own.
            let own = arguments[..<(script ?? arguments.endIndex)]
            if let flag, let at = own.firstIndex(where: { Self.isFlag($0, flag) }) {
                return arguments[(at + 1)...].first.map(namesTheHome) ?? false
            }
            if let script {
                return arguments[script].hasPrefix("~/") || liesInTheHome(arguments[script])
            }
            // With no script, as with `-m`, the program itself tells.
        }
        guard liesInTheHome(program) else { return false }
        // A script that is run by itself is known by its name, and is not opened.
        if Self.scriptEndings.contains(where: program.lowercased().hasSuffix) { return true }
        return isGuarded(program) || isSigned(program) == false
    }

    /// The interpreters, each with the letter that hands it a command in place of a script, when it has one.
    private static let commandFlags: [String: Character?] = [
        "sh": "c", "bash": "c", "zsh": "c", "dash": "c", "ksh": "c", "csh": "c", "tcsh": "c",
        "fish": "c", "python": "c", "pypy": "c", "node": "e", "nodejs": "e", "deno": "e",
        "bun": "e", "ruby": "e", "perl": "e", "osascript": "e", "lua": "e", "swift": "e",
        "php": "r", "java": nil,
    ]
    private static let scriptEndings = [
        ".sh", ".bash", ".zsh", ".command", ".py", ".rb", ".pl", ".js", ".scpt",
    ]

    /// The name of a program without its folder and its version: `python` for `/usr/bin/python3.12`.
    private static func name(of program: String) -> String {
        var name = program.split(separator: "/").last.map { $0.lowercased() } ?? ""
        while let last = name.last, last.isNumber || last == "." { name.removeLast() }
        return name
    }

    /// Also in a bundle of letters, such as `-lc`.
    private static func isFlag(_ argument: String, _ letter: Character) -> Bool {
        let letters = argument.dropFirst()
        return argument.hasPrefix("-") && letters.allSatisfy(\.isLetter) && letters.last == letter
    }

    private func namesTheHome(_ command: String) -> Bool {
        ["\(home)/", "~/", "$HOME/", "${HOME}/"].contains { command.contains($0) }
    }

    private func liesInTheHome(_ path: String) -> Bool {
        path.hasPrefix(home + "/")
    }

    /// Whether the file lies in a folder that macOS guards: it would ask before the file is opened, or a link to it.
    func isGuarded(_ path: String) -> Bool {
        let folders = [
            "Desktop", "Documents", "Downloads", "Library/Mobile Documents",
            "Library/CloudStorage", "Library/Containers", "Library/Group Containers",
        ].map { "\(home)/\($0)/".lowercased() }
        func liesInOne(_ url: URL) -> Bool {
            let path = url.path(percentEncoded: false).lowercased()
            return folders.contains { path.hasPrefix($0) }
        }
        let file = URL(filePath: path, directoryHint: .notDirectory).standardized
        // The name first: what lies in one is not even looked at.
        return liesInOne(file) || liesInOne(file.resolvingSymlinksInPath())
    }
}
