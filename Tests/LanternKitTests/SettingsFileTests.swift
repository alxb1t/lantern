import Foundation
import Testing

@testable import LanternKit

// The settings file of `main`, byte for byte (plan 16, D8). The literals are what `JSONSerialization` writes with
// `.prettyPrinted, .sortedKeys`, on a Mac as on Linux: a colon with a space on each side, and a slash with a backslash
// before it. Each name of a setting stands here as it is on disk: a property that is renamed turns these red.

/// Every setting at a value other than that of a first start, and entries that no Lantern knows.
private let everySetting = #"""
    {
      "appearance" : "dark",
      "codeFolders" : [
        "\/looms\/tëxtiles"
      ],
      "loom" : {
        "shuttle" : "com.acme.loom",
        "weft" : [
          3,
          false
        ]
      },
      "startsAtLogin" : false,
      "tellsOfHealth" : false,
      "tellsOfOverload" : false,
      "thread" : "com.acme.loom"
    }
    """#

private struct File {
    let folder: TemporaryFolder
    let url: URL

    init(_ text: String) throws {
        folder = try TemporaryFolder()
        url = folder.url.appending(path: "settings.json")
        try folder.write(Data(text.utf8), to: url)
    }

    var text: String {
        get throws { try #require(String(data: Data(contentsOf: url), encoding: .utf8)) }
    }
}

@Test func aFileOfMainIsReadWithEveryValueAndWrittenBackAsTheSameBytes() throws {
    let file = try File(everySetting)
    let store = SettingsStore(folder: file.folder.url)

    var read = Settings()
    read.startsAtLogin = false
    read.appearance = .dark
    read.tellsOfOverload = false
    read.tellsOfHealth = false
    read.codeFolders = ["/looms/tëxtiles"]
    #expect(store.now == read)

    // Written with nothing changed.
    try store.keepFound(codeFolders: ["/looms/tëxtiles"])
    #expect(try file.text == everySetting)

    // Each setting changed, and changed back.
    let changes: [(inout Settings) -> Void] = [
        { $0.startsAtLogin = true }, { $0.appearance = .auto }, { $0.tellsOfOverload = true },
        { $0.tellsOfHealth = true }, { $0.codeFolders = nil },
    ]
    for change in changes {
        try store.change(change)
        #expect(try file.text != everySetting)
        try store.change { $0 = read }
        #expect(try file.text == everySetting)
    }
}

/// An entry that holds no value that Lantern knows reads as at a first start, and what is written then holds that: under
/// a name that Lantern knows, nothing of what stood there is kept.
@Test func entriesWithValuesThatAreNotKnownReadAsAtAFirstStartAndAreWrittenAsThat() throws {
    let file = try File(
        #"""
        {
          "appearance" : "sepia",
          "codeFolders" : 3,
          "startsAtLogin" : "no",
          "tellsOfHealth" : "never",
          "tellsOfOverload" : null,
          "thread" : "com.acme.loom"
        }
        """#)
    let store = SettingsStore(folder: file.folder.url)
    #expect(store.now == Settings())

    try store.change { $0.tellsOfOverload = false }

    let written = #"""
        {
          "appearance" : "auto",
          "startsAtLogin" : true,
          "tellsOfHealth" : true,
          "tellsOfOverload" : false,
          "thread" : "com.acme.loom"
        }
        """#
    #expect(try file.text == written)
}
