import Foundation
import LanternKit
import Testing

@Test func theNameOnScreenIsLantern() {
    #expect(Lantern.name == "Lantern")
}

/// The data folder is named by the identifier (plan 13, D12): the one of the code is the one of the bundle that
/// `make app` puts together.
@Test func theIdentifierOfTheCodeIsThatOfTheBundle() throws {
    let plist = packageFolder.appending(path: "Sources/app/Info.plist")
    let info = try #require(
        try PropertyListSerialization.propertyList(from: Data(contentsOf: plist), format: nil)
            as? [String: Any])
    let makefile = try String(
        contentsOf: packageFolder.appending(path: "Makefile"), encoding: .utf8)

    #expect(info["CFBundleIdentifier"] as? String == Lantern.identifier)
    #expect(makefile.split(separator: "\n").contains("BUNDLE_ID := \(Lantern.identifier)"))
}
