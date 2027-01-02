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

/// What is wrong with how a Makefile signs the app (plan 11, D2): it is signed ad hoc, with the hardened runtime and
/// with no entitlement. A line that goes on is one line, a comment is none, and a line holds several commands.
private func faultsOfTheSigning(in makefile: String) -> [String] {
    let lines = makefile.replacing("\\\n", with: " ").split(separator: "\n")
        .map { $0.trimmingCharacters(in: .whitespaces) }
        .filter { !$0.hasPrefix("#") }
    func signings(in line: String) -> [Substring] {
        line.split(separator: /&&|;|\|/)
            .filter { $0.contains("codesign ") && $0.contains(/\s(--sign|-[a-zA-Z]*s)[\s=]/) }
    }
    guard lines.contains(where: { !signings(in: $0).isEmpty }) else { return ["nothing is signed"] }
    return lines.filter { line in
        line.contains("entitlements")
            || signings(in: line).contains {
                !$0.contains("--options runtime ") || !$0.contains(#/\s(--sign|-s) - /#)
            }
    }
}

@Test func theAppIsSignedWithTheHardenedRuntimeAndNoEntitlement() throws {
    let makefile = try String(
        contentsOf: packageFolder.appending(path: "Makefile"), encoding: .utf8)
    #expect(faultsOfTheSigning(in: makefile) == [])
}

@Test(arguments: [
    #"codesign --force --sign - "$(BUNDLE)""#,
    #"codesign --force --options runtime --sign "Loom Weaver" "$(BUNDLE)""#,
    #"codesign --force --options runtime --entitlements loom.entitlements --sign - "$(BUNDLE)""#,
])
func aSigningThatGivesMoreIsFound(line: String) {
    #expect(faultsOfTheSigning(in: "app:\n\t\(line)\n") == [line])
}

private let rightSigning = #"codesign --force --options runtime --sign - "$(BUNDLE)""#

@Test(arguments: [
    #"@codesign --force --sign - "$(BUNDLE)""#,
    #"cd .build && codesign --force -s - Loom.app"#,
    #"echo loom; codesign --force --sign "Loom Weaver" Loom.app"#,
    "codesign --force --options runtime --sign - \\\n\t\t--entitlements loom.plist Loom.app",
    "SIGNING := --entitlements loom.plist",
])
func aSigningThatHidesInALineIsFound(line: String) {
    #expect(faultsOfTheSigning(in: "app:\n\t\(rightSigning)\n\t\(line)\n").count == 1)
}

@Test(arguments: [
    #"@codesign --force --options runtime -s - "$(BUNDLE)" && echo signed"#,
    #"codesign --verify --strict "$(BUNDLE)"; codesign -dv "$(BUNDLE)""#,
    "# No entitlements: codesign --sign.",
])
func aSigningThatGivesNoMoreIsLeftAlone(line: String) {
    #expect(faultsOfTheSigning(in: "app:\n\t\(rightSigning)\n\t\(line)\n") == [])
}
