import Foundation
import LanternKit
import Testing

/// The signatures of the Mac that the tests run on.
struct LiveSignature {
    /// A program of macOS is signed by Apple, and names no team.
    @Test func aProgramOfMacOSNamesNoTeam() {
        #expect(SecuritySignatureReader().read("/bin/ls").value == Signature(team: nil))
    }

    /// So a file without a signature is told apart from one that cannot be read.
    @Test func aFileWithoutASignatureIsReadAndNamesNoTeam() throws {
        let file = FileManager.default.temporaryDirectory.appending(
            path: "lantern-test-\(UUID().uuidString)")
        try Data("loom".utf8).write(to: file)
        defer { try? FileManager.default.removeItem(at: file) }

        #expect(SecuritySignatureReader().read(file.path).value == Signature(team: nil))
    }

    @Test func aFileThatIsNotThereHasNoSignature() {
        #expect(
            SecuritySignatureReader().read("/nowhere/loom").value
                == Signature(team: nil, isThere: false))
    }
}
