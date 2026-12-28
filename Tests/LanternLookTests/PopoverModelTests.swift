import LanternKit
import LanternPretend
import Testing

@testable import LanternLook

/// A popover, and what was asked of the app by it, in order.
@MainActor
private final class Popover {
    private(set) var asked: [String] = []
    private(set) lazy var model = PopoverModel(
        PopoverContent(PopoverScene.normal.overview),
        open: { self.asked.append("open \($0)") }, close: { self.asked.append("close") },
        dismiss: { self.asked.append("dismiss") }, quit: { self.asked.append("quit") })
}

@MainActor
@Test func returnOpensTheRowThatTheArrowsWentTo() {
    let popover = Popover()
    #expect(popover.model.stop == nil)

    // With no row chosen there is nothing to open.
    popover.model.take(.press)
    #expect(popover.asked == [])

    popover.model.take(.down)
    popover.model.take(.down)
    #expect(popover.model.stop == .row(.disk))
    popover.model.take(.press)
    #expect(popover.asked == ["close", "open view(LanternKit.Topic.disk)"])
}

@MainActor
@Test func escapeClosesThePopoverAndCommandQQuitsLantern() {
    let popover = Popover()
    popover.model.take(.close)
    popover.model.take(.quit)
    #expect(popover.asked == ["dismiss", "quit"])
}

@MainActor
@Test func aClickOpensWhatItIsOn() {
    let popover = Popover()
    popover.model.press(.settings)
    popover.model.press(.openLantern)
    #expect(popover.asked == ["close", "open settings", "close", "open lastView"])
}
