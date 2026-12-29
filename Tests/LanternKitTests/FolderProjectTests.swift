import Darwin
import Foundation
import Testing

@testable import LanternKit

extension FolderTree {
    /// The projects with this tree as the code folder, each by its path from there on. The code folder itself is `.`.
    fileprivate func projects() throws -> [String: DependencyProject] {
        let found = try #require(FtsFolderScanner().projects(in: path) { true })
        let named = found.map { project in
            (project.path == path ? "." : String(project.path.dropFirst(path.count + 1)), project)
        }
        #expect(Set(named.map(\.0)).count == found.count)
        return Dictionary(uniqueKeysWithValues: named)
    }

    fileprivate func write(_ names: String...) throws {
        for name in names {
            try write(1, bytesTo: name)
        }
    }
}

/// Days in the past, in whole seconds.
private func day(_ number: Int) -> Date {
    Date(timeIntervalSince1970: 1_700_000_000 + Double(number) * 86_400)
}

@Test func aDependencyFolderIsTakenWithAllThatIsInIt() throws {
    let tree = try FolderTree()
    try tree.write("loom/package.json", "loom/index.js")
    try tree.write(70_000, bytesTo: "loom/node_modules/warp/thread")

    let projects = try tree.projects()

    let bytes = try tree.bytesOnDisk(
        of: "loom/node_modules", "loom/node_modules/warp", "loom/node_modules/warp/thread")
    #expect(Array(projects.keys) == ["loom"])
    #expect(projects["loom"]?.path == "\(tree.path)/loom")
    #expect(projects["loom"]?.folders == 1)
    #expect(projects["loom"]?.bytes == bytes)
}

/// The name of a folder, and the file that has to stand beside it or in it, from the project on.
@Test(arguments: [
    ("node_modules", nil),
    (".venv", ".venv/pyvenv.cfg"), ("venv", "venv/pyvenv.cfg"),
    (".build", "Package.swift"), ("target", "Cargo.toml"), (".next", "package.json"),
])
func aDependencyFolderIsKnownByItsNameAndItsMarker(name: String, marker: String?) throws {
    let tree = try FolderTree()
    try tree.write("loom/\(name)/thread")
    if let marker { try tree.write("loom/\(marker)") }

    #expect(try tree.projects()["loom"]?.folders == 1)
}

/// `dist` and `build` may be the operator's own work.
@Test(arguments: [".venv", "venv", ".build", "target", ".next", "dist", "build", "modules"])
func aFolderWithoutItsMarkerIsNoDependencyFolder(name: String) throws {
    let tree = try FolderTree()
    try tree.write("loom/\(name)/thread", "loom/\(name)/package.json", "loom/README.md")

    #expect(try tree.projects().isEmpty)
}

@Test func aFileThatHasTheNameOfADependencyFolderIsNone() throws {
    let tree = try FolderTree()
    try tree.write("loom/node_modules")

    #expect(try tree.projects().isEmpty)
}

@Test func aDependencyFolderInsideAnotherIsCountedInTheOuterOne() throws {
    let tree = try FolderTree()
    try tree.write("loom/node_modules/warp/node_modules/thread")

    let project = try tree.projects()["loom"]

    #expect(project?.folders == 1)
    #expect(
        try project?.bytes
            == tree.bytesOnDisk(
                of: "loom/node_modules", "loom/node_modules/warp",
                "loom/node_modules/warp/node_modules",
                "loom/node_modules/warp/node_modules/thread"))
}

@Test func aProjectIsTheNearestFolderWithAGit() throws {
    let tree = try FolderTree()
    try tree.write("acme/.git/HEAD", "acme/loom/.git/HEAD", "acme/loom/web/node_modules/thread")
    // A `.git` may be a file, as in a submodule.
    try tree.write("acme/spindle/.git", "acme/spindle/node_modules/thread")
    try tree.write("acme/tools/node_modules/thread")

    let projects = try tree.projects()

    #expect(projects.keys.sorted() == ["acme", "acme/loom", "acme/spindle"])
    #expect(projects["acme"]?.folders == 1)
}

@Test func withoutAGitAProjectIsTheFirstFolderBelowTheCodeFolder() throws {
    let tree = try FolderTree()
    try tree.write("acme/loom/node_modules/thread", "acme/spindle/node_modules/thread")
    // One that lies in the code folder itself belongs to it.
    try tree.write("node_modules/thread")

    let projects = try tree.projects()

    #expect(projects.keys.sorted() == [".", "acme"])
    #expect(projects["acme"]?.folders == 2)
    #expect(projects["."]?.folders == 1)
}

@Test func aCodeFolderWithAGitIsAProject() throws {
    let tree = try FolderTree()
    try tree.write(".git/HEAD", "acme/loom/node_modules/thread")

    #expect(try tree.projects().keys.sorted() == ["."])
}

