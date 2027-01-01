import Foundation
import LanternPretend
import Testing

@testable import LanternKit

/// A pretend Mac on which these folders are there.
private func scanner(_ folders: [String]) -> PretendFolderScanner {
    PretendFolderScanner(
        Dictionary(
            uniqueKeysWithValues: folders.map {
                ("\(Mac.pretendHome)/\($0)", .read(FolderUse(bytes: 0, lastUsed: nil)))
            }))
}

private func settings(in folder: TemporaryFolder) throws -> [String: Any] {
    let data = try Data(contentsOf: folder.url.appending(path: "settings.json"))
    return try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
}

@Test func theFirstStartLooksForTheUsualCodeFoldersAndKeepsThem() async throws {
    let trial = try await EngineTrial(changing: {
        $0.folders = scanner(["src", "Developer", "Work", "Documents"])
    })

    await trial.run(for: .seconds(60))

    let found = ["\(Mac.pretendHome)/Developer", "\(Mac.pretendHome)/src"]
    #expect(await trial.engine.diskState.codeFolders == found)
    #expect(try settings(in: trial.folder)["codeFolders"] as? [String] == found)
}

@Test func theCodeFoldersAreLookedForOnceAlsoWhenThereWasNone() async throws {
    let folder = try TemporaryFolder()
    let time = PretendTime()
    do {
        let first = try await EngineTrial(in: folder, time: time)
        await first.run(for: .seconds(60))
    }

    let second = try await EngineTrial(
        in: folder, time: time, changing: { $0.folders = scanner(["Developer"]) })
    await second.run(for: .seconds(60))

    #expect(await second.engine.diskState.codeFolders == [])
    #expect(try settings(in: folder)["codeFolders"] as? [String] == [])
}

/// An entry of the file that this Lantern does not know stays in it when the file is written.
@Test func whatElseTheSettingsHoldIsNotLost() async throws {
    let folder = try TemporaryFolder()
    let file = folder.url.appending(path: "settings.json")
    try folder.write(Data(#"{"notify": {"overload": false}}"#.utf8), to: file)

    let trial = try await EngineTrial(in: folder, changing: { $0.folders = scanner(["Code"]) })
    await trial.run(for: .seconds(60))

    let kept = try settings(in: folder)
    #expect(kept["notify"] as? [String: Bool] == ["overload": false])
    #expect(kept["codeFolders"] as? [String] == ["\(Mac.pretendHome)/Code"])
}

@Test(arguments: ["", "not JSON", "[1, 2]", #"{"codeFolders": 7}"#])
func abrokenSettingsFileCountsAsNone(content: String) async throws {
    let folder = try TemporaryFolder()
    try folder.write(Data(content.utf8), to: folder.url.appending(path: "settings.json"))

    let trial = try await EngineTrial(in: folder, changing: { $0.folders = scanner(["Projects"]) })
    await trial.run(for: .seconds(60))

    #expect(await trial.engine.diskState.codeFolders == ["\(Mac.pretendHome)/Projects"])
}
