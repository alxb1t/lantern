import AppKit
import LanternPretend
import SwiftUI
import Testing

@testable import LanternKit
@testable import LanternLook

private let width = 760.0
/// The window in which the content of each list fits, and that in which each is longer.
private let tall = 700.0
private let low = 440.0

/// The five lists of the window, each with a content of its pretend scene.
enum ListedView: CaseIterable, Sendable {
    case load, processes, services, disk, health

    /// The heights that hold its columns: the chart of Load and the list under it, and else all under the header.
    fileprivate var bands: [ClosedRange<Double>] {
        self == .load ? [100...240, 255...438] : [50...438]
    }

    @MainActor fileprivate func model() -> WindowModel {
        let (view, overview): (Topic, Overview) =
            switch self {
            case .load: (.load, LoadScene.now.overview)
            case .processes: (.hogs, HogsScene.processes.overview)
            case .services: (.hogs, HogsScene.services.overview)
            case .disk: (.disk, DiskScene.noCodeFolders.overview)
            case .health: (.health, HealthScene.now.overview)
            }
        let model = WindowModel(WindowContent(overview, clock: PopoverScene.clock), view: view)
        switch self {
        case .load: model.load = LoadScene.now.content
        case .processes: model.hogs = HogsScene.processes.content
        case .services: model.hogs = HogsScene.services.content
        case .disk: model.disk = DiskScene.noCodeFolders.content
        case .health: model.health = HealthScene.now.content
        }
        return model
    }
}

/// The window of the app on one list, drawn into a picture that says where things stand.
@MainActor
private final class ListTrial {
    let model: WindowModel
    let window: MainWindow

    init(_ list: ListedView) {
        keepTheTestsGoing()
        NSApplication.shared.setActivationPolicy(.accessory)
        model = list.model()
        window = MainWindow(WindowView(model))
        window.appearance = NSAppearance(named: .aqua)
        window.setContentSize(NSSize(width: width, height: tall))
        NSApplication.shared.activate()
        window.makeKeyAndOrderFront(nil)
        window.orderFrontRegardless()
        window.layoutIfNeeded()
    }

    func resize(height: Double) {
        window.setContentSize(NSSize(width: width, height: height))
        window.layoutIfNeeded()
    }

    func wait(_ name: String, until isSo: @MainActor () throws -> Bool) async throws {
        let limit = Duration.seconds(8)
        let end = ContinuousClock.now + limit
        while try !isSo() {
            guard ContinuousClock.now < end else {
                throw RanOut(
                    description: """
                        \(name): not so in \(limit). Window \(window.frame), keyboard: \
                        \(String(describing: window.firstResponder))
                        """)
            }
            try await Task.sleep(for: .milliseconds(20))
        }
    }

    /// What this says, once it has said the same three times in a row: SwiftUI may need some turns to put all in its
    /// place.
    func settled<Value: Equatable>(
        _ name: String, _ read: @MainActor () throws -> Value
    ) async throws -> Value {
        let limit = Duration.seconds(8)
        let end = ContinuousClock.now + limit
        var last = try read()
        var times = 1
        while times < 3 {
            guard ContinuousClock.now < end else {
                throw RanOut(description: "\(name) did not stand still in \(limit): \(last)")
            }
            try await Task.sleep(for: .milliseconds(100))
            let next = try read()
            times = next == last ? times + 1 : 1
            last = next
        }
        return last
    }

    /// The scroll view of the window: that of the view, for the sidebar has none.
    func scrollView() async throws -> NSScrollView {
        func search(_ view: NSView) -> NSScrollView? {
            if let scroll = view as? NSScrollView { return scroll }
            return view.subviews.lazy.compactMap(search).first
        }
        try await wait("the scroll view") { window.contentView.flatMap(search) != nil }
        return try #require(window.contentView.flatMap(search))
    }

    /// Gives this view a bar that takes room, as *Show scroll bars: Always* gives each. Only the view is told: no
    /// setting of the Mac is changed.
    func takeRoom(_ scroll: NSScrollView) {
        scroll.autohidesScrollers = true
        scroll.scrollerStyle = .legacy
        window.layoutIfNeeded()
    }

    /// What is in the window, and how many of its pixels make a point.
    private func picture() throws -> (NSBitmapImageRep, Double) {
        let content = try #require(window.contentView)
        content.layoutSubtreeIfNeeded()
        let picture = try #require(content.bitmapImageRepForCachingDisplay(in: content.bounds))
        content.cacheDisplay(in: content.bounds, to: picture)
        return (picture, Double(picture.pixelsWide) / content.bounds.width)
    }

