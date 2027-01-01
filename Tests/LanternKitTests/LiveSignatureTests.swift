import Foundation
import Testing

@testable import LanternKit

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

    /// The system's interface is not handed a named pipe: it could wait on it for good, and with it every question
    /// after it (plan 11, R1-4).
    @Test(.timeLimit(.minutes(2)))
    func aNamedPipeHasNoSignatureAndHoldsNothingUp() async throws {
        let pipe = FileManager.default.temporaryDirectory.appending(
            path: "lantern-test-\(UUID().uuidString)")
        try #require(mkfifo(pipe.path, 0o700) == 0)
        defer {
            // Lets go of a reader that waits on the pipe after all.
            let writer = open(pipe.path, O_WRONLY | O_NONBLOCK)
            if writer >= 0 { close(writer) }
            try? FileManager.default.removeItem(at: pipe)
        }
        let asker = Asker<Signature>(patience: .seconds(20))

        #expect(await asker.ask { SecuritySignatureReader().read(pipe.path).value } == nil)
        #expect(
            await asker.ask { SecuritySignatureReader().read("/bin/ls").value }
                == Signature(team: nil))
    }

    /// A folder is still asked: it is how a bundle is signed.
    @Test func aBundleOfMacOSNamesNoTeam() {
        #expect(
            SecuritySignatureReader().read("/System/Applications/Calculator.app").value
                == Signature(team: nil))
    }

    @Test func aFileThatIsNotThereHasNoSignature() {
        #expect(
            SecuritySignatureReader().read("/nowhere/loom").value
                == Signature(team: nil, isThere: false))
    }
}
