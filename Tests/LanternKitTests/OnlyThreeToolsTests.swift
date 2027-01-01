import Foundation
import LanternKit
import Testing

/// What a file of `Sources/` does on purpose, though the scan looks for it: by the end of its path, the
/// whole of each name that is found there. A plan that lets the app act outside itself adds its file here, with the
/// whole call, such as `NSWorkspace.shared.activateFileViewerSelecting`: any other in that file is still found.
private let exceptions = [
    // The one file that may start a process.
    "LanternKit/SystemToolRunner.swift": [
        "posix_spawn", "posix_spawn_file_actions_t", "posix_spawn_file_actions_init",
        "posix_spawn_file_actions_destroy", "posix_spawn_file_actions_addopen",
        "posix_spawn_file_actions_adddup2", "posix_spawnattr_t", "posix_spawnattr_init",
        "posix_spawnattr_destroy", "posix_spawnattr_setflags", "posix_spawnattr_setsigdefault",
        "posix_spawnattr_setsigmask", "toolsUnder",
    ],
    // `make peak` starts copies of its own program as busy loops, by the path of the one that runs, so that the record
    // has their name (plan 03, D12). The app does not link it.
    "peak/Loops.swift": ["posix_spawn"],
    // The buttons of the detail of a service and of a place in Disk (plan 04, D2, and plan 05).
    "LanternLook/MacFileActions.swift": [
        "NSWorkspace.shared.activateFileViewerSelecting", "NSPasteboard.general.clearContents",
        "NSPasteboard.general.setString", "NSWorkspace.shared.open",
    ],
    // Lantern's own entry in the login items (plan 07, D1).
    "LanternLook/MacLoginItems.swift": [
        "SMAppService.mainApp.status", "SMAppService.mainApp.register",
        "SMAppService.mainApp.unregister",
    ],
    // Whether *Increase contrast* is on, and when that changes (plan 09, D6). Both only read: nothing is opened.
    "LanternLook/MacAppAppearance.swift": [
        "NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast",
        "NSWorkspace.shared.notificationCenter.addObserver",
        "NSWorkspace.shared.notificationCenter.removeObserver",
        "NSWorkspace.accessibilityDisplayOptionsDidChangeNotification",
    ],
]

@Test func theThreeToolsAreAClosedSet() {
    #expect(
        SystemTool.Program.allCases.map(\.rawValue)
            == ["/bin/ps", "/bin/launchctl", "/usr/sbin/system_profiler"])
}

/// The whole command of each question. There is no `default` here: a question, a domain or a part of System
/// Information that is new does not compile until somebody has written down what it runs.
private func command(of tool: SystemTool) -> String {
    switch tool {
    case .ps: "/bin/ps -axww -o pid=,ppid=,uid=,rss=,time=,comm="
    case .launchctlPrint(.system, nil): "/bin/launchctl print system"
    case .launchctlPrint(.system, let label?): "/bin/launchctl print system/\(label)"
    case .launchctlPrint(.user(let id), nil): "/bin/launchctl print gui/\(id)"
    case .launchctlPrint(.user(let id), let label?): "/bin/launchctl print gui/\(id)/\(label)"
    case .launchctlPrint(.background(let id), nil): "/bin/launchctl print user/\(id)"
    case .launchctlPrint(.background(let id), let label?):
        "/bin/launchctl print user/\(id)/\(label)"
    case .systemProfiler(.battery): "/usr/sbin/system_profiler SPPowerDataType -json"
    case .systemProfiler(.drive): "/usr/sbin/system_profiler SPNVMeDataType -json"
    }
}

@Test(arguments: [
    SystemTool.ps, .launchctlPrint(.system), .launchctlPrint(.system, label: "com.acme.loomd"),
    .launchctlPrint(.user(501)), .launchctlPrint(.user(501), label: "com.acme.loom"),
    .launchctlPrint(.background(501)), .launchctlPrint(.background(501), label: "com.acme.spindle"),
    .systemProfiler(.battery), .systemProfiler(.drive),
])
func eachToolIsRunWithFixedArguments(tool: SystemTool) {
    #expect(
        ([tool.program.rawValue] + tool.arguments).joined(separator: " ") == command(of: tool))
}

