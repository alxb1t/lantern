import AppKit
import SwiftUI
import Testing

@testable import LanternLook

// The row as macOS lays it out. It is on no screen.

/// A column of 100 points, so that the width of the row tells that it keeps nothing free beside its columns.
@MainActor
private func size(_ row: some View) -> CGSize {
    NSHostingView(rootView: row).fittingSize
}

@MainActor private var column: some View { Color.clear.frame(width: 100, height: 10) }

@MainActor
@Test func aRowIsAsWideAsItsColumns() {
    #expect(size(ListRow { column }) == CGSize(width: 100, height: 28))
}

@MainActor
@Test func aRowIsHigherWithAChart() {
    #expect(size(ListRow(hasChart: true) { column }).height == 32)
}

/// Its ground reaches out at both sides, and takes no room.
@MainActor
@Test func aRowThatCanBePressedIsAsLargeAsOneThatCannot() {
    let row = ListRowButton(press: {}, columns: { column })
    #expect(size(row) == CGSize(width: 100, height: 28))
}
