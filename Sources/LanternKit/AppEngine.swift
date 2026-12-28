import Foundation

/// The engine as the app keeps it: one, at work from the app's start to its end.
public struct AppEngine: Sendable {
    private let opened: Result<Engine, any Error>

    /// Nothing when it was refused, such as for a record that cannot be opened. The app goes on without data then.
    public var engine: Engine? { try? opened.get() }

    public init(_ open: () throws -> Engine) {
        opened = Result(catching: open)
    }

    /// Runs until its task is cancelled, and is over when the engine has put all in order. Meanwhile it shows the icon each
    /// time that it changes, and says what goes wrong.
    @MainActor
    public func run(
        show: @escaping @MainActor (MenuBarIcon) -> Void,
        say: @escaping @MainActor (String) -> Void
    ) async {
        var rule = IconRule()
        show(rule.icon)
        let engine: Engine
        do {
            engine = try opened.get()
        } catch {
            say("The engine does not run: \(error)")
            while !Task.isCancelled { try? await Task.sleep(for: .seconds(86_400)) }
            return
        }
        let changes = await engine.changes()
        let follower = Task {
            for await change in changes {
                if case .notRecorded(let reason) = change {
                    say("A row could not be written: \(reason)")
                }
                let before = rule.icon
                await rule.follow(change, of: engine)
                if rule.icon != before { show(rule.icon) }
            }
        }
        await engine.run()
        follower.cancel()
        await follower.value
    }

    /// Lasts for as long as the popover is open, until its task is cancelled.
    @MainActor
    public func followPopover(
        clock: @escaping @MainActor () -> ClockStyle = { .system },
        show: @escaping @MainActor (PopoverContent) -> Void
    ) async {
        await follow({ PopoverContent($0, clock: clock()) }, show: show)
    }

    /// Lasts for as long as the window is seen, until its task is cancelled.
    @MainActor
    public func followWindow(
        clock: @escaping @MainActor () -> ClockStyle = { .system },
        show: @escaping @MainActor (WindowContent) -> Void
    ) async {
        await follow({ WindowContent($0, clock: clock()) }, show: show)
    }

    /// Lasts for as long as the Load view is seen, until its task is cancelled. It asks for no more reading: that the
    /// window does, which follows too. The load now and its processes are new at each reading; the day is read from
    /// the record when a row or a sleep was written, at the start, and when the data ends or comes back.
    @MainActor
    public func followLoad(
        clock: @escaping @MainActor () -> ClockStyle = { .system },
        show: @escaping @MainActor (LoadContent) -> Void
    ) async {
        guard let engine else {
            return show(LoadContent(LoadDay(at: Date()), nil, clock: clock()))
        }
        let changes = await engine.changes()
        var day = await engine.loadDay
        var now = await engine.now
        var last = LoadContent(day, now, clock: clock())
        if !Task.isCancelled { show(last) }
        for await change in changes {
            let isRecorded: Bool
            switch change {
            case .minute, .asleep: isRecorded = true
            case .load, .processes, .noData: isRecorded = false
            case .power, .services, .health, .notRecorded, .givesWay: continue
            }
            let next = await engine.now
            if isRecorded || (next == nil) != (now == nil) { day = await engine.loadDay }
            now = next
            let content = LoadContent(day, now, clock: clock())
            guard content != last, !Task.isCancelled else { continue }
            last = content
            show(content)
        }
    }

    /// Shows at once what was read last, and then each thing that is new, and meanwhile the engine reads as often as for a
    /// screen.
    @MainActor
    private func follow<Content: Equatable>(
        _ content: @MainActor (Overview) -> Content, show: @MainActor (Content) -> Void
    ) async {
        guard let engine else { return show(content(Overview())) }
        let changes = await engine.changes()
        await engine.setScreenOpen(true)
        var last = content(await engine.overview)
        if !Task.isCancelled { show(last) }
        for await change in changes where change.isInOverview {
            let next = content(await engine.overview)
            guard next != last, !Task.isCancelled else { continue }
            last = next
            show(next)
        }
        await engine.setScreenOpen(false)
    }
}

extension Engine.Change {
    /// Whether a screen may say something else of the four views after it.
    fileprivate var isInOverview: Bool {
        switch self {
        case .load, .noData, .power, .services, .health, .minute: true
        case .processes, .asleep, .notRecorded, .givesWay: false
        }
    }
}
