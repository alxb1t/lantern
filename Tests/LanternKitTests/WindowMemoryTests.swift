import Foundation
import LanternPretend
import Testing

@testable import LanternKit

#if canImport(CoreGraphics)
    import CoreGraphics
#endif

/// The screen of a small Mac without its menu bar, and one at its right.
private let screens = [
    CGRect(x: 0, y: 0, width: 1_512, height: 944),
    CGRect(x: 1_512, y: 200, width: 1_920, height: 1_055),
]
private let least = CGSize(width: 680, height: 440)

private func opened(
    _ x: Double, _ y: Double, _ width: Double = 760, _ height: Double = 520,
    on screens: [CGRect] = screens
) -> CGRect? {
    WindowPlace(frame: CGRect(x: x, y: y, width: width, height: height), view: .load)
        .frame(on: screens, least: least)
}

@Test func aWindowOpensWhereItWas() {
    #expect(opened(200, 300) == CGRect(x: 200, y: 300, width: 760, height: 520))
    #expect(opened(1_800, 600, 900, 600) == CGRect(x: 1_800, y: 600, width: 900, height: 600))
    // Partly outside, where the user has put it, but with its top in reach.
    #expect(opened(-600, 300)?.minX == -600)
    #expect(opened(1_200, -300)?.origin == CGPoint(x: 1_200, y: -300))
    #expect(WindowPlace().frame(on: screens, least: least) == nil)
}

@Test func aWindowOnNoScreenIsBroughtOntoOne() {
    // The second screen is gone.
    #expect(
        opened(1_800, 600, on: [screens[0]]) == CGRect(x: 752, y: 424, width: 760, height: 520))
    #expect(opened(-5_000, -5_000)?.origin == .zero)
    // Onto the nearest.
    #expect(opened(4_000, 600)?.maxX == screens[1].maxX)
    // Its top alone can be taken hold of: here that is above the screen.
    #expect(opened(200, 940)?.maxY == 944)
    // One that is larger than the screen fills it.
    #expect(opened(5_000, 0, 1_900, 1_050, on: [screens[0]]) == screens[0])
}

@Test func aSizeOfNoUseIsNotKept() {
    #expect(opened(200, 300, 10, 10)?.size == least)
    #expect(opened(200, 300, 760, 520, on: []) == nil)
    #expect(opened(.infinity, 300) == nil)
    #expect(opened(200, .nan) == nil)
}

// The file.

@MainActor
private func file(in folder: TemporaryFolder) -> URL { folder.url.appending(path: "window.json") }

/// Who may do what with it.
private func rights(of file: URL) throws -> Int? {
    try FileManager.default.attributesOfItem(atPath: file.path)[.posixPermissions] as? Int
}

@MainActor
@Test func sizePlaceAndViewComeBackAfterANewStart() throws {
    let folder = try TemporaryFolder()
    let frame = CGRect(x: 120.5, y: 80, width: 900, height: 600)
    let first = WindowMemory(folder: folder.url)
    #expect(first.place == WindowPlace(frame: nil, view: .load))
    first.remember { $0.frame = frame }
    first.remember { $0.view = .disk }
    first.finish()

    #expect(WindowMemory(folder: folder.url).place == WindowPlace(frame: frame, view: .disk))
    #expect(try rights(of: file(in: folder)) == 0o600)

    // Again, over the file that is there.
    first.remember { $0.view = .health }
    first.finish()
    #expect(WindowMemory(folder: folder.url).place.view == .health)
    #expect(try rights(of: file(in: folder)) == 0o600)
    #expect(try FileManager.default.contentsOfDirectory(atPath: folder.url.path) == ["window.json"])
}

@MainActor
@Test(.timeLimit(.minutes(1))) func aDragIsWrittenWhenItIsOverAndNotAtEachStep() async throws {
    let folder = try TemporaryFolder()
    let slow = WindowMemory(folder: folder.url, settle: .seconds(3_600))
    for step in 0..<100 {
        slow.remember { $0.frame = CGRect(x: step, y: 0, width: 760, height: 520) }
    }
    try await Task.sleep(for: .milliseconds(50))
    #expect(!FileManager.default.fileExists(atPath: file(in: folder).path))

    let memory = WindowMemory(folder: folder.url, settle: .milliseconds(20))
    for step in 0..<100 {
        memory.remember { $0.frame = CGRect(x: step, y: 0, width: 760, height: 520) }
    }
    try await wait { WindowMemory(folder: folder.url).place.frame?.minX == 99 }
}

@MainActor
@Test func whatHasNotChangedIsNotWritten() throws {
    let folder = try TemporaryFolder()
    let memory = WindowMemory(folder: folder.url)
    memory.remember { $0.view = .load }
    memory.finish()
    #expect(!FileManager.default.fileExists(atPath: file(in: folder).path))
}

@MainActor
@Test(arguments: [
    "", "no file of the app", "{}", #"{"view":"Lamp"}"#, #"{"view":"disk","frame":[[1,2],[3]]}"#,
])
func aBrokenFileGivesTheDefaults(content: String) throws {
    let folder = try TemporaryFolder()
    try folder.write(Data(content.utf8), to: file(in: folder))

    #expect(WindowMemory(folder: folder.url).place == WindowPlace())
}

@MainActor
@Test func aFileThatCannotBeWrittenIsSaid() throws {
    let folder = try TemporaryFolder()
    let taken = folder.url.appending(path: "taken")
    try folder.write(Data("no folder".utf8), to: taken)
    var said: [String] = []
    let memory = WindowMemory(folder: taken, outside: .pretend(say: { said.append($0) }))
    memory.remember { $0.view = .hogs }
    memory.finish()

    #expect(said.count == 1)
    #expect(said.first?.hasPrefix("The place of the window could not be written: ") == true)
    #expect(memory.place.view == .hogs)
}
