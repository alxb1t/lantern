import Foundation
import LanternKit
import Testing

/// The app's `Info.plist`, as `make app` copies it into the bundle.
private func appInfo() throws -> [String: Any] {
    let file = packageFolder.appending(path: "Sources/app/Info.plist")
    return try #require(
        try PropertyListSerialization.propertyList(from: Data(contentsOf: file), format: nil)
            as? [String: Any])
}

@Test func theAppNamesItselfAndStartsWithoutADockIcon() throws {
    let info = try appInfo()

    #expect(info["LSUIElement"] as? Bool == true)
    #expect(info["CFBundleIdentifier"] as? String == "io.github.alxb1t.lantern")
    #expect(info["CFBundleName"] as? String == Lantern.name)
    #expect(info["CFBundleDisplayName"] as? String == Lantern.name)
}

// The version stands once, in the `Info.plist`, and the changelog says what is in it (plan 13, D3).
@Test func theVersionIsTheSameInBothKeysAndInTheChangelog() throws {
    let info = try appInfo()
    let version = try #require(info["CFBundleShortVersionString"] as? String)

    #expect(version == "1.0.0")
    #expect(info["CFBundleVersion"] as? String == version)
    let numbers = version.split(separator: ".", omittingEmptySubsequences: false)
    #expect(numbers.count == 3 && numbers.allSatisfy { Int($0) != nil })

    let changelog = try String(
        contentsOf: packageFolder.appending(path: "CHANGELOG.md"), encoding: .utf8)
    // The newest entry stands first: `## 1.0.0 · …`.
    let newest = try #require(changelog.split(separator: "\n").first { $0.hasPrefix("## ") })
    #expect(newest.split(separator: " ").dropFirst().first.map(String.init) == version)
}
