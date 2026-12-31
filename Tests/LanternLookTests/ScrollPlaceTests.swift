import Testing

@testable import LanternLook

@Test func upAndDownGoByThreeRowsAndThePageKeysByWhatIsSeen() {
    let place = ScrollPlace(offset: 200, seen: 300, content: 900)

    #expect(place.offset(after: .up) == 116)
    #expect(place.offset(after: .down) == 284)
    #expect(place.offset(after: .pageUp) == 0)
    #expect(place.offset(after: .pageDown) == 500)
}

@Test func theKeysStopAtBothEndsOfTheContent() {
    #expect(ScrollPlace(offset: 30, seen: 300, content: 900).offset(after: .up) == 0)
    #expect(ScrollPlace(offset: 560, seen: 300, content: 900).offset(after: .down) == 600)
    // All of it is seen: there is nowhere to go.
    #expect(ScrollPlace(offset: 0, seen: 300, content: 200).offset(after: .pageDown) == 0)
}

@Test func aBarThatTakesRoomShowsOnlyWhereTheContentIsLongerThanWhatIsSeen() {
    #expect(ScrollPlace(seen: 300, content: 900).room(ofBar: 15) == 15)
    #expect(ScrollPlace(seen: 300, content: 300).room(ofBar: 15) == 0)
    #expect(ScrollPlace(seen: 300, content: 200).room(ofBar: 15) == 0)
    // One that lies over the content takes none.
    #expect(ScrollPlace(seen: 300, content: 900).room(ofBar: 0) == 0)
}
