import AppKit
import LanternKit

/// What the settings sheet needs beside the engine.
struct SettingsSources {
    let store: SettingsStore
    let login: StartAtLogin
    let appearance: ChosenAppearance
    let notices: any NoticeCenter
    let chooser: any FolderChooser
}

/// The one window of the app: when it opens, where it stands, and what it asks of the engine.
///
/// While nobody can see it, for it is closed, minimised, on another space or wholly under other windows, it draws nothing and
/// asks for nothing, and the engine reads as without a screen.
///
/// A window that is closed is let go, with its model and its views, and the next opening builds them anew (plan 12,
/// D16). What stays is kept elsewhere: its place and its view by `WindowMemory`, what is chosen by the sessions.
@MainActor
final class LanternWindow: NSObject, NSWindowDelegate {
    private let engine: AppEngine
    private let memory: WindowMemory
    private let actions: any FileActions
    private let isUnseen: Bool
    private let say: @MainActor (String) -> Void
    private let settings: SettingsSources
    private let dock: (any Dock)?
    private let announcer: (any Announcer)?
    private let scrollBars: (any ScrollBars)?

    /// That of the window that is there, and nothing while none is.
    private(set) var model: WindowModel?
    /// The same one from when it has something to show until it is closed.
    private(set) var window: MainWindow?
    /// Follows the engine, while the window is seen.
    private var following: Task<Void, Never>?
    /// Follows what a view says, while that view is seen.
    private var followingViews: [Topic: Task<Void, Never>] = [:]
    /// What the Load view said last.
    private(set) var loadContent: LoadContent?
    /// The same one for the life of the app: what is chosen on the chart stays while the window is open and not seen.
    private(set) lazy var loadSession = LoadSession(
        self.engine,
        show: { [weak self] in
            self?.loadContent = $0
            self?.model?.load = $0
        })
    /// What the Hogs view said last.
    private(set) var hogsContent: HogsContent?
    /// The same one for the life of the app: which list and which period are chosen stays until it ends.
    private(set) lazy var hogsSession = HogsSession(
        self.engine, actions: self.actions,
        announce: { [weak self] in self?.announce($0) },
        show: { [weak self] in
            self?.hogsContent = $0
            self?.model?.hogs = $0
        })
    /// What the Disk view said last.
    private(set) var diskContent: DiskContent?
    /// The same one for the life of the app: the sort of the projects stays until it ends.
    private(set) lazy var diskSession = DiskSession(
        self.engine, actions: self.actions,
        announce: { [weak self] in self?.announce($0) },
        show: { [weak self] in
            self?.diskContent = $0
            self?.model?.disk = $0
        })
    /// What the Health view said last.
    private(set) var healthContent: HealthContent?
    /// The same one for the life of the app.
    private(set) lazy var healthSession = HealthSession(
        self.engine,
        show: { [weak self] in
            self?.healthContent = $0
            self?.model?.health = $0
        })
    /// What the settings sheet shows, while it is open.
    private(set) var settingsContent: SettingsContent?
    /// The same one for the life of the app.
    private(set) lazy var settingsSession = SettingsSession(
        self.engine, settings: self.settings.store, login: self.settings.login,
        appearance: self.settings.appearance, notices: self.settings.notices,
        chooser: self.settings.chooser, say: self.say,
        announce: { [weak self] in self?.announce($0) },
        show: { [weak self] in self?.showSettings($0) })
    /// The sheet over the window, while it is there.
    private(set) var settingsSheet: SettingsSheet?
    private var settingsModel: SettingsModel?
    /// The sheet comes down when the window is there.
    private var isSettingsAwaited = false
    /// From the call that opens it until it is closed. For that long the icon of the app is in the Dock (plan 09, D9):
    /// a minimised window is open, and so is one on another space.
    private(set) var isOpen = false {
        didSet {
            guard isOpen != oldValue else { return }
            if isOpen { dock?.showIcon() } else { dock?.hideIcon() }
        }
    }
    /// It comes to the front when there is something to show.
    private var isAwaited = false
    /// From when it goes to fill the screen until it is back. Its sizes are none of the user's then.
    private var isFullScreen = false

