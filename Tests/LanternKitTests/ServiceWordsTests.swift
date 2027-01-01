import Foundation
import Testing

@testable import LanternKit

@Test(arguments: [
    (LastExit.never, "none"), (.code(0), "0"), (.code(78), "78"), (.signal(6), "signal 6"),
])
func theLastExitHasShortWords(lastExit: LastExit, words: String) {
    #expect(lastExit.inColumn == words)
}

@Test(arguments: [
    ([ServiceState.idle, .running], "2 services, none failing"),
    ([.failing], "1 service, 1 failing"),
    ([.crashLooping, .failing, .failing, .idle], "4 services, 1 crash-looping, 2 failing"),
    ([.crashLooping], "1 service, 1 crash-looping"),
])
func theHeaderCountsTheServicesAndThoseThatFail(states: [ServiceState], words: String) {
    let services = states.enumerated().map { number, state in
        KnownService(
            id: ServiceID(label: "com.acme.loom-\(number)", domain: .system), state: state,
            since: .distantPast, lastExit: .code(0), owner: .otherSoftware)
    }

    #expect(services.headline == words)
}
