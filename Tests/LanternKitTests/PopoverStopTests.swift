import Testing

@testable import LanternKit

/// The buttons that these keys go to, one after the other.
private func stops(_ keys: PopoverKey..., from start: PopoverStop? = nil) -> [PopoverStop?] {
    var stop = start
    return keys.map {
        stop = $0.moves(from: stop)
        return stop
    }
}

@Test func theArrowsGoFromRowToRow() {
    #expect(
        stops(.down, .down, .down, .down, .down)
            == [.row(.load), .row(.disk), .row(.hogs), .row(.health), .row(.health)])
    #expect(
        stops(.up, .up, .up, .up, .up)
            == [.row(.health), .row(.hogs), .row(.disk), .row(.load), .row(.load)])
}

@Test func anArrowLeavesTheFooterUpwards() {
    #expect(stops(.up, from: .settings) == [.row(.health)])
    #expect(stops(.up, from: .openLantern) == [.row(.health)])
    #expect(stops(.down, from: .openLantern) == [.openLantern])
}

@Test func tabReachesEveryButtonAndGoesRound() {
    #expect(
        stops(.next, .next, .next, .next, .next, .next, .next) == [
            .row(.load), .row(.disk), .row(.hogs), .row(.health), .openLantern, .settings,
            .row(.load),
        ])
    #expect(stops(.back, .back) == [.settings, .openLantern])
    #expect(stops(.back, from: .row(.load)) == [.settings])
}

@Test func theOtherKeysMoveNothing() {
    #expect(stops(.press, .close, .quit) == [nil, nil, nil])
    #expect(stops(.press, from: .row(.hogs)) == [.row(.hogs)])
}

@Test func aButtonOpensWhatItNames() {
    #expect(
        PopoverStop.all.map(\.destination) == [
            .view(.load), .view(.disk), .view(.hogs), .view(.health), .lastView, .settings,
        ])
}
