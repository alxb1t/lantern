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

    /// Lasts for as long as the popover is open, until its task is cancelled. It shows at once what was read last, and then
    /// each thing that is new, and meanwhile the engine reads as often as for a screen.
    @MainActor
    public func followPopover(
        clock: @escaping @MainActor () -> ClockStyle = { .system },
        show: @escaping @MainActor (PopoverContent) -> Void
    ) async {
        guard let engine else { return show(PopoverContent(Overview(), clock: clock())) }
        let changes = await engine.changes()
        await engine.setScreenOpen(true)
        var last = PopoverContent(await engine.overview, clock: clock())
        if !Task.isCancelled { show(last) }
        for await change in changes where change.isInPopover {
            let content = PopoverContent(await engine.overview, clock: clock())
            guard content != last, !Task.isCancelled else { continue }
            last = content
            show(content)
        }
        await engine.setScreenOpen(false)
    }
}

extension Engine.Change {
    /// Whether the popover may say something else after it.
    fileprivate var isInPopover: Bool {
        switch self {
        case .load, .noData, .power, .services, .health, .minute: true
        case .processes, .asleep, .notRecorded, .givesWay: false
        }
    }
}
