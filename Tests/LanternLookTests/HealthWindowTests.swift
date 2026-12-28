import AppKit
import LanternPretend
import SwiftUI
import Testing

@testable import LanternKit
@testable import LanternLook

/// Five rows with a trend each and the line of the first days: more than the smallest window shows.
private let content: HealthContent = {
    let trend = HealthTrend(
        marks: .reports([1]), age: .firstDay, meaning: "per week", label: "Crashes: 1 report.")
    let rows = HealthValue.allCases.filter { $0 != .disk }.map { value in
        HealthRow(
            value: value, name: value.rawValue, status: .ok, figure: .value("80%"),
            unit: "of design capacity", line: "244 of 1000 cycles. Condition: Normal.",
            trend: trend)
    }
    return HealthContent(firstDays: "Trends start today, with one reading each.", rows: rows)
}()

extension OnScreen.LanternWindowTests {
    /// Tab goes from the sidebar into the view, and there the keys scroll it. Where the scroll view stands says how far.
    @Test(.timeLimit(.minutes(1)))
    func inTheSmallestWindowTheKeyboardScrollsHealth() async throws {
        keepTheTestsGoing()
        NSApplication.shared.setActivationPolicy(.accessory)
        let model = WindowModel(
            WindowContent(PopoverScene.normal.overview, clock: PopoverScene.clock), view: .health)
        model.health = content
        let window = MainWindow(WindowView(model))
        defer { window.close() }
        window.setContentSize(NSSize(width: 680, height: 440))
        NSApplication.shared.activate()
        window.makeKeyAndOrderFront(nil)
        window.orderFrontRegardless()
        window.layoutIfNeeded()

        func send(
            _ name: String, until isDone: @MainActor () -> Bool,
            by act: @MainActor () throws -> Void
        ) async throws {
            let end = ContinuousClock.now + .seconds(8)
            while !isDone() {
                guard ContinuousClock.now < end else {
                    Issue.record(
                        "\(name) does nothing. Keyboard: \(String(describing: window.firstResponder))"
                    )
                    return
                }
                try act()
                try await Task.sleep(for: .milliseconds(50))
            }
        }
        // The sidebar takes the keyboard soon after the window is there.
        try await send("the sidebar", until: { window.firstResponder !== window }, by: {})
        for name in ["Tab from the views", "Tab from the settings"] {
            let before = window.firstResponder
            try await send(
                name, until: { window.firstResponder !== before },
                by: { try press(window, "\t", code: 48) })
        }
        let scroll = try #require(scrollView(in: window))
        /// From the top of what is scrolled.
        func offset() -> Double { scroll.contentView.bounds.origin.y }
        let start = offset()
        func key(
            _ name: String, _ characters: String, code: UInt16, until isDone: @MainActor () -> Bool
        ) async throws {
            try await send(name, until: isDone, by: { try press(window, characters, code: code) })
        }

        try await key("Page Down", "\u{F72D}", code: 121) { offset() > start + 1 }
        try await key("Page Up", "\u{F72C}", code: 116) { abs(offset() - start) < 1 }
        try await key("Down", "\u{F701}", code: 125) { offset() > start + 1 }
        try await key("Up", "\u{F700}", code: 126) { abs(offset() - start) < 1 }
    }

    /// The scroll view of the window: that of the view, for the sidebar has none.
    private func scrollView(in window: NSWindow) -> NSScrollView? {
        func search(_ view: NSView) -> NSScrollView? {
            if let scroll = view as? NSScrollView { return scroll }
            return view.subviews.lazy.compactMap(search).first
        }
        return window.contentView.flatMap(search)
    }
}
