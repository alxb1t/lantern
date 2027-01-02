import AppKit
import LanternKit
import LanternLook

/// The app: the icon in the menu bar, its popover and its window, with the engine behind them.
@MainActor
public final class LanternApp: NSObject, NSApplicationDelegate {
    private let engine: AppEngine
    private let outside: Outside
    private let memory: WindowMemory
    let window: LanternWindow
    private let oneCopy: OneCopy?
    private let login: StartAtLogin
    private var icon: StatusIcon?
    private var popover: IconPopover?
    private var menu: AppMenu?
    /// The engine at work. To cancel it is the way to end the app.
    private var work: Task<Void, Never>?
    /// Whether the app answers macOS or ends by itself, once the engine's run is over.
    private let end = AppEnd()

    /// `folder` is that of the app's data. In a trial its window can be unseen. As the one `copy` it answers the others.
    public init(
        engine: AppEngine, folder: URL?, outside: Outside, isWindowUnseen: Bool = false,
        copy: OneCopy? = nil
    ) {
        self.engine = engine
        self.outside = outside
        oneCopy = copy
        // Without an engine the settings are still there.
        let settings = SettingsSources(
            store: engine.engine?.settings ?? SettingsStore(folder: folder), outside: outside,
            bundle: Bundle.main.bundlePath)
        login = settings.login
        let memory = WindowMemory(folder: folder, outside: outside)
        self.memory = memory
        window = LanternWindow(
            engine: engine, memory: memory, settings: settings, outside: outside,
            isUnseen: isWindowUnseen)
    }

    public func applicationDidFinishLaunching(_ notification: Notification) {
        do { try login.appStarted() } catch {
            outside.say("The login items could not be changed: \(error)")
        }
        let quit = { [weak self] in
            self?.popover?.close()
            self?.quit()
        }
        let open: (Destination) -> Void = { [weak self] in self?.open($0) }
        let popover = IconPopover(
            engine: engine, open: open, quit: quit,
            hasWindow: { [window] in window.takesKeys })
        self.popover = popover
        let icon = StatusIcon(
            click: { popover.toggle(under: $0) }, willShowMenu: { popover.close() },
            didShowMenu: { popover.giveKeyboardBack() },
            open: { open(.lastView) }, quit: quit)
        self.icon = icon
        let menu = AppMenu(open: open, quit: quit)
        self.menu = menu
        NSApplication.shared.mainMenu = menu.menu
        // In this method, for a click on a notification may be what has started the app: macOS tells of it after.
        outside.notices.listen { [weak self] target in
            self?.popover?.close()
            self?.window.open(clicked: target)
        }
        let work = Task {
            [engine, say = outside.say, notices = outside.notices, activities = outside.activities]
            in
            // Before the engine runs, so that the first round can tell.
            if let opened = engine.engine {
                await opened.sendNotices(through: Notifier(notices, settings: opened.settings))
            }
            await engine.run(
                show: {
                    icon.show($0)
                    say($0.label)
                }, say: say, activities: activities)
        }
        self.work = work
        end.follow(
            work, cancelledBy: [SIGINT, SIGTERM],
            answer: { NSApplication.shared.reply(toApplicationShouldTerminate: true) },
            terminate: { NSApplication.shared.terminate(nil) })
        oneCopy?.listen {
            guard !work.isCancelled else { return .ends }
            open(.lastView)
            return .opens
        }
    }

    /// After `Open System Settings` the Disk view reads a refused folder once more, when the app is the active one again.
    public func applicationDidBecomeActive(_ notification: Notification) {
        window.appBecameActive()
    }

    /// The one place through which the popover, the menus and a second start open the window.
    func open(_ destination: Destination) {
        popover?.close()
        switch destination {
        case .view(let view): window.open(view)
        case .lastView: window.open()
        case .settings: window.openSettings()
        }
    }

    /// macOS starts no second copy of a bundle that runs: it tells the first. It tells the same of a click on the icon
    /// in the Dock, which brings the window to the front (plan 09, D13).
    public func applicationShouldHandleReopen(
        _ sender: NSApplication, hasVisibleWindows: Bool
    ) -> Bool {
        open(.lastView)
        return false
    }

    /// Ends the engine, and when it has put all in order the app. The app's own controls call this, and not `terminate`:
    /// that one waits for the engine in a loop of its own, and called from a task it would wait for good.
    func quit() {
        // macOS does not let an app end with a sheet that waits for an answer.
        window.closeSettings()
        work?.cancel()
    }

    /// macOS asks the app to end: at a logout, and for `Quit` in the menu that the Dock gives the icon (plan 09, D13).
    /// The sheet goes first, as in `quit`. The answer comes when the engine's run is over, which is a few seconds after
    /// it is cancelled at the latest (`AppEngine.run`).
    public func applicationShouldTerminate(
        _ sender: NSApplication
    ) -> NSApplication.TerminateReply {
        window.closeSettings()
        return end.ask() ? .terminateLater : .terminateNow
    }

    public func applicationWillTerminate(_ notification: Notification) {
        memory.finish()
    }
}