    /// From the left of the window: where the last thing that is drawn between these heights ends, left of the margin
    /// where a bar stands. That is the end of the last column, for its hairline, its chart or its panel ends there.
    /// Each row of pixels is held against its own ground, in the padding at the left.
    func lastColumn(_ band: ClosedRange<Double>) throws -> Double {
        let (picture, scale) = try picture()
        let left = Int((Dimension.sidebarWidth.points + 4) * scale)
        var last = left
        var ground = [Int](repeating: 0, count: 5)
        var pixel = ground
        for y in Int(band.lowerBound * scale)..<Int(band.upperBound * scale) {
            picture.getPixel(&ground, atX: left, y: y)
            var x = Int((width - 18) * scale) - 1
            while x > last {
                picture.getPixel(&pixel, atX: x, y: y)
                if zip(pixel, ground).reduce(0, { $0 + abs($1.0 - $1.1) }) > 12 {
                    last = x
                    break
                }
                x -= 1
            }
        }
        return Double(last + 1) / scale
    }

    /// From the left of the window: where the right side of the ring that the keyboard draws ends, at this height, or 0
    /// without a ring.
    func ringEnd(at height: Double) throws -> Double {
        try ringSide(at: height).end
    }

    /// The right side of the ring at this height: where it ends, and how wide what is seen of it is. 0 without a ring.
    func ringSide(at height: Double) throws -> (end: Double, width: Double) {
        let (picture, scale) = try picture()
        let y = Int(height * scale)
        var x = picture.pixelsWide - 1
        let left = Int((width - 60) * scale)
        while x > left, !isAccent(picture, x, y) { x -= 1 }
        guard x > left else { return (0, 0) }
        let end = x + 1
        while x > left, isAccent(picture, x, y) { x -= 1 }
        return (Double(end) / scale, Double(end - x - 1) / scale)
    }

    /// The height of the middle of the ring that is round a row of a list, or 0 without one. It is found by the left
    /// side of the ring, which stands where the ground of a flush row begins.
    func rowRingMiddle() throws -> Double {
        let (picture, scale) = try picture()
        let x = Int(
            (Dimension.sidebarWidth.points + Dimension.contentPaddingSide.points
                - Space.four.points + 1) * scale)
        let ringed = (Int(60 * scale)..<Int(430 * scale)).filter { isAccent(picture, x, $0) }
        guard let first = ringed.first, let last = ringed.last else { return 0 }
        return Double(first + last) / 2 / scale
    }

    private func isAccent(_ picture: NSBitmapImageRep, _ x: Int, _ y: Int) -> Bool {
        guard let colour = picture.colorAt(x: x, y: y)?.usingColorSpace(.sRGB) else { return false }
        let value = ColourToken.accent.value(in: .aqua)
        let accent = [16, 8, 0].map { Double((value >> $0) & 0xFF) / 255 }
        let parts = [colour.redComponent, colour.greenComponent, colour.blueComponent]
        return zip(parts, accent).allSatisfy { abs(Double($0) - $1) < 0.12 }
    }
}

extension OnScreen.LanternWindowTests {
    /// Takes the keyboard with Tab past these stops, the first of which has it once the window is there.
    private func tab(_ trial: ListTrial, past stops: [String]) async throws {
        let window = trial.window
        // The sidebar takes the keyboard soon after the window is there.
        try await trial.wait("the sidebar with the keyboard") { window.firstResponder !== window }
        for stop in stops {
            let before = window.firstResponder
            let end = ContinuousClock.now + .seconds(8)
            while window.firstResponder === before {
                guard ContinuousClock.now < end else {
                    throw RanOut(description: "Tab from \(stop) does nothing")
                }
                try press(window, "\t", code: 48)
                try await Task.sleep(for: .milliseconds(50))
            }
        }
    }

