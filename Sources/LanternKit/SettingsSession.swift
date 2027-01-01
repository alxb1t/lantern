import Foundation

/// What the settings sheet needs beside the engine and the outside: what is kept, and the two that hold to it.
@MainActor
public struct SettingsSources {
    public let store: SettingsStore
    public let login: StartAtLogin
    public let appearance: ChosenAppearance

    /// `bundle` is the path of the app that runs. From here on its appearance is the one that was chosen.
    public init(store: SettingsStore, outside: Outside, bundle: String) {
        self.store = store
        login = StartAtLogin(outside.loginItems, settings: store, bundle: bundle)
        appearance = ChosenAppearance(outside.appearance, settings: store)
    }
}

/// The settings sheet for as long as the app lives: it says what the sheet shows each time that this is new, while the
/// sheet is open, and does what is done there.
@MainActor
public final class SettingsSession {
    private let engine: Engine?
    private let settings: SettingsStore
    private let login: StartAtLogin
    private let appearance: ChosenAppearance
    private let notices: any NoticeCenter
    private let chooser: any FolderChooser
    private let home: String
    private let say: @MainActor (String) -> Void
    private let announce: @MainActor (String) -> Void
    private let show: @MainActor (SettingsContent) -> Void

    private var isOpen = false
    private var shown: SettingsContent?
    /// The settings that could not be saved since the last change that was kept.
    private var unsaved: Set<SettingsContent.Row> = []
    /// What macOS said last.
    private var areNoticesRefused = false
    /// How often it was asked, so that a late answer does not take the place of a later one.
    private var asks = 0
    private var isChoosing = false
    private var errands: [Int: Task<Void, Never>] = [:]
    private var number = 0

    /// The settings of the `sources` are those of the engine, when there is one.
    public init(
        _ app: AppEngine, sources: SettingsSources, outside: Outside,
        announce: @escaping @MainActor (String) -> Void = { _ in },
        show: @escaping @MainActor (SettingsContent) -> Void
    ) {
        engine = app.engine
        home = app.engine?.home ?? NSHomeDirectory()
        settings = sources.store
        login = sources.login
        appearance = sources.appearance
        notices = outside.notices
        chooser = outside.chooser
        say = outside.say
        self.announce = announce
        self.show = show
    }

    /// The sheet is opened.
    public func open() {
        isOpen = true
        shown = nil
        tell()
        askPermission()
    }

    public func close() { isOpen = false }

    /// The app is the active one again: the user may have been in System Settings.
    public func appBecameActive() {
        guard isOpen else { return }
        tell()
        askPermission()
    }

    public func take(_ step: SettingsStep) {
        switch step {
        case .startAtLogin(let isOn):
            press(.startAtLogin, to: isOn) {
                // The setting first: when it cannot be saved, the login items stay.
                try settings.change { $0.startsAtLogin = isOn }
                do { try login.set(isOn) } catch {
                    say("The login items could not be changed: \(error)")
                }
            }
        case .appearance(let choice):
            keep(.appearance) { try appearance.set(choice) }
        case .tellOfOverload(let isOn):
            press(.overload, to: isOn) { try settings.change { $0.tellsOfOverload = isOn } }
        case .tellOfHealth(let isOn):
            press(.health, to: isOn) { try settings.change { $0.tellsOfHealth = isOn } }
        case .addFolder:
            addFolder()
        case .removeFolder(let folder):
            run { [weak self] in await self?.remove(folder) }
        }
    }

    /// Waits until all that was asked is answered.
    func settled() async {
        while let task = errands.values.first { await task.value }
    }

    /// Has the chooser open once: it stays until the user has chosen.
    private func addFolder() {
        guard !isChoosing else { return }
        isChoosing = true
        run { [weak self, chooser] in
            let chosen = await chooser.choose()
            self?.isChoosing = false
            if !chosen.isEmpty { await self?.add(chosen) }
        }
    }

    private func add(_ folders: [String]) async {
        let before = settings.now
        do {
            if let engine {
                try await engine.add(codeFolders: folders)
            } else {
                try settings.change { $0.add(codeFolders: folders) }
            }
            noteKept(since: before)
        } catch {
            note(error, of: .folders)
        }
        tell()
    }

    private func remove(_ folder: String) async {
        let before = settings.now
        do {
            if let engine {
                try await engine.remove(codeFolder: folder)
            } else {
                try settings.change { $0.remove(codeFolder: folder) }
            }
            noteKept(since: before)
        } catch {
            note(error, of: .folders)
        }
        tell()
    }

    /// Does this to one setting, and says what the sheet shows then.
    private func keep(_ row: SettingsContent.Row, by change: () throws -> Void) {
        let before = settings.now
        do {
            try change()
            noteKept(since: before)
        } catch {
            note(error, of: row)
        }
        tell()
    }

    /// A press of a switch. One that is not taken is said, by one line at the most (plan 14, D2): that System Settings
    /// has turned it off where that line is new under it, and else that it was not changed.
    private func press(_ row: SettingsContent.Row, to isOn: Bool, by change: () throws -> Void) {
        let before = shown?.switched(row)
        keep(row, by: change)
        guard let after = shown?.switched(row) else { return }
        if after.isTurnedOff, before?.isTurnedOff != true {
            announce(Announcement.turnedOff(after.title))
        } else if after.isOn != isOn {
            announce(Announcement.notChanged(after.title))
        }
    }

    /// A change that is kept takes all lines away. Nothing is kept where nothing is other than `before`.
    private func noteKept(since before: Settings) {
        if settings.now != before { unsaved = [] }
    }

    private func note(_ error: any Error, of row: SettingsContent.Row) {
        unsaved.insert(row)
        say("The settings could not be written: \(error)")
    }

    private func askPermission() {
        asks += 1
        let number = asks
        run { [weak self, notices] in
            let permission = await notices.permission()
            guard let self, number == asks else { return }
            areNoticesRefused = permission == .refused
            tell()
        }
    }

    private func run(_ work: @escaping @MainActor () async -> Void) {
        number += 1
        let number = number
        errands[number] = Task { [weak self] in
            await work()
            self?.errands[number] = nil
        }
    }

    private func tell() {
        guard isOpen else { return }
        let now = settings.now
        let isTurnedOff = login.isTurnedOff
        let content = SettingsContent(
            startsAtLogin: !isTurnedOff && login.isOn, isLoginTurnedOff: isTurnedOff,
            appearance: now.appearance, tellsOfOverload: now.tellsOfOverload,
            tellsOfHealth: now.tellsOfHealth,
            areNoticesTurnedOff: areNoticesRefused,
            folders: (now.codeFolders ?? []).map {
                SettingsContent.Folder(path: $0, name: CodeFolder.name(of: $0, home: home))
            }, unsaved: unsaved)
        guard content != shown else { return }
        shown = content
        show(content)
    }
}
