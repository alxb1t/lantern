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

/// What reaches out of the content at the right has the padding of 20 there, less what a bar that shows has of it.
@Test func theRoomAtTheRightIsThePaddingLessTheBarThatShows() {
    #expect(ScrollPlace(seen: 300, content: 900).roomAtRight(ofBar: 17) == 3)
    #expect(ScrollPlace(seen: 300, content: 900).roomAtRight(ofBar: 15) == 5)
    #expect(ScrollPlace(seen: 300, content: 200).roomAtRight(ofBar: 17) == 20)
    #expect(ScrollPlace(seen: 300, content: 900).roomAtRight(ofBar: 0) == 20)
    #expect(ScrollPlace(seen: 300, content: 900).roomAtRight(ofBar: 24) == 0)
}

/// A stack that builds only what is seen guesses its height, and may guess less than where the view already stands. No
/// key goes the other way for that (plan 14, R10-6).
@Test func withAHeightThatIsGuessedTooLowNoKeyGoesTheOtherWay() {
    let place = ScrollPlace(offset: 700, seen: 300, content: 900)

    #expect(place.offset(after: .pageDown) == 700)
    #expect(place.offset(after: .down) == 700)
    #expect(place.offset(after: .pageUp) == 400)
    #expect(place.offset(after: .up) == 616)
}