    /// For a trial it can be `isUnseen`: it opens, but nobody sees it, and it takes neither the pointer nor the keyboard.
    /// Without a `dock`, and unseen, it never asks for an icon there. Without an `announcer` VoiceOver is told nothing.
    init(
        engine: AppEngine, memory: WindowMemory, actions: any FileActions,
        settings: SettingsSources, dock: (any Dock)? = nil, announcer: (any Announcer)? = nil,
        scrollBars: (any ScrollBars)? = nil, isUnseen: Bool = false,
        say: @escaping @MainActor (String) -> Void = { _ in }
    ) {
        self.settings = settings
        // What nobody sees has no icon either (plan 09, D12).
        self.dock = isUnseen ? nil : dock
        self.announcer = announcer
        self.engine = engine
        self.memory = memory
        self.actions = actions
        self.isUnseen = isUnseen
        self.say = say
        self.scrollBars = scrollBars
        super.init()
        // Once, for every window there will be: also when the user sets another kind while the app runs.
        scrollBars?.listen { [weak self] in self?.model?.barRoom = self?.scrollBars?.room ?? 0 }
    }

    /// The one place through which the sessions say something to VoiceOver: only while the window is open, also when it
    /// is minimised or on another space (plan 14, D3). So the end of a scan that comes after it was closed is not said.
    private func announce(_ words: String) {
        if isOpen { announcer?.announce(words) }
    }

    /// The room for a scroll bar that the window goes by.
    var barRoom: Double? { model?.barRoom }
    var isFollowing: Bool { following != nil }
    var isFollowingLoad: Bool { followingViews[.load] != nil }
    var isFollowingHogs: Bool { followingViews[.hogs] != nil }
    var isFollowingDisk: Bool { followingViews[.disk] != nil }
    var isFollowingHealth: Bool { followingViews[.health] != nil }
    /// The known place under the pointer in the Disk view.
    var pointed: KnownPlace? { model?.pointed }
    /// Whether it takes the keys when the popover is put away: it is open and not minimised. One that is still awaited
    /// counts, for it comes to the front.
    var takesKeys: Bool { isOpen && (isAwaited || window?.isMiniaturized == false) }

    /// Opens it on this view, or else on the one that it showed last. When it is open already, it comes to the front.
    /// Who asks for a view wants to see it, so a settings sheet, which would hide it, goes.
    func open(_ view: Topic? = nil) {
        if let view {
            closeSettings()
            memory.remember { $0.view = view }
            // What had the keyboard in the view that is left goes with it: the sidebar takes it.
            if isOpen, let model, model.view != view { model.openingsAgain += 1 }
            model?.view = view
        }
        guard !isOpen else {
            if !isAwaited { bringToFront() }
            return
        }
        isOpen = true
        isAwaited = true
        follow()
    }

    /// What a click on a notification opens. For a peak that is Load, with the peak chosen.
    func open(clicked target: NoticeTarget) {
        switch target {
        case .health: open(.health)
        case .peak(let stretch):
            open(.load)
            loadSession.open(peak: stretch)
        }
    }

    /// Lays the settings sheet over the window, which is opened first when it is closed. Asked for again while the sheet
    /// is there, it stays.
    func openSettings() {
        isSettingsAwaited = true
        open()
    }

    /// Takes the sheet away, and the folder chooser over it. Without a sheet it does nothing.
    func closeSettings() {
        isSettingsAwaited = false
        guard let sheet = settingsSheet else { return }
        settingsSheet = nil
        settingsModel = nil
        settingsContent = nil
        settingsSession.close()
        // The chooser of macOS is closed in its own way: ended from outside, it may never give its answer.
        if let chooser = sheet.attachedSheet {
            if let panel = chooser as? NSSavePanel {
                panel.cancel(nil)
            } else {
                sheet.endSheet(chooser, returnCode: .cancel)
            }
        }
        window?.endSheet(sheet)
        sheet.orderOut(nil)
    }

