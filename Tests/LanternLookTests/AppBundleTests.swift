import Foundation
import LanternKit
import Testing

@Test func theAppNamesItselfAndStartsWithoutADockIcon() throws {
    let file = packageFolder.appending(path: "Sources/app/Info.plist")
    let info = try #require(
        try PropertyListSerialization.propertyList(from: Data(contentsOf: file), format: nil)
            as? [String: Any])

    #expect(info["LSUIElement"] as? Bool == true)
    #expect(info["CFBundleIdentifier"] as? String == "io.github.alxb1t.lantern")
    #expect(info["CFBundleName"] as? String == Lantern.name)
    #expect(info["CFBundleDisplayName"] as? String == Lantern.name)
}
