import LanternKit
import Testing

/// The signatures of the Mac that the tests run on.
struct LiveSignature {
    /// A program of macOS is signed by Apple, and names no team.
    @Test func aProgramOfMacOSNamesNoTeam() {
        #expect(SecuritySignatureReader().read("/bin/ls").value == Signature(team: nil))
    }

    @Test func aFileThatIsNotThereHasNoSignature() {
        #expect(SecuritySignatureReader().read("/nowhere/loom").value == nil)
    }
}