    private func presentSettings() {
        isSettingsAwaited = false
        guard let window, settingsSheet == nil else { return }
        // It says at once what there is, so that the sheet comes down with it.
        settingsSession.open()
        guard let content = settingsContent else { return }
        let model = SettingsModel(
            content, windowHeight: window.frame.height,
            take: { [weak self] in self?.settingsSession.take($0) },
            done: { [weak self] in self?.closeSettings() })
        let sheet = SettingsSheet(
            SettingsView(model), height: model.height,
            done: { [weak self] in self?.closeSettings() })
        if isUnseen {
            sheet.alphaValue = 0
            sheet.ignoresMouseEvents = true
        }
        settingsModel = model
        settingsSheet = sheet
        window.beginSheet(sheet, completionHandler: nil)
    }

    private func showSettings(_ content: SettingsContent) {
        settingsContent = content
        settingsModel?.content = content
        fitSettings()
    }

    private func fitSettings() {
        guard let window, let settingsModel else { return }
        settingsModel.windowHeight = window.frame.height
        settingsSheet?.fit(height: settingsModel.height)
    }

    /// The app is the active one again, seen or not.
    func appBecameActive() {
        diskSession.appBecameActive()
        settingsSession.appBecameActive()
    }

    private func follow() {
        guard following == nil else { return }
        following = Task { [weak self, engine] in await engine.followWindow { self?.show($0) } }
        followView()
    }

    private func rest() {
        following?.cancel()
        following = nil
        followView()
    }

    private func followView() {
        follow(.load, forget: forgetLoad) { [loadSession] in await loadSession.follow() }
        follow(.hogs, forget: forgetHogs) { [hogsSession] in await hogsSession.follow() }
        follow(.disk, forget: forgetDisk) { [diskSession] in await diskSession.follow() }
        follow(.health, forget: forgetHealth) { [healthSession] in await healthSession.follow() }
    }

    /// A view reads the record only while the window is seen and it is the view that is chosen. Once it is left, it is
    /// forgotten.
    private func follow(
        _ view: Topic, forget: @MainActor () -> Void, by work: @escaping @MainActor () async -> Void
    ) {
        let isChosen = (model?.view ?? memory.place.view) == view
        if !isChosen { forget() }
        guard following != nil, isChosen else {
            followingViews.removeValue(forKey: view)?.cancel()
            return
        }
        guard followingViews[view] == nil else { return }
        followingViews[view] = Task { await work() }
    }

    /// The view is left, or the window closes: what was chosen there and what it said are dropped, so that an old number
    /// never stands beside a new read time.
    private func forgetLoad() {
        loadSession.leave()
        loadContent = nil
        model?.load = nil
    }

    private func forgetHogs() {
        hogsSession.leave()
        hogsContent = nil
        model?.hogs = nil
    }

    private func forgetDisk() {
        diskSession.leave()
        diskContent = nil
        model?.disk = nil
        model?.pointed = nil
    }

    private func forgetHealth() {
        healthSession.leave()
        healthContent = nil
        model?.health = nil
    }

    private func show(_ content: WindowContent) {
        // What was on its way as it was closed must not make a window that nobody asked for.
        guard isOpen else { return }
        if let model {
            model.content = content
        } else {
            make(content)
        }
        guard isAwaited else { return }
        isAwaited = false
        bringToFront()
    }

