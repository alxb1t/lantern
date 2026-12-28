import Foundation
import LanternPretend
import Testing

@testable import LanternKit

/// What the view was told, in its order.
@MainActor
private final class Shown {
    var all: [HogsContent] = []
}

@MainActor
@Test func theSwitchesAreChosenAtOnceAndStayWhenTheViewIsLeft() async throws {
    let shown = Shown()
    let session = HogsSession(AppEngine { throw RecordError.inUse }) { shown.all.append($0) }
    #expect(session.content.list == .processes)
    #expect(session.content.period == .day)

    session.choose(HogsList.services)
    session.choose(HogsPeriod.week)
    #expect(shown.all.map(\.list) == [.services, .services])
    #expect(shown.all.map(\.period) == [.day, .week])

    session.leave()
    #expect(session.content.list == .services)
    #expect(session.content.period == .week)
}

@Test func theSwitchesHaveTheirWords() {
    #expect(HogsList.allCases.map(\.name) == ["Processes", "Services"])
    #expect(HogsPeriod.allCases.map(\.name) == ["24 hours", "7 days"])
}