@Test func aProjectWasTouchedWhenOneOfItsFilesWasLastChanged() throws {
    let tree = try FolderTree()
    try tree.write(
        "loom/.git/HEAD", "loom/main.js", "loom/sources/warp.js", "loom/node_modules/thread")
    // Reading a file is no touch, and the date of a folder says nothing.
    try tree.date("loom/main.js", used: day(9), changed: day(2))
    try tree.date("loom/sources/warp.js", day(1))
    try tree.date("loom/.git/HEAD", day(8))
    try tree.date("loom/node_modules/thread", day(7))
    for folder in ["loom/.git", "loom/node_modules", "loom/sources", "loom"] {
        try tree.date(folder, day(9))
    }

    #expect(try tree.projects()["loom"]?.lastTouched == day(2))
}

@Test func theGitOfASubmoduleAndItsDependenciesAreNoTouch() throws {
    let tree = try FolderTree()
    try tree.write("loom/.git/HEAD", "loom/main.js", "loom/node_modules/thread")
    try tree.write("loom/weft/.git", "loom/weft/weft.js", "loom/weft/node_modules/thread")
    try tree.date("loom/main.js", day(1))
    try tree.date("loom/weft/.git", day(8))
    try tree.date("loom/weft/weft.js", day(3))
    try tree.date("loom/weft/node_modules/thread", day(7))

    let projects = try tree.projects()

    // A change in a submodule is a touch of the project around it, too.
    #expect(projects["loom"]?.lastTouched == day(3))
    #expect(projects["loom/weft"]?.lastTouched == day(3))
    try tree.date("loom/main.js", day(4))
    #expect(try tree.projects()["loom"]?.lastTouched == day(4))
    #expect(try tree.projects()["loom/weft"]?.lastTouched == day(3))
}

@Test func aProjectWasNeverTouchedLaterThanNow() throws {
    let tree = try FolderTree()
    try tree.write("loom/main.js", "loom/node_modules/thread")
    try tree.date("loom/main.js", Date() + 86_400)

    let touched = try #require(try tree.projects()["loom"]?.lastTouched)

    #expect(touched <= Date())
}

/// One file from a bad archive would else keep a dead project alive for good.
@Test func aDateInTheFutureDoesNotHideWhenAProjectWasTouched() throws {
    let tree = try FolderTree()
    try tree.write("loom/main.js", "loom/weft/ahead.js", "loom/node_modules/thread")
    try tree.date("loom/main.js", day(1))
    try tree.date("loom/weft/ahead.js", Date() + 86_400)

    #expect(try tree.projects()["loom"]?.lastTouched == day(1))
}

/// Such a date is left out, and yet there is a file: also the project around the folder that it lies in was touched.
@Test func aProjectWithDatesInTheFutureInAFolderBelowOnlyWasTouchedNow() throws {
    let tree = try FolderTree()
    try tree.write("loom/weft/ahead.js", "loom/node_modules/thread")
    try tree.date("loom/weft/ahead.js", Date() + 86_400)
    let before = Date()

    let touched = try #require(try tree.projects()["loom"]?.lastTouched)

    #expect(touched >= before && touched <= Date())
}

@Test func aProjectWithoutFilesOfItsOwnHasNoDate() throws {
    let tree = try FolderTree()
    try tree.write("loom/node_modules/thread", "loom/.git/HEAD")

    #expect(try tree.projects()["loom"] != nil)
    #expect(try tree.projects()["loom"]?.lastTouched == nil)
}

/// What lies directly in the code folder is on level 1.
@Test func nothingBelowTheEighthLevelIsLookedAt() throws {
    let tree = try FolderTree()
    let seven = "1/2/3/4/5/6/7"
    try tree.write("\(seven)/node_modules/a/b/thread", "eight/2/3/4/5/6/7/8/node_modules/thread")

    let projects = try tree.projects()

    #expect(projects.keys.sorted() == ["1"])
    // One on the eighth level is measured whole.
    #expect(
        try projects["1"]?.bytes
            == tree.bytesOnDisk(
                of: "\(seven)/node_modules", "\(seven)/node_modules/a",
                "\(seven)/node_modules/a/b", "\(seven)/node_modules/a/b/thread"))
}

@Test func aFileOnTheEighthLevelIsATouchAndOneBelowIsNot() throws {
    let tree = try FolderTree()
    let seven = "loom/2/3/4/5/6/7"
    try tree.write("loom/node_modules/thread", "\(seven)/eighth", "\(seven)/8/ninth")
    try tree.date("\(seven)/eighth", day(1))
    try tree.date("\(seven)/8/ninth", day(2))

    #expect(try tree.projects()["loom"]?.lastTouched == day(1))
}