    private func make(_ content: WindowContent) {
        let model = WindowModel(
            content, view: memory.place.view,
            viewChanged: { [weak self, memory] view in
                memory.remember { $0.view = view }
                self?.followView()
            },
            openSettings: { [weak self] in self?.openSettings() },
            takeStep: { [weak self] in self?.loadSession.take($0) },
            takeList: { [weak self] in self?.hogsSession.choose($0) },
            takePeriod: { [weak self] in self?.hogsSession.choose($0) },
            takeService: { [weak self] in self?.hogsSession.take($0) },
            takeDisk: { [weak self] in self?.diskSession.take($0) })
        model.load = loadContent
        model.hogs = hogsContent
        model.disk = diskContent
        model.health = healthContent
        model.barRoom = scrollBars?.room ?? 0
        self.model = model
        let window = MainWindow(WindowView(model))
        window.center()
        window.delegate = self
        self.window = window
        // Another view may have been asked for while there was no model to tell of it.
        followView()
    }

    private func bringToFront() {
        guard let window, let model else { return }
        // While it was closed a screen may have gone.
        if !window.isVisible, !window.isMiniaturized,
            let frame = memory.place.frame(
                on: NSScreen.screens.map(\.visibleFrame), least: MainWindow.least)
        {
            window.setFrame(frame, display: false)
        }
        if isUnseen {
            window.alphaValue = 0
            window.ignoresMouseEvents = true
            window.orderBack(nil)
        } else {
            // The popover may have hidden the app, to give the keyboard back.
            NSApplication.shared.unhideWithoutActivation()
            NSApplication.shared.activate()
            if window.isMiniaturized { window.deminiaturize(nil) }
            window.makeKeyAndOrderFront(nil)
            // Also when macOS leaves another app the active one, as after a second start.
            window.orderFrontRegardless()
            // A sheet has the keyboard in place of its window, and one over a sheet in place of that: the folder
            // chooser over the settings.
            var front: NSWindow = window
            while let sheet = front.attachedSheet { front = sheet }
            if front !== window { front.makeKey() }
        }
        say("The window shows \(model.view.name)")
        if isSettingsAwaited { presentSettings() }
    }

    // What macOS tells of it.

    func windowDidMiniaturize(_ notification: Notification) { rest() }
    func windowDidDeminiaturize(_ notification: Notification) { follow() }

    /// Whether any part of it can be seen has changed.
    func windowDidChangeOcclusionState(_ notification: Notification) {
        // macOS tells of it a little late: of a close maybe only after the next opening. While the window is waited for, the
        // following that brings it up goes on.
        guard isOpen, !isAwaited, let window, !window.isMiniaturized else { return }
        if window.occlusionState.contains(.visible) { follow() } else { rest() }
    }

    func windowWillClose(_ notification: Notification) {
        closeSettings()
        isOpen = false
        isAwaited = false
        isFullScreen = false
        forgetLoad()
        forgetHogs()
        forgetDisk()
        forgetHealth()
        rest()
        memory.finish()
        letGo()
    }

    /// The window, its model and its views are let go. macOS is still closing it: it is kept until this turn of the main
    /// thread is over, and from now on nothing that it tells is heard. An opening that comes before that makes a new one.
    private func letGo() {
        guard let closing = window else { return }
        closing.delegate = nil
        window = nil
        model = nil
        Task { closing.contentView = nil }
    }

    /// A drag asks here before it gives the window a size, and gets none below the smallest (plan 10, D14).
    func windowWillResize(_ sender: NSWindow, to frameSize: NSSize) -> NSSize {
        MainWindow.held(frameSize, to: MainWindow.leastFrame(of: sender))
    }

    func windowDidMove(_ notification: Notification) { rememberFrame() }
    func windowDidResize(_ notification: Notification) {
        rememberFrame()
        fitSettings()
    }

    func windowWillEnterFullScreen(_ notification: Notification) { isFullScreen = true }
    func windowDidFailToEnterFullScreen(_ window: NSWindow) { isFullScreen = false }
    func windowDidExitFullScreen(_ notification: Notification) {
        isFullScreen = false
        rememberFrame()
    }

    private func rememberFrame() {
        guard isOpen, !isFullScreen, let window, !window.isMiniaturized else { return }
        memory.remember { $0.frame = window.frame }
    }
}
