import Foundation

/// The engine as the app keeps it: one, at work from the app's start to its end.
public struct AppEngine: Sendable {
    private let opened: Result<Engine, any Error>
    private let activity = ScreenActivity()

    /// Nothing when it was refused, such as for a record that cannot be opened. The app goes on without data then.
    public var engine: Engine? { try? opened.get() }

    /// Why there is none.
    private var trouble: Trouble? {
        if case .failure(let refusal) = opened { Trouble(refusal) } else { nil }
    }

    public init(_ open: () throws -> Engine) {
        opened = Result(catching: open)
    }

    /// Runs until its task is cancelled, and is over when the engine has put all in order, or `Limits.longestEnd`
    /// after the cancel, whatever has not returned by then: the record may be left at any moment. Meanwhile it shows the
    /// icon each time that it changes, and says what goes wrong. The app ends when this is over. From its start on,
    /// `activities` are told what the app does, as the screens open and close.
    @MainActor
    public func run<C: Clock<Duration>>(
        show: @escaping @MainActor (MenuBarIcon) -> Void,
        say: @escaping @MainActor (String) -> Void,
        activities: (any AppActivities)? = nil,
        endingBy clock: C = ContinuousClock()
    ) async {
        if let activities { activity.tell(activities) }
        await waitForTheEnd(within: Limits.longestEnd, by: clock) { @MainActor in
            await work(show: show, say: say)
        }
    }

    @MainActor
    private func work(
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
                if case .givesWay = change, let cost = await engine.cost {
                    say(cost.line(at: engine.time.now.date))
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
        await follow(withLastHour: true, { PopoverContent($0, clock: clock()) }, show: show)
    }

    /// Lasts for as long as the window is seen, until its task is cancelled.
    @MainActor
    public func followWindow(
        clock: @escaping @MainActor () -> ClockStyle = { .system },
        show: @escaping @MainActor (WindowContent) -> Void
    ) async {
        await follow(withLastHour: false, { WindowContent($0, clock: clock()) }, show: show)
    }

    /// Shows at once what was read last, and then each thing that is new, and meanwhile the engine reads as often as for a
    /// screen.
    @MainActor
    private func follow<Content: Equatable>(
        withLastHour: Bool, _ content: @MainActor (Overview) -> Content,
        show: @MainActor (Content) -> Void
    ) async {
        guard let engine else {
            // Nothing is read and nothing new comes, but the user looks at it all the same.
            activity.screenOpened()
            show(content(Overview(trouble: trouble)))
            while !Task.isCancelled { try? await Task.sleep(for: .seconds(86_400)) }
            activity.screenClosed()
            return
        }
        let changes = await engine.changes()
        activity.screenOpened()
        await engine.setScreenOpen(true)
        var last = content(await engine.overview(withLastHour: withLastHour))
        if !Task.isCancelled { show(last) }
        for await change in changes where change.isInOverview {
            let next = content(await engine.overview(withLastHour: withLastHour))
            guard next != last, !Task.isCancelled else { continue }
            last = next
            show(next)
        }
        await engine.setScreenOpen(false)
        activity.screenClosed()
    }
}

extension Engine.Change {
    /// Whether a screen may say something else of the four views after it.
    fileprivate var isInOverview: Bool {
        switch self {
        // A row that was not written changes the line of the popover.
        case .load, .noData, .power, .services, .health, .disk, .minute, .notRecorded: true
        case .processes, .scan, .asleep, .givesWay: false
        }
    }
}