    /// With a bar that takes room, what stands from the right stays where it is, whether the bar shows or not (plan 10,
    /// D15). The content is the same, and the window is made so low that it is longer than the window.
    @Test(.timeLimit(.minutes(1)), arguments: ListedView.allCases)
    func noColumnMovesWhenAScrollBarComes(_ list: ListedView) async throws {
        let trial = ListTrial(list)
        defer { trial.window.close() }
        let scroll = try await trial.scrollView()
        trial.takeRoom(scroll)
        try await trial.wait("no bar where the content fits") {
            scroll.contentView.frame.width == scroll.frame.width
        }
        func columns() throws -> [Double] { try list.bands.map { try trial.lastColumn($0) } }
        let fits = try await trial.settled("the columns where all fits", columns)

        trial.resize(height: low)
        // Without this the test would say nothing.
        try await trial.wait("a bar that takes room") {
            scroll.contentView.frame.width < scroll.frame.width
        }
        let longer = try await trial.settled("the columns beside a bar", columns)

        // Each ends at the padding of the window.
        #expect(fits.allSatisfy { abs($0 - (width - 20)) < 3 }, "\(fits)")
        #expect(longer == fits)
    }

    /// The ring round a whole list ends left of a bar that takes room and shows (plan 10, D17), and else stands 6 inside
    /// the edge.
    @Test(.timeLimit(.minutes(1)), arguments: [ListedView.processes, .health])
    func theRingOfAListEndsLeftOfABar(_ list: ListedView) async throws {
        let trial = ListTrial(list)
        defer { trial.window.close() }
        let window = trial.window
        let room = NSScroller.scrollerWidth(for: .regular, scrollerStyle: .legacy)
        trial.model.barRoom = room
        let scroll = try await trial.scrollView()
        trial.takeRoom(scroll)
        // To the list: in Hogs past the two switches, in Health at once.
        let stops =
            list == .processes
            ? ["the views", "the settings", "the list switch", "the period switch"]
            : ["the views", "the settings"]
        try await tab(trial, past: stops)
        try press(window, "\u{F701}", code: 125)
        try await trial.wait("a ring") { try trial.ringEnd(at: 250) > 0 }
        let fits = try await trial.settled("the ring where all fits") { try trial.ringEnd(at: 250) }

        trial.resize(height: low)
        try await trial.wait("a bar that takes room") {
            scroll.contentView.frame.width < scroll.frame.width
        }
        // The ring moves a turn or more after the bar has come, so it is waited for where it belongs.
        let edge = width - (scroll.frame.width - scroll.contentView.frame.width)
        try await trial.wait("the ring left of the bar") {
            let end = try trial.ringEnd(at: 250)
            return end > width - 60 && end <= edge
        }

        #expect(abs(fits - (width - 6)) < 2)
    }

    /// The ground and the ring of a row of Services reach out of the content, into the padding: beside a bar that
    /// takes room they end left of it (plan 10, D17), and the ring keeps its right side.
    @Test(.timeLimit(.minutes(1)))
    func theRingOfARowOfServicesEndsLeftOfABar() async throws {
        let trial = ListTrial(.services)
        defer { trial.window.close() }
        trial.model.barRoom = NSScroller.scrollerWidth(for: .regular, scrollerStyle: .legacy)
        let scroll = try await trial.scrollView()
        trial.takeRoom(scroll)
        try await tab(trial, past: ["the views", "the settings", "the list switch"])
        // Up at the first row stays there, and shows the ring round it.
        try press(trial.window, "\u{F700}", code: 126)
        try await trial.wait("a ring") { try trial.rowRingMiddle() > 0 }
        let middle = try await trial.settled("the ringed row") { try trial.rowRingMiddle() }
        let fits = try await trial.settled("the ring where all fits") {
            try trial.ringEnd(at: middle)
        }

        trial.resize(height: low)
        try await trial.wait("a bar that takes room") {
            scroll.contentView.frame.width < scroll.frame.width
        }
        let edge = width - (scroll.frame.width - scroll.contentView.frame.width)
        try await trial.wait("the right side of the ring, left of the bar") {
            let end = try trial.ringEnd(at: middle)
            return end > width - 30 && end <= edge
        }

        // Without a bar it reaches out as far as ever.
        let reached = width - Dimension.contentPaddingSide.points + Space.four.points
        #expect(abs(fits - reached) < 2, "\(fits)")
    }

