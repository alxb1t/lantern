import Foundation
import Testing

// `make uninstall` takes Lantern off a Mac (README, *Remove*). Here it is given names in a folder of the test's own: the
// real app, its folder and its preferences are never touched.

/// A Mac of the test's own with an installed Lantern: its app, its data folder, and a file of somebody else's.
private struct InstalledLantern {
    let folder: TemporaryFolder
    let app: URL
    let data: URL
    let others: URL

    init() throws {
        folder = try TemporaryFolder()
        app = folder.url.appending(path: "Applications/Lantern.app")
        data = folder.url.appending(path: "Application Support/io.github.alxb1t.lantern")
        others = folder.url.appending(path: "Application Support/com.acme.loom/loom.db")
        for file in [
            app.appending(path: "Contents/MacOS/Lantern"), data.appending(path: "lantern.db"),
            data.appending(path: "settings.json"), others,
        ] {
            try folder.write(Data("thread".utf8), to: file)
        }
    }

    /// Runs `make uninstall` with these names, and a program by whose name it tells that Lantern runs. Gives its exit
    /// status and what it said.
    func uninstall(
        app: URL? = nil, data: URL? = nil, program: String = "lantern-of-no-process"
    ) throws -> (status: Int32, said: String) {
        let make = Process()
        let said = Pipe()
        make.executableURL = URL(filePath: "/usr/bin/make")
        make.arguments = [
            "-C", packageFolder.path, "uninstall",
            "UNINSTALL_APP=\((app ?? self.app).path)", "UNINSTALL_DATA=\((data ?? self.data).path)",
            "UNINSTALL_DOMAIN=io.github.alxb1t.lantern.no-such-domain",
            "UNINSTALL_PROGRAM=\(program)",
        ]
        make.standardOutput = said
        make.standardError = said
        try make.run()
        let words = String(decoding: said.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        make.waitUntilExit()
        return (make.terminationStatus, words)
    }

    func isThere(_ url: URL) -> Bool { FileManager.default.fileExists(atPath: url.path) }
}

@Test func uninstallRemovesTheAppAndItsFolderAndNothingElse() throws {
    let mac = try InstalledLantern()

    let (status, said) = try mac.uninstall()

    #expect(status == 0)
    #expect(!mac.isThere(mac.app))
    #expect(!mac.isThere(mac.data))
    #expect(mac.isThere(mac.others))
    #expect(mac.isThere(mac.app.deletingLastPathComponent()))
    #expect(said.contains("removed \(mac.app.path)"))
    #expect(said.contains("removed \(mac.data.path)"))
    #expect(said.contains("System Settings"))
}

/// It ends no program. `logd` runs on every Mac, and is no ancestor of the test, which `pgrep` would leave out.
@Test func uninstallStopsWhileLanternRunsAndRemovesNothing() throws {
    let mac = try InstalledLantern()

    let (status, said) = try mac.uninstall(program: "logd")

    #expect(status != 0)
    #expect(said.contains("Quit Lantern"))
    #expect(mac.isThere(mac.app))
    #expect(mac.isThere(mac.data.appending(path: "lantern.db")))
}

@Test func uninstallWithNothingThereSaysSo() throws {
    let mac = try InstalledLantern()
    #expect(try mac.uninstall().status == 0)

    let (status, said) = try mac.uninstall()

    #expect(status == 0)
    #expect(said.contains("Nothing of Lantern is on this Mac"))
}

/// A name that is not Lantern's is refused: a slip in a name removes nothing.
@Test func uninstallRefusesAFolderThatIsNotLanterns() throws {
    let mac = try InstalledLantern()
    let loom = mac.others.deletingLastPathComponent()

    let asApp = try mac.uninstall(app: loom)
    let asData = try mac.uninstall(data: loom)

    #expect(asApp.status != 0)
    #expect(asData.status != 0)
    #expect(mac.isThere(mac.others))
    #expect(mac.isThere(mac.app))
    #expect(mac.isThere(mac.data))
}
