import Foundation
import Testing

// `make app` is red when the program of the bundle holds code of the command line programs (plan 17).

/// What the function `holds_no_tools` of the Makefile says of a program with these lines of `nm`, given to it as `make
/// app` gives them, and whether it lets the program pass.
private func theCheck(of names: [String]) throws -> (passes: Bool, said: String) {
    let makefile = try String(
        contentsOf: packageFolder.appending(path: "Makefile"), encoding: .utf8)
    let name = "HOLDS_NO_TOOLS = "
    let written = try #require(makefile.split(separator: "\n").first { $0.hasPrefix(name) })
    // As make hands it to the shell.
    let function = written.dropFirst(name.count).replacingOccurrences(of: "$$", with: "$")

    let folder = try TemporaryFolder()
    let file = folder.url.appending(path: "names.txt")
    try folder.write(Data(names.map { $0 + "\n" }.joined().utf8), to: file)
    let shell = Process()
    shell.executableURL = URL(filePath: "/bin/sh")
    shell.arguments = ["-c", "\(function); holds_no_tools"]
    shell.standardInput = try FileHandle(forReadingFrom: file)
    let output = Pipe()
    shell.standardOutput = output
    try shell.run()
    let said = String(decoding: output.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
    shell.waitUntilExit()
    return (shell.terminationStatus == 0, said)
}

/// Lines of `nm` of the app as it is to be.
private let namesOfTheApp = [
    "0000000100004000 T _$s10LanternKit9AppEngineC3runyyYaF",
    "0000000100004100 T _$s11LanternLook10LanternAppC5startyyF",
    "                 U _posix_spawn",
]

@Test func aProgramWithoutTheToolsPasses() throws {
    let check = try theCheck(of: namesOfTheApp)

    #expect(check.passes)
    #expect(check.said == "")
}

@Test(arguments: [
    "0000000100005000 T _$s12LanternTools9DiskCheckV4scanyyF",
    // What the tools add to a type of the library bears the name of both.
    "0000000100005000 T _$s10LanternKit3MacV12LanternToolsE6reportSSyF",
    "0000000100005000 t _$s4Loom8BusyLoopO3runyyFZ",
    "0000000100005000 s _$s4Loom10PeakReportVMn",
])
func aProgramWithCodeOfTheToolsIsRedAndNamed(line: String) throws {
    let check = try theCheck(of: namesOfTheApp + [line])

    #expect(!check.passes)
    #expect(check.said.hasPrefix("error: the app holds code of the command line programs"))
    #expect(check.said.contains(line))
}

/// Without names nothing could be found, so that is no pass.
@Test(arguments: [["                 U _posix_spawn"], []])
func aProgramWithoutItsNamesIsRed(names: [String]) throws {
    let check = try theCheck(of: names)

    #expect(!check.passes)
    #expect(check.said.hasPrefix("error: the names are stripped"))
}
