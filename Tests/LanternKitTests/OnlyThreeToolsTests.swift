import Foundation
import LanternKit
import Testing

/// What a file of `Sources/` does on purpose, though the scan looks for it: by its path from there, the
/// whole of each name that is found there. A plan that lets the app act outside itself adds its file here, with the
/// whole call, such as `NSWorkspace.shared.activateFileViewerSelecting`: any other in that file is still found.
private let exceptions = [
    // The one file that may start a process.
    "LanternKit/Mac/SystemToolRunner.swift": [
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
    "LanternOutside/MacFileActions.swift": [
        "NSWorkspace.shared.activateFileViewerSelecting", "NSPasteboard.general.clearContents",
        "NSPasteboard.general.setString", "NSWorkspace.shared.open",
    ],
    // Lantern's own entry in the login items (plan 07, D1).
    "LanternOutside/MacLoginItems.swift": [
        "SMAppService.mainApp.status", "SMAppService.mainApp.register",
        "SMAppService.mainApp.unregister",
    ],
    // Whether *Increase contrast* is on, and when that changes (plan 09, D6). Both only read: nothing is opened.
    "LanternOutside/MacAppAppearance.swift": [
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

/// What the net finds wrong in a folder of sources: a file with other ways to start a process than it is known to
/// have, an exception that its file does not hold, and a known file that is gone. A file is named by its path from
/// `sources`.
private func faultsOfTheStarters(in sources: URL, known: [String: [String]]) throws -> [String] {
    try faults(
        in: sources, known: known, saying: "can start a process", finding: waysToStartAProcess)
}

/// The same for whatever `finding` looks for in the text of a file.
private func faults(
    in sources: URL, known: [String: [String]], saying: String, finding: (String) -> [String]
) throws -> [String] {
    var faults: [String] = []
    var read: Set<String> = []
    for name in try FileManager.default.subpathsOfDirectory(atPath: sources.path).sorted() {
        // A folder, and a file that is no text, such as a picture, holds no code.
        guard
            let text = try? String(contentsOf: sources.appending(path: name), encoding: .utf8)
        else { continue }
        read.insert(name)
        let allowed = known[name] ?? []
        let found = finding(text)
        let others = withoutExceptions(allowed, found)
        if !others.isEmpty { faults.append("\(name) \(saying): \(others)") }
        faults += allowed.filter { !found.contains($0) }.map { "\(name) has no \($0) any more" }
    }
    return faults + Set(known.keys).subtracting(read).sorted().map { "\($0) is gone" }
}

/// A net against a slip, and no proof against somebody who hides a call on purpose: it looks for the names of
/// the usual ways in the text of `Sources/`. A name put together at run time passes it.
@Test func nothingButTheRunnerStartsAProcess() throws {
    // A file that has no exception is named too: gone, it says that the walk has not read the sources.
    var known = exceptions
    known["LanternKit/Mac/Processes.swift"] = []
    #expect(
        try faultsOfTheStarters(in: packageFolder.appending(path: "Sources"), known: known) == [])
}

/// A file in a subfolder, and one of a library that is new, are read too.
@Test(arguments: ["LanternKit/Looms/Old/Shuttle.swift", "LanternLoom/Shuttle.swift"])
func aStartOfAProcessInAFileThatMovedIsFound(name: String) throws {
    let folder = try tree([
        "LanternKit/Loom.swift": "let a = 1", name: "posix_spawn(&id, path, nil, nil, words, nil)",
    ])

    #expect(
        try faultsOfTheStarters(in: folder.url, known: [:])
            == ["\(name) can start a process: [\"posix_spawn\"]"])
}

@Test func anExceptionThatIsNotHeldAndAKnownFileThatIsGoneAreFaults() throws {
    let folder = try tree(["LanternKit/Loom.swift": "posix_spawn(&id)\nif fork() == 0 { }"])

    #expect(
        try faultsOfTheStarters(
            in: folder.url,
            known: [
                "LanternKit/Loom.swift": ["posix_spawn", "popen"],
                "LanternKit/Spool.swift": [],
            ])
            == [
                "LanternKit/Loom.swift can start a process: [\"fork\"]",
                "LanternKit/Loom.swift has no popen any more",
                "LanternKit/Spool.swift is gone",
            ])
}

/// Where a program is ended, and on purpose: by its path from `Sources/`, the whole of each name that is found there.
private let enders = [
    // `Quit Lantern` ends Lantern itself, when the engine has put all in order.
    "LanternKit/AppEnd.swift": ["terminate("],
    "LanternOutside/LanternApp.swift": ["NSApplication.shared.terminate("],
    // A tool of the runner's own that is late, with what it started.
    "LanternKit/Mac/SystemToolRunner.swift": ["kill("],
    // `make peak` ends the busy loops that it started. The app does not link it.
    "peak/Loops.swift": ["kill("],
]

