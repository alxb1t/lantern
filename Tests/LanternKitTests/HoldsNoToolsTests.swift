import Foundation
import Testing

// `make app` is red when the program of the bundle holds code of the command line programs (plan 17).

/// What the function `holds_no_tools` of the Makefile says of a program with these lines of `nm`, given to it as `make
/// app` gives them, and whether it lets the program pass.
private func theCheck(of names: [String]) throws -> (passes: Bool, said: String) {
    let function = try shellFunction(of: "HOLDS_NO_TOOLS")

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

/// Lines of `nm` of the app as it is to be. Swift writes a word of a name once, and then a letter for it: `0A3App` is
/// `LanternApp`.
private let namesOfTheApp = [
    "0000000100004000 T _$s10LanternKit9AppEngineV6engineAA0D0CSgvg",
    "0000000100004100 T _$s14LanternOutside0A3AppC29applicationDidFinishLaunchingyy10Foundation12NotificationVF",
    "                 U _posix_spawn",
]

@Test func aProgramWithoutTheToolsPasses() throws {
    let check = try theCheck(of: namesOfTheApp)

    #expect(check.passes)
    #expect(check.said == "")
}

@Test(arguments: [
    "0000000100005000 T _$s12LanternTools9DiskCheckV7compare7scanned2duAC8ComparedVSS_SStF",
    // What the tools add to a type of the library bears the name of both: `0A5Tools` is `LanternTools`.
    "0000000100005000 T _$s10LanternKit3MacV0A5ToolsE6report6folder4user7timedByS2S_s6UInt32Vxts5ClockRzs8DurationVALRtzlF",
    // The loop and the report of the peak, were they in the library again.
    "0000000100005000 t _$s10LanternKit8BusyLoopO3run3for6parent13currentParent3nowys8DurationV_s5Int32VALyXEs15ContinuousClockV7InstantVyXEtFZ",
    "0000000100005000 s _$s10LanternKit10PeakReportVMn",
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
