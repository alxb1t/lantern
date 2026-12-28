import AppKit
import LanternKit

/// The app: the icon in the menu bar, with the engine behind it.
@MainActor
public final class LanternApp: NSObject, NSApplicationDelegate {
    private let engine: AppEngine
    private let say: @MainActor (String) -> Void
    private var icon: StatusIcon?
    /// The engine at work. To cancel it is the way to end the app.
    private var work: Task<Void, Never>?
    private var isEngineOver = false
    /// macOS has asked the app to end, as it does when the user logs out, and waits for the answer.
    private var isAskedToEnd = false
    private var noNap: (any NSObjectProtocol)?

    /// It says what the icon shows and what goes wrong: that is for a trial, and for who starts the app by hand.
    public init(engine: AppEngine, say: @escaping @MainActor (String) -> Void) {
        self.engine = engine
        self.say = say
    }

    public func applicationDidFinishLaunching(_ notification: Notification) {
        let icon = StatusIcon(click: {}, open: nil, quit: { [weak self] in self?.quit() })
        self.icon = icon
        // An app without a window may be put to a nap, in which its readings come late. The Mac still sleeps when it wants.
        noNap = ProcessInfo.processInfo.beginActivity(
            options: .userInitiatedAllowingIdleSystemSleep, reason: "The load is read each minute")

        let work = Task { [engine, say] in
            await engine.run(
                show: {
                    icon.show($0)
                    say($0.label)
                }, say: say)
        }
        self.work = work
        Task {
            try? await work.value(cancelledBy: [SIGINT, SIGTERM])
            isEngineOver = true
            if isAskedToEnd {
                NSApplication.shared.reply(toApplicationShouldTerminate: true)
            } else {
                NSApplication.shared.terminate(nil)
            }
        }
    }

    /// Ends the engine, and when it has put all in order the app. The app's own controls call this, and not `terminate`:
    /// that one waits for the engine in a loop of its own, and called from a task it would wait for good.
    func quit() {
        work?.cancel()
    }

    public func applicationShouldTerminate(
        _ sender: NSApplication
    ) -> NSApplication.TerminateReply {
        guard let work, !isEngineOver else { return .terminateNow }
        isAskedToEnd = true
        work.cancel()
        return .terminateLater
    }
}