@Test func aFileWithSeveralLinksIsCountedOnceInAProject() throws {
    let tree = try FolderTree()
    try tree.write(70_000, bytesTo: "loom/node_modules/thread")
    for folder in ["loom/web/node_modules", "spindle/node_modules"] {
        try tree.makeFolder(folder)
        try FileManager.default.linkItem(
            atPath: "\(tree.path)/loom/node_modules/thread",
            toPath: "\(tree.path)/\(folder)/thread")
    }

    let projects = try tree.projects()

    let thread = try tree.bytesOnDisk(of: "loom/node_modules/thread")
    #expect(projects["loom"]?.folders == 2)
    #expect(
        try projects["loom"]?.bytes
            == thread + tree.bytesOnDisk(of: "loom/node_modules", "loom/web/node_modules"))
    // Another project has it too.
    #expect(try projects["spindle"]?.bytes == thread + tree.bytesOnDisk(of: "spindle/node_modules"))
}

@Test func whatCannotBeReadInACodeFolderIsPassedOver() throws {
    let tree = try FolderTree()
    try tree.write("loom/node_modules/thread", "loom/closed/node_modules/thread")
    try tree.write("closed/node_modules/thread", "spindle/node_modules/thread")
    try tree.close("loom/closed")
    try tree.close("closed")
    try tree.close("spindle/node_modules")

    let projects = try tree.projects()

    #expect(projects.keys.sorted() == ["loom"])
    #expect(projects["loom"]?.folders == 1)
}

/// The walk stops at another volume, and a walk of its own on such a folder would take that volume for its start. No
/// test can mount one: this one says what the volume of a folder is.
@Test func aDependencyFolderOnAnotherVolumeIsNotMeasured() throws {
    let tree = try FolderTree()
    try tree.write("loom/node_modules/thread", "loom/package.json", "loom/.next/thread")

    let found = ProjectSearch.projects(
        in: tree.path, goesOn: { true }, volume: { $0.name == "node_modules" ? 2 : 1 })

    #expect(found?.map(\.folders) == [1])
    #expect(try found?.first?.bytes == tree.bytesOnDisk(of: "loom/.next", "loom/.next/thread"))
}

/// What keeps the walk itself on the volume that it started on can be seen with a second volume only.
@Test func theWalkIsAskedToStayOnItsVolume() {
    #expect(FolderWalk.options & FTS_XDEV != 0)
}

@Test func aCodeFolderThatCannotBeOpenedHasNoProjects() throws {
    let tree = try FolderTree()
    try tree.makeFolder("closed")
    try tree.close("closed")
    let scanner = FtsFolderScanner()

    #expect(scanner.projects(in: "\(tree.path)/closed") { true } == [])
    #expect(scanner.projects(in: "\(tree.path)/missing") { true } == [])
    #expect(!scanner.opens("\(tree.path)/closed"))
    #expect(!scanner.opens("\(tree.path)/missing"))
}

/// The walk follows no link, also at its start: the chooser gives a chosen one as what it leads to.
@Test func aCodeFolderThatIsALinkIsNotOpenedAndTheChooserResolvesIt() throws {
    let tree = try FolderTree()
    try tree.makeFolder("looms")
    try FileManager.default.createSymbolicLink(
        atPath: "\(tree.path)/link", withDestinationPath: "\(tree.path)/looms")
    let scanner = FtsFolderScanner()

    #expect(scanner.opens("\(tree.path)/looms"))
    #expect(!scanner.opens("\(tree.path)/link"))

    let resolved = CodeFolder.resolved(
        URL(filePath: "\(tree.path)/link/", directoryHint: .isDirectory))
    #expect(resolved.hasSuffix("/looms"))
    #expect(scanner.opens(resolved))
}

/// Before the walk, in it, and inside a dependency folder.
@Test(arguments: [1, 3, 20])
func aSearchThatIsCutOffGivesNothing(limit: Int) throws {
    let tree = try FolderTree()
    for number in 0..<100 {
        try tree.write("loom/node_modules/thread\(number)")
    }
    var asked = 0

    let found = FtsFolderScanner().projects(in: tree.path) {
        asked += 1
        return asked < limit
    }

    #expect(found == nil)
    #expect(asked == limit)
}

/// Here only the measuring of the dependency folder hears no: the walk of the code folder must not go on to an end
/// without it.
@Test func aDependencyFolderThatIsNotMeasuredToItsEndLeavesNoProjects() throws {
    let tree = try FolderTree()
    for number in 0..<100 {
        try tree.write("loom/node_modules/thread\(number)")
    }
    var asked = 0

    let found = FtsFolderScanner().projects(in: tree.path) {
        asked += 1
        return asked != 20
    }

    #expect(found == nil)
}
