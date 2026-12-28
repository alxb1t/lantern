import AppKit
import SwiftUI
import Testing

@testable import LanternLook

// The row as macOS lays it out. It is on no screen.

/// A column of 100 points, so that the width of the row tells what it keeps free beside its columns.
@MainActor
private func size(_ row: some View) -> CGSize {
    NSHostingView(rootView: row).fittingSize
}

@MainActor private var column: some View { Color.clear.frame(width: 100, height: 10) }

/// 6 at the left, the column, 10 before the slot of 116, and 6 at the right.
private let width = 238.0

@MainActor
@Test(arguments: [false, true])
func aRowKeepsItsSlotWithAndWithoutItsControls(isHovered: Bool) {
    let row = ListRow(isHovered: isHovered) {
        column
    } controls: {
        SymbolButton(.showInFinder)
        SymbolButton(.copyPath)
    }
    #expect(size(row) == CGSize(width: width, height: 28))
    #expect(size(ListRow(isHovered: isHovered) { column }) == CGSize(width: width, height: 28))
}

@MainActor
private final class Measured { var width: CGFloat? }

/// As `Open System Settings` in a row of the services. A window that is never shown lays the row out.
@MainActor
@Test(.timeLimit(.minutes(1)))
func aControlThatIsWiderThanTheSlotKeepsItsWidth() async throws {
    let button = PushButton("Open System Settings")
    let whole = size(button.controlSize(.small)).width
    #expect(whole > RowLook.slot.width)

    let measured = Measured()
    let row = ListRow(keepsControls: true) {
        column
    } controls: {
        button.onGeometryChange(for: CGFloat.self, of: { $0.size.width }) { measured.width = $0 }
    }
    let window = NSWindow(
        contentRect: CGRect(x: 0, y: 0, width: width, height: 28), styleMask: .borderless,
        backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    defer { window.close() }
    window.contentView = NSHostingView(rootView: row)
    window.contentView?.layoutSubtreeIfNeeded()
    while measured.width == nil { try await Task.sleep(for: .milliseconds(10)) }

    #expect(abs((measured.width ?? 0) - whole) < 1)
}

@MainActor
@Test func aRowIsHigherWithAChartAndWithALineUnderItsName() {
    #expect(size(ListRow(hasChart: true) { column }).height == 32)
    #expect(size(ListRow(line: "a line") { column }).height == 50)
}

@MainActor
@Test func aRowThatCanBePressedIsAsLargeAsOneThatCannot() {
    let row = ListRowButton(press: {}, columns: { column })
    #expect(size(row) == CGSize(width: width, height: 28))
}
