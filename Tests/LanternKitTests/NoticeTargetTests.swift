import Foundation
import Testing

@testable import LanternKit

/// macOS keeps a notification's entries, and gives them back at the click.
@Test(arguments: [
    NoticeTarget.health,
    .peak(DateInterval(start: noticeMorning(600.25), end: noticeMorning(900))),
])
func whatAClickOpensComesBackFromItsEntries(target: NoticeTarget) {
    #expect(NoticeTarget(target.entries) == target)
}

@Test(arguments: [
    [:], ["opens": "disk"], ["opens": "peak"], ["opens": "peak", "from": "12"],
    ["opens": "peak", "from": "noon", "until": "13"],
    ["opens": "peak", "from": "13", "until": "12"], ["from": "12", "until": "13"],
])
func entriesThatThisLanternDoesNotKnowOpenNothing(entries: [String: String]) {
    #expect(NoticeTarget(entries) == nil)
}
