import Foundation
import LanternPretend
import Testing

@testable import LanternKit

/// A trial of a window removes the folder of an engine that it still holds: the record is closed before that (plan 13,
/// R8-11). The exclusive lock of the record says whether it is: while it is open, no other engine has the folder.
@Test func aClosedEngineHasLetGoOfItsRecordWhileItIsStillThere() async throws {
    let folder = try TemporaryFolder()
    let first = try Engine(mac: .pretend(), folder: folder.url)

    await first.close()

    _ = try Engine(mac: .pretend(), folder: folder.url)
    withExtendedLifetime(first) {}
}

/// What is at work beside the round writes into the record: a scan is over before it is closed.
@Test(.timeLimit(.minutes(1)))
func closeEndsAScanThatIsAtWork() async throws {
    let scanner = GateScanner(
        PretendFolderScanner([:]), holding: [KnownPlace.toolCaches.path(in: Mac.pretendHome)])
    defer { scanner.open() }
    let trial = try await EngineTrial(changing: { $0.folders = scanner })
    await trial.engine.scan()
    #expect(await trial.engine.diskState.progress != nil)

    await trial.engine.close()

    #expect(await trial.engine.diskState.progress == nil)
}