/// The names of the usual ways to end a program or to take a service out.
private func waysToEndAProgram(in source: String) -> [String] {
    matches(
        of: [
            #"\bkill(pg)?\s*\("#, #"\b(pthread_kill|proc_terminate|task_terminate)\b"#,
            #"[\w.]*\bterminate\s*\("#, #"[\w.]*\bforceTerminate\b"#,
            // `kill` as a value: `= kill`, `(Darwin.killpg)`.
            #"(?<=[=(,\[:?]|\breturn)\s*`?kill(pg)?`?(?=\s*([,)\];}]|\n|$))"#,
            #"\b(Darwin|Foundation)\.`?kill(pg)?\b(?!`?\s*\()"#,
            #"\bNSRunningApplication\b"#, #"\bSMJob\w*"#,
        ], in: source)
}

/// No control of the app quits another program or stops a service: a net against a slip, as the one above. That the
/// tools only print is held by `eachToolIsRunWithFixedArguments`, and that no file is deleted by
/// `nothingButTheRecordWrites`.
@Test func nothingEndsAnotherProgram() throws {
    #expect(
        try faults(
            in: packageFolder.appending(path: "Sources"), known: enders,
            saying: "can end a program", finding: waysToEndAProgram) == [])
}

@Test(arguments: [
    "kill(id, SIGTERM)", "killpg(group, SIGKILL)", "proc_terminate(id, &signal)", "app.terminate()",
    "running.forceTerminate()", "NSRunningApplication(processIdentifier: id)",
    "SMJobRemove(kSMDomainUserLaunchd, label, nil, true, nil)",
    "#selector(NSApplication.terminate(_:))", "let end = kill", "let end = Darwin.kill",
    "ids.forEach(Darwin.killpg)", "signal(id, with: kill)",
])
func aWayToEndAProgramIsFound(code: String) throws {
    let folder = try tree(["LanternLoom/Shuttle.swift": code])

    let found = try faults(
        in: folder.url, known: [:], saying: "can end a program", finding: waysToEndAProgram)

    #expect(found.count == 1 && found[0].hasPrefix("LanternLoom/Shuttle.swift can end a program"))
}

@Test(arguments: [
    "func applicationWillTerminate(_ notification: Notification) {}", "return .terminateLater",
    "// kill(id, SIGKILL)", "skill(id)", "terminate: { quit() }", "let skill = 1", "case .kill:",
])
func whatEndsNoProgramIsLeftAlone(code: String) {
    #expect(waysToEndAProgram(in: code) == [])
}

/// The six ways to act on macOS that the app has, as its code would name them.
private let waysToActOutside = [
    #"\bNSWorkspace\b"#, #"\bNSPasteboard\b"#, #"\bSMAppService\b"#,
    #"\bUNUserNotificationCenter\b"#, #"\bNSOpenPanel\b"#, #"\bsetActivationPolicy\b"#,
]

/// Where below `sources` one of them stands outside of `LanternOutside`: the file, by its path from there, and the
/// name.
private func namesOutOfPlace(below sources: URL) throws -> [String] {
    try swiftFiles(below: sources).filter { !$0.hasPrefix("LanternOutside/") }.flatMap { name in
        let text = try String(contentsOf: sources.appending(path: name), encoding: .utf8)
        return matches(of: waysToActOutside, in: text).map { "\(name): \($0)" }
    }
}

/// Plan 17: whoever checks that the app only reads looks in one library. The one name outside of it is in the program
/// that draws the pictures, no part of the app, which keeps itself out of the Dock.
@Test func whatActsOutsideIsNamedInItsLibraryAlone() throws {
    #expect(
        try namesOutOfPlace(below: packageFolder.appending(path: "Sources"))
            == ["pictures/main.swift: setActivationPolicy"])
}

/// Plan 17: which forms of the Mac the app gets is said in `LanternOutside`, and not where it is started.
@Test func theStartOfTheAppNamesNoTypeOfTheMac() throws {
    let start = packageFolder.appending(path: "Sources/app/main.swift")
    let text = try String(contentsOf: start, encoding: .utf8)

    #expect(matches(of: [#"\bMac[A-Z]\w*"#], in: text) == [])
}

@Test func aNameOfTheOutsideAmongTheViewsIsFound() throws {
    let folder = try tree([
        "LanternOutside/Opener.swift": "NSWorkspace.shared.open(address)",
        "LanternLook/Views/Loom.swift":
            "// SMAppService is not named here.\nlet panel = NSOpenPanel()",
    ])

    #expect(
        try namesOutOfPlace(below: folder.url) == ["LanternLook/Views/Loom.swift: NSOpenPanel"])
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
    "AuthorizationCreate(nil, nil, [], &authorization)",
    "AuthorizationCopyRights(authorization, &rights, nil, flags, nil)",
    "var authorization: AuthorizationRef?",
    "SFAuthorization.authorization().obtain(withRight: name, flags: flags)",
    "SMJobBless(kSMDomainSystemLaunchd, label, authorization, nil)",
    "try await LAContext().evaluatePolicy(.deviceOwnerAuthentication, localizedReason: why)",
    #"let script = "do shell script x with administrator privileges""#,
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
    "center.requestAuthorization(options: [.alert])",
    "var status: UNAuthorizationStatus",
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

/// The places in a source text that can start a process, have another app opened or reach the clipboard, that ask for
/// a password or the rights of an administrator, or that open the runner to other tools.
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
        // The rights of an administrator, and a password.
        #"\bAuthorization[A-Z]\w*|\bSFAuthorization\w*"#,
        #"\b(SMJobBless|LAContext)\b|\bwith administrator privileges\b"#,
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