/// A net against a slip, and no proof against somebody who hides a call on purpose: it looks for the names of
/// the usual ways in the text of `Sources/`. A name put together at run time passes it.
@Test func nothingButTheRunnerStartsAProcess() throws {
    let files = try #require(
        FileManager.default.enumerator(
            at: packageFolder.appending(path: "Sources"),
            includingPropertiesForKeys: [.isRegularFileKey])
    )
    var read: Set<String> = []
    for case let file as URL in files {
        guard try file.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile == true else {
            continue
        }
        // A file that is no text, such as a picture, holds no code.
        guard let text = try? String(contentsOf: file, encoding: .utf8) else { continue }
        let name = file.pathComponents.suffix(2).joined(separator: "/")
        read.insert(name)
        let allowed = exceptions[name] ?? []
        let found = waysToStartAProcess(in: text)
        let others = withoutExceptions(allowed, found)
        #expect(others.isEmpty, "\(name) can start a process: \(others)")
        for exception in allowed {
            #expect(found.contains(exception), "\(name) has no \(exception) any more")
        }
    }
    #expect(read.isSuperset(of: exceptions.keys))
    #expect(read.contains("LanternKit/Processes.swift"))
}

@Test(arguments: [
    "let tool = Process()",
    "try Foundation.Process.run(url, arguments: [])",
    #"NSClassFromString("NSTask")"#,
    "posix_spawn(&id, path, nil, nil, arguments, nil)",
    "posix_spawnp(&id, name, nil, nil, arguments, nil)",
    "if fork() == 0 { }",
    "let twin = vfork",
    "execv(path, arguments)",
    "execvp(name, arguments)",
    #"system("ps")"#,
    #"Darwin.system("ps")"#,
    "let run = Darwin.system",
    #"system ("ps")"#,
    #"`system`("ps")"#,
    "let run: (UnsafePointer<CChar>?) -> Int32 = system\nrun(command)",
    "commands.map(system)",
    "start(with: system, command)",
    #"@_extern(c, "system") func run(_ command: UnsafePointer<CChar>) -> Int32"#,
    #"CFBundleGetFunctionPointerForName(bundle, "system" as CFString)"#,
    #"let pipe = popen("ps", "r")"#,
    "NSWorkspace.shared.open(address)",
    "let desk = NSWorkspace.shared\n\ndesk.openApplication(at: app, configuration: how)",
    "let open = NSWorkspace.shared.open\nopen(address)",
    "NSWorkspace.shared.notificationCenter",
    "NSPasteboard.general.setString(path, forType: .string)",
    "let board = NSPasteboard(name: .find)",
    "LSOpenCFURLRef(address, nil)",
    "@Environment(\\.openURL) private var openURL",
    "OpenURLAction { _ in .systemAction }",
    #"Link("The manual", destination: address)"#,
    "try SMAppService.mainApp.register()",
    "NSAppleScript(source: text)",
    "try NSUserUnixTask(url: script)",
    "AuthorizationExecuteWithPrivileges(rights, path, [], arguments, nil)",
    #"dlsym(library, "posix_spawn")"#,
    #"dlsym(library, "system")"#,
    "dlsym(library, name)",
    "dlsym(library, name)\nprint(\"done\")",
    #"@_silgen_name("system") func run(_ command: UnsafePointer<CChar>) -> Int32"#,
    #"SystemToolRunner(toolsUnder: "/tmp/tools", limit: .seconds(2))"#,
])
func aWayToStartAProcessIsFound(code: String) {
    #expect(!waysToStartAProcess(in: code).isEmpty)
}

