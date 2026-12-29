import Foundation

/// The switch of the start at login, as the settings sheet uses it.
@MainActor
public protocol LoginSwitch: AnyObject {
    /// What the switch shows.
    var isOn: Bool { get }
    /// Whether macOS keeps it off, whatever the switch says.
    var isTurnedOff: Bool { get }
    /// The user presses it.
    func set(_ isOn: Bool) throws
}

extension StartAtLogin: LoginSwitch {}

/// The settings sheet for as long as the app lives: it says what the sheet shows each time that this is new, while the
/// sheet is open, and does what is done there.
@MainActor
public final class SettingsSession {
    private let engine: Engine?
    private let settings: SettingsStore
    private let login: any LoginSwitch
    private let notices: any NoticeCenter
    private let chooser: any FolderChooser
    private let home: String
    private let say: @MainActor (String) -> Void
    private let show: @MainActor (SettingsContent) -> Void

    private var isOpen = false
    private var shown: SettingsContent?
    /// What macOS said last.
    private var areNoticesRefused = false
    /// How often it was asked, so that a late answer does not take the place of a later one.
    private var asks = 0
    private var isChoosing = false
    private var errands: [Int: Task<Void, Never>] = [:]
    private var number = 0

    /// `settings` are those of the engine, when there is one.
    public init(
        _ app: AppEngine, settings: SettingsStore, login: any LoginSwitch,
        notices: any NoticeCenter, chooser: any FolderChooser,
        say: @escaping @MainActor (String) -> Void,
        show: @escaping @MainActor (SettingsContent) -> Void
    ) {
        engine = app.engine
        home = app.engine?.home ?? NSHomeDirectory()
        self.settings = settings
        self.login = login
        self.notices = notices
        self.chooser = chooser
        self.say = say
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
            do { try login.set(isOn) } catch {
                say("The login items could not be changed: \(error)")
            }
            tell()
        case .tellOfOverload(let isOn):
            write { try settings.change { $0.tellsOfOverload = isOn } }
            tell()
        case .tellOfHealth(let isOn):
            write { try settings.change { $0.tellsOfHealth = isOn } }
            tell()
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
        do {
            if let engine {
                try await engine.add(codeFolders: folders)
            } else {
                try settings.change { $0.add(codeFolders: folders) }
            }
        } catch {
            sayNotWritten(error)
        }
        tell()
    }

    private func remove(_ folder: String) async {
        do {
            if let engine {
                try await engine.remove(codeFolder: folder)
            } else {
                try settings.change { $0.remove(codeFolder: folder) }
            }
        } catch {
            sayNotWritten(error)
        }
        tell()
    }

    private func write(_ change: () throws -> Void) {
        do { try change() } catch { sayNotWritten(error) }
    }

    private func sayNotWritten(_ error: any Error) {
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
            tellsOfOverload: now.tellsOfOverload, tellsOfHealth: now.tellsOfHealth,
            areNoticesTurnedOff: areNoticesRefused,
            folders: (now.codeFolders ?? []).map {
                SettingsContent.Folder(path: $0, name: CodeFolder.name(of: $0, home: home))
            })
        guard content != shown else { return }
        shown = content
        show(content)
    }
}
