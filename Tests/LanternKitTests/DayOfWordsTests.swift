import Foundation
import Testing

@testable import LanternKit

/// A date that a test can move on.
@MainActor
private final class Almanac {
    var now = Date(timeIntervalSince1970: 1_800_000_000)
    var timesSaid = 0
}

@MainActor
private func day(_ almanac: Almanac) -> DayOfWords {
    DayOfWords(
        clock: { ClockStyle(has24Hours: true, timeZone: .gmt) }, date: { almanac.now })
}

@MainActor @Test func wordsAreSaidAnewOnceTheDayIsAnother() {
    let almanac = Almanac()
    let words = day(almanac)
    let turn = { words.turnOver { almanac.timesSaid += 1 } }

    // Nothing was said: there is nothing to say anew.
    turn()
    #expect(almanac.timesSaid == 0)

    #expect(words.now() == almanac.now)
    almanac.now += 60
    turn()
    #expect(almanac.timesSaid == 0)

    almanac.now += 86_400
    turn()
    #expect(almanac.timesSaid == 1)

    words.forget()
    turn()
    #expect(almanac.timesSaid == 1)
}

@MainActor @Test func aFollowingThatIsCancelledSaysNothingAnew() async {
    let almanac = Almanac()
    let words = day(almanac)
    _ = words.now()
    almanac.now += 86_400

    let following = Task { words.turnOver { almanac.timesSaid += 1 } }
    following.cancel()
    await following.value

    #expect(almanac.timesSaid == 0)
}