@Test(arguments: [
    "ProcessInfo.processInfo.thermalState",
    "/// Processes, and the operating system (macOS) they run on.",
    "    // A Process of the system (or NSTask) is started by the runner alone.",
    #"let system = reports.count { $0.isOfSystem }\nreturn "\(system) of them the system's""#,
    "let services = user + system.services",
    "enum Origin { case user, system }",
    "NavigationLink(value: view) { Text(view.name) }",
    #"case .system: "system""#,
    "tools.run(.launchctlPrint(.system))",
    #"open(path, O_RDONLY)"#,
    "dlsym(\n    UnsafeMutableRawPointer(bitPattern: -2),\n    \"SMCopyAllJobDictionaries\")",
])
func whatStartsNoProcessIsLeftAlone(code: String) {
    #expect(waysToStartAProcess(in: code) == [])
}

/// An exception is for the one call it names.
@Test func aCallIsFoundWithItsWholeName() {
    #expect(
        waysToStartAProcess(
            in:
                "NSWorkspace.shared.activateFileViewerSelecting([file])\nNSWorkspace.shared.open(file)"
        )
            == ["NSWorkspace.shared.activateFileViewerSelecting", "NSWorkspace.shared.open"])
}

/// A call that only begins like the exception is another call.
@Test func anExceptionLetsNoOtherCallThrough() {
    #expect(
        withoutExceptions(
            ["NSWorkspace.shared.open"],
            ["NSWorkspace.shared.open", "NSWorkspace.shared.openApplication"])
            == ["NSWorkspace.shared.openApplication"])
}

/// What was found in a file, but for the calls that it may make.
private func withoutExceptions(_ allowed: [String], _ found: [String]) -> [String] {
    found.filter { !allowed.contains($0) }
}

/// The places in a source text that can start a process, have another app opened or reach the clipboard, or that
/// open the runner to other tools.
///
/// It reads strings too, for a name that is looked up at run time stands in one. It leaves out the lines that
/// are a comment.
private func waysToStartAProcess(in source: String) -> [String] {
    let text = source.split(separator: "\n", omittingEmptySubsequences: false)
        .filter { !$0.drop { $0 == " " || $0 == "\t" }.hasPrefix("//") }.joined(separator: "\n")
    var patterns = [
        #"\b(Process|NS(Concrete)?Task|NSUser\w*Task)\b"#,
        #"\b_*posix_spawn\w*"#,
        #"\b_*v?fork(pty)?\b"#,
        #"\bexec(l|le|lp|v|ve|vp|vP|vpe)\b"#,
        #"\b(popen|syscall)\b"#,
        #"(?<![.\w])`?system`?\s*\("#,
        #"\b(Darwin|Foundation)\.`?system\b"#,
        #"\bLSOpen\w*|\b[oO]penURL\w*|\bLink\s*\("#,
        #"\b(NSWorkspace|SMAppService|NSPasteboard)\b[\w.]*"#,
        #"\bNSAppleScript\b|\bOSAScript\w*|\bOSAKit\b"#,
        #"\bAuthorizationExecuteWithPrivileges\b"#,
        // A function under another name.
        #"_silgen_name\(\s*"system"|@_extern\b"#,
        #"\bdlsym\b[^"]*"system""#,
        #"\bCFBundleGet(Function|Data)Pointer\w*"#,
        // A function looked up by a name that this test cannot read.
        #"\bdlsym\b(?!\s*\(\s*(?:[^"\n]|,\s*\n)*"\w+"\s*\))"#,
        // The tests' own way to give the runner other tools.
        #"\btoolsUnder\b"#,
    ]
    // The function as a value: `= system`, `(system)`. A file with a `system` of its own means that one.
    if text.range(of: #"\b(let|var|case)\s+(\w+,\s*)*system\b"#, options: .regularExpression) == nil
    {
        patterns.append(#"(?<=[=(,\[:?]|\breturn)\s*`?system`?(?=\s*([,)\];}]|\n|$))"#)
    }
    return patterns.flatMap { pattern in
        var found: [String] = []
        var rest = text.startIndex..<text.endIndex
        while let match = text.range(of: pattern, options: .regularExpression, range: rest) {
            found.append(String(text[match]))
            rest = match.upperBound..<text.endIndex
        }
        return found
    }
}
