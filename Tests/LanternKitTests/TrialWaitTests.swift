import Foundation
import LanternKit
import Testing

// What a trial of the app waits for in what it says (plan 13, D15): any line of the icon that shows a load.

/// Whether the function `shows` of the Makefile, which `make trial` and `make cost-app` wait with, finds the load in a
/// file with these lines.
private func theTrialFindsTheLoad(in lines: [String]) throws -> Bool {
    let makefile = try String(
        contentsOf: packageFolder.appending(path: "Makefile"), encoding: .utf8)
    let name = "SHOWS_LOAD = "
    let written = try #require(makefile.split(separator: "\n").first { $0.hasPrefix(name) })
    // As make hands it to the shell.
    let function = written.dropFirst(name.count).replacingOccurrences(of: "$$", with: "$")

    let folder = try TemporaryFolder()
    let said = folder.url.appending(path: "said.txt")
    try folder.write(Data(lines.map { $0 + "\n" }.joined().utf8), to: said)
    let shell = Process()
    shell.executableURL = URL(filePath: "/bin/sh")
    shell.arguments = ["-c", "\(function); shows \"$1\"", "sh", said.path]
    try shell.run()
    shell.waitUntilExit()
    return shell.terminationStatus == 0
}

@Test(arguments: IconLook.allCases, [false, true])
func aTrialWaitsForEveryLabelOfTheIconThatShowsALoad(look: IconLook, isMarked: Bool) throws {
    let label = MenuBarIcon(look: look, isMarked: isMarked).label

    #expect(try theTrialFindsTheLoad(in: [label]) == (look != .noData))
    // The icon begins without data, and the load comes after it.
    #expect(
        try theTrialFindsTheLoad(in: [MenuBarIcon().label, label]) == (look != .noData))
}

@Test func aTrialWaitsForNoSingleWordOfTheLabel() throws {
    #expect(try theTrialFindsTheLoad(in: ["\(Lantern.name), load of another word"]))
    // What else the app says is not the icon's.
    #expect(
        try !theTrialFindsTheLoad(in: [
            "\(Lantern.name) runs already, and opens its window",
            "Would notify: \(Lantern.name), overloaded",
        ]))
    #expect(try !theTrialFindsTheLoad(in: []))
}