    /// The ring round the chart of Load reaches out of the content too: beside a bar that takes room it is whole.
    @Test(.timeLimit(.minutes(1)))
    func theRingOfTheChartIsWholeBesideABar() async throws {
        let trial = ListTrial(.load)
        defer { trial.window.close() }
        trial.model.barRoom = NSScroller.scrollerWidth(for: .regular, scrollerStyle: .legacy)
        let scroll = try await trial.scrollView()
        trial.takeRoom(scroll)
        try await tab(trial, past: ["the views", "the settings"])
        try press(trial.window, "\u{F702}", code: 123)
        let edgeOfContent = width - Dimension.contentPaddingSide.points
        try await trial.wait("a ring") { try trial.ringEnd(at: 170) > edgeOfContent }
        let fits = try await trial.settled("the ring where all fits") {
            try trial.ringSide(at: 170).width
        }

        trial.resize(height: low)
        try await trial.wait("a bar that takes room") {
            scroll.contentView.frame.width < scroll.frame.width
        }
        let edge = width - (scroll.frame.width - scroll.contentView.frame.width)
        try await trial.wait("the whole ring, left of the bar") {
            let side = try trial.ringSide(at: 170)
            return side.end > edgeOfContent && side.end <= edge && side.width >= fits
        }
    }

    /// With the kind of bar that lies over the content nothing is moved: the content is as wide as the view, and the
    /// last column and the ring of a list stand where they stand without a bar (plan 10, *The lists*).
    @Test(.timeLimit(.minutes(1)), arguments: ListedView.allCases)
    func aBarThatLiesOverMovesNothing(_ list: ListedView) async throws {
        let trial = ListTrial(list)
        defer { trial.window.close() }
        let scroll = try await trial.scrollView()
        scroll.autohidesScrollers = true
        scroll.scrollerStyle = .overlay
        trial.window.layoutIfNeeded()
        let hasRing = list == .processes || list == .health
        if hasRing {
            let switches = ["the list switch", "the period switch"]
            try await tab(
                trial,
                past: ["the views", "the settings"] + (list == .processes ? switches : []))
            try press(trial.window, "\u{F701}", code: 125)
            try await trial.wait("a ring") { try trial.ringEnd(at: 250) > 0 }
        }
        func columns() throws -> [Double] { try list.bands.map { try trial.lastColumn($0) } }
        let fits = try await trial.settled("the columns where all fits", columns)

        trial.resize(height: low)
        try await trial.wait("a content longer than the window") {
            (scroll.documentView?.frame.height ?? 0) > scroll.contentView.frame.height
        }
        let longer = try await trial.settled("the columns of the longer content", columns)

        #expect(scroll.scrollerStyle == .overlay)
        #expect(scroll.contentView.frame.width == scroll.frame.width)
        #expect(longer == fits)
        // The bar may lie over the ring while it is seen.
        if hasRing {
            try await trial.wait("the ring at its place") {
                abs(try trial.ringEnd(at: 250) - (width - Space.three.points)) < 2
            }
        }
    }

    /// The real reading: what a bar takes, and that it is told when macOS says that another kind is set. The test posts
    /// that notice to this process alone, and sets nothing.
    @Test(.timeLimit(.minutes(1)))
    func theScrollBarsOfTheMacAreReadAndTold() async throws {
        final class Told { var times = 0 }
        let told = Told()
        let bars = MacScrollBars()
        bars.listen { told.times += 1 }
        #expect(bars.room == 0 || bars.room > 10)

        NotificationCenter.default.post(
            name: NSScroller.preferredScrollerStyleDidChangeNotification, object: nil)

        let end = ContinuousClock.now + .seconds(8)
        while told.times == 0 {
            guard ContinuousClock.now < end else { throw RanOut(description: "Nothing was told") }
            try await Task.sleep(for: .milliseconds(10))
        }
    }

    /// The window goes by the kind of scroll bar that the Mac has, also when the user sets another while it is open.
    @Test(.timeLimit(.minutes(1)))
    func theWindowGoesByTheKindOfScrollBarAlsoAsItChanges() async throws {
        keepTheTestsGoing()
        NSApplication.shared.setActivationPolicy(.accessory)
        let folder = FileManager.default.temporaryDirectory.appending(
            path: "lantern-test-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let engine = try Engine(mac: .pretend(), folder: folder)
        let bars = PretendScrollBars(15)
        let lantern = LanternWindow(
            engine: AppEngine { engine }, memory: WindowMemory(folder: folder),
            actions: PretendFileActions(), settings: .pretend(engine), scrollBars: bars)
        defer { lantern.window?.close() }
        lantern.open(.load)
        let end = ContinuousClock.now + .seconds(8)
        while lantern.window?.isVisible != true {
            guard ContinuousClock.now < end else { throw RanOut(description: "No window") }
            try await Task.sleep(for: .milliseconds(10))
        }

        #expect(lantern.barRoom == 15)
        bars.room = 0
        #expect(lantern.barRoom == 0)
    }
}
