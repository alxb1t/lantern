import Foundation
import LanternKit
import Testing

private let sources = URL(filePath: #filePath)
    .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    .appending(path: "Sources")

/// The one file that may start a process.
private let runnersFile = "LanternKit/SystemToolRunner.swift"

@Test func theThreeToolsAreAClosedSet() {
    #expect(
        SystemTool.Program.allCases.map(\.rawValue)
            == ["/bin/ps", "/bin/launchctl", "/usr/sbin/system_profiler"])
}

@Test(arguments: [
    (SystemTool.ps, "/bin/ps -axww -o pid=,ppid=,uid=,rss=,time=,comm="),
    (.launchctlPrint(.user(501)), "/bin/launchctl print gui/501"),
    (.launchctlPrint(.system), "/bin/launchctl print system"),
    (
        .launchctlPrint(.user(501), label: "com.acme.loom"),
        "/bin/launchctl print gui/501/com.acme.loom"
    ),
    (
        .launchctlPrint(.system, label: "com.acme.loomd"),
        "/bin/launchctl print system/com.acme.loomd"
    ),
    (
        .launchctlPrint(.background(501), label: "com.acme.spindle"),
        "/bin/launchctl print user/501/com.acme.spindle"
    ),
    (.systemProfiler(.battery), "/usr/sbin/system_profiler SPPowerDataType -json"),
    (.systemProfiler(.drive), "/usr/sbin/system_profiler SPNVMeDataType -json"),
])
func eachToolIsRunWithFixedArguments(tool: SystemTool, command: String) {
    #expect(([tool.program.rawValue] + tool.arguments).joined(separator: " ") == command)
}

@Test func nothingButTheRunnerCanStartAProcess() throws {
    let files = try #require(
        FileManager.default.enumerator(at: sources, includingPropertiesForKeys: [.isRegularFileKey])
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
        let found = waysToStartAProcess(in: text)
        if name == runnersFile {
            #expect(found.contains { $0.hasPrefix("posix_spawn") }, "The runner has moved")
        } else {
            #expect(found.isEmpty, "\(name) can start a process: \(found)")
        }
    }
    #expect(read.isSuperset(of: [runnersFile, "LanternKit/Processes.swift"]))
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
    #"let pipe = popen("ps", "r")"#,
    "NSWorkspace.shared.open(address)",
    "let desk = NSWorkspace.shared\n\ndesk.openApplication(at: app, configuration: how)",
    "LSOpenCFURLRef(address, nil)",
    "@Environment(\\.openURL) private var openURL",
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
    #"case .system: "system""#,
    "tools.run(.launchctlPrint(.system))",
    "NSWorkspace.shared.notificationCenter",
    #"open(path, O_RDONLY)"#,
    "dlsym(\n    UnsafeMutableRawPointer(bitPattern: -2),\n    \"SMCopyAllJobDictionaries\")",
])
func whatStartsNoProcessIsLeftAlone(code: String) {
    #expect(waysToStartAProcess(in: code) == [])
}

/// The places in a source text that can start a process, or that open the runner to other tools.
///
/// It reads comments and strings too: a name that is looked up at run time stands in a string.
private func waysToStartAProcess(in text: String) -> [String] {
    var patterns = [
        #"\b(Process|NS(Concrete)?Task|NSUser\w*Task)\b"#,
        #"\b_*posix_spawn\w*"#,
        #"\b_*v?fork(pty)?\b"#,
        #"\bexec(l|le|lp|v|ve|vp|vP|vpe)\b"#,
        #"\b(popen|syscall)\b"#,
        #"(?<![.\w])system\("#,
        #"\b(Darwin|Foundation)\.system\b"#,
        #"\bLSOpen\w*|\bopenURL\b"#,
        #"\bNSAppleScript\b|\bOSAScript\w*|\bOSAKit\b"#,
        #"\bAuthorizationExecuteWithPrivileges\b"#,
        // A function under another name.
        #"_silgen_name\(\s*"system""#,
        #"\bdlsym\b[^"]*"system""#,
        // A function looked up by a name that this test cannot read.
        #"\bdlsym\b(?!\s*\(\s*(?:[^"\n]|,\s*\n)*"\w+"\s*\))"#,
        // The tests' own way to give the runner other tools.
        #"\btoolsUnder\b"#,
    ]
    if text.contains("NSWorkspace") {
        patterns.append(#"\.\s*(open|launch)\w*\s*\("#)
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
