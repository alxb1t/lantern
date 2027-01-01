import AppKit
import LanternKit
import Observation
import SwiftUI

/// What the settings sheet shows, and what is done there.
@MainActor
@Observable
final class SettingsModel {
    var content: SettingsContent
    /// The height of the window under the sheet, which bounds that of the sheet.
    var windowHeight: Double
    @ObservationIgnored let take: (SettingsStep) -> Void
    @ObservationIgnored let done: () -> Void

    init(
        _ content: SettingsContent, windowHeight: Double,
        take: @escaping (SettingsStep) -> Void = { _ in }, done: @escaping () -> Void = {}
    ) {
        self.content = content
        self.windowHeight = windowHeight
        self.take = take
        self.done = done
    }

    var height: Double { SettingsLook.height(content, inWindow: windowHeight) }
}

/// The settings sheet as it is drawn, on its own ground: `docs/design/SPEC.md`, section 7. macOS draws its outline and
/// its shadow.
///
/// Each switch, the control of the appearance and each button is a stop of the keyboard, in the order in which they
/// stand. There Space presses, and Left and Right change the appearance. Return and Escape are the sheet's: they close
/// it. A switch and the control of the appearance are each one element for VoiceOver, that of the stop.
public struct SettingsView: View {
    private let model: SettingsModel
    @FocusState private var focus: Stop?
    /// The ring shows where the keyboard is, once it is used.
    @State private var isKeyboardUsed = false
    /// How often a click on a control left it to show what it showed before.
    @State private var refusals = 0

    /// Where the keyboard can be in the sheet.
    enum Stop: Hashable {
        case login, appearance, overload, health
        case folder(String)
        case add, done

        /// Where the keyboard goes when the switch that it was on is disabled, as macOS turns Lantern out of the login
        /// items or its notifications off: to the next stop that is sure to take it. From `Start at login` that is the
        /// appearance, where a first look of that state has it too; from the notifications it is `Add folder`. Where
        /// macOS has taken the keyboard from the switch already, and it is nowhere, what has changed tells which switch
        /// that was.
        static func next(afterDisabled stop: Stop?, isLoginNewlyOff: Bool) -> Stop {
            stop == .login || (stop == nil && isLoginNewlyOff) ? .appearance : .add
        }
    }

    /// How far a focus ring reaches beyond what it is round.
    private static let ringReach =
        Dimension.focusRingOffset.points + Dimension.focusRingWidth.points
    static let title = "Settings"
    private static let foldersTitle = "Folders that hold my code projects"

    init(_ model: SettingsModel) {
        self.model = model
    }

    /// The sheet as it stands at one moment, over a window that is so high.
    public init(_ content: SettingsContent, windowHeight: Double) {
        self.init(SettingsModel(content, windowHeight: windowHeight))
    }

    /// How high the sheet is.
    public var height: Double { model.height }

    private var content: SettingsContent { model.content }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(Self.title)
                .font(.token(.title))
                .frame(height: TypeToken.title.line)
                .padding(.bottom, SettingsLook.belowTitle)
                .accessibilityAddTraits(.isHeader)
            switches
            heading(Self.foldersTitle)
            folders
            add
            notes(under: .folders)
            foot
        }
        .padding(.horizontal, SettingsLook.paddingSide)
        .padding(.top, SettingsLook.paddingTop)
        .padding(.bottom, SettingsLook.paddingBottom)
        .frame(width: SettingsLook.width, height: model.height, alignment: .top)
        .font(.token(.body))
        .foregroundStyle(Color(ColourToken.textPrimary))
        .background {
            LinearGradient(.groundPopover)
                .ignoresSafeArea()
        }
        // The keyboard is in the sheet from the start, without a ring, so that Tab goes on from there.
        .onAppear { focus = content.isLoginTurnedOff ? .appearance : .login }
        // A ring only when Tab has moved the keyboard: a sheet may be opened by a key, too.
        .onChange(of: focus) {
            let key = NSApplication.shared.currentEvent
            if key?.type == .keyDown, key?.specialKey == .tab || key?.specialKey == .backTab {
                isKeyboardUsed = true
            }
        }
        // A switch that is disabled gives up the keyboard, and Tab would then begin nowhere.
        .onChange(of: [content.isLoginTurnedOff, content.areNoticesTurnedOff]) { before, now in
            if let stop = focus, !isDisabled(stop) { return }
            focus = .next(
                afterDisabled: focus, isLoginNewlyOff: now.first == true && before.first == false)
        }
    }

    private func isDisabled(_ stop: Stop) -> Bool {
        switch stop {
        case .login: content.isLoginTurnedOff
        case .overload, .health: content.areNoticesTurnedOff
        case .appearance, .folder, .add, .done: false
        }
    }

    /// The rows of the list, each with its lines under it.
    private var switches: some View {
        ForEach(SettingsLook.groups, id: \.rows) { group in
            if let title = group.heading { heading(title) }
            ForEach(group.rows, id: \.self) { setting in
                control(of: setting)
                notes(under: setting)
                if SettingsLook.isOverHairline(setting) { hairline }
            }
        }
    }

    @ViewBuilder private func control(of setting: SettingsContent.Row) -> some View {
        switch setting {
        case .startAtLogin:
            row(
                SettingsContent.startAtLoginTitle, .login, isOn: content.startsAtLogin,
                isEnabled: !content.isLoginTurnedOff
            ) { .startAtLogin($0) }
        case .appearance: appearance
        case .overload:
            row(
                SettingsContent.overloadTitle, .overload, isOn: content.tellsOfOverload,
                isEnabled: !content.areNoticesTurnedOff
            ) { .tellOfOverload($0) }
        case .health:
            row(
                SettingsContent.healthTitle, .health, isOn: content.tellsOfHealth,
                isEnabled: !content.areNoticesTurnedOff
            ) { .tellOfHealth($0) }
        // No row of the list: the folders and `Add folder` stand below it.
        case .folders: EmptyView()
        }
    }

    private func row(
        _ label: String, _ stop: Stop, isOn: Bool, isEnabled: Bool,
        step: @escaping @Sendable (Bool) -> SettingsStep
    ) -> some View {
        HStack(spacing: 0) {
            // VoiceOver has it as the label of the switch.
            Text(label).accessibilityHidden(true)
            Spacer(minLength: Space.six.points)
            OnOffSwitch(label, isOn: Binding(get: { isOn }, set: { click(step($0), on: stop) }))
                .id(refusals)
                .focusable(false)
                .disabled(!isEnabled)
                // VoiceOver has the stop behind it in its place.
                .accessibilityHidden(true)
                .focusRing(hasRing(stop), radius: .radiusControl)
                // The stop stands behind the control, as that of a switch in a header does.
                .background {
                    Color.clear.part(stop, $focus, isEnabled: isEnabled) { key in
                        guard key == .space else { return false }
                        flip(stop, to: step(!isOn))
                        return true
                    }
                    .spokenSwitch(label, isOn: isOn, isEnabled: isEnabled) {
                        flip(stop, to: step(!isOn))
                    }
                }
        }
        .lineLimit(1)
        .frame(height: SettingsLook.row)
    }

    /// The system's segmented control at the right of its row (plan 09, D3). It is one stop, as a switch of a view is.
    private var appearance: some View {
        HStack(spacing: 0) {
            // VoiceOver has it as the label of the control.
            Text(SettingsContent.appearanceTitle).accessibilityHidden(true)
            Spacer(minLength: Space.six.points)
            SegmentedSwitch(
                SettingsContent.appearanceTitle, choices: Appearance.allCases,
                selection: Binding(get: { content.appearance }, set: { click(on: $0) }),
                name: \.name
            )
            // A choice that could not be saved: the control is made again, as things are.
            .id(refusals)
            .focusable(false)
            // VoiceOver has the stop behind it in its place.
            .accessibilityHidden(true)
            .focusRing(hasRing(.appearance), radius: .radiusControl)
            // The stop stands behind the control: the view of AppKit that draws it takes no keyboard.
            .background {
                Color.clear.part(.appearance, $focus) { key in
                    switch key {
                    case .leftArrow: stepAppearance(by: -1)
                    case .rightArrow: stepAppearance(by: 1)
                    default: return false
                    }
                    return true
                }
                .spokenSegments(
                    SettingsContent.appearanceTitle, value: content.appearance.name,
                    step: { stepAppearance(by: $0) })
            }
        }
        .lineLimit(1)
        .frame(height: SettingsLook.row)
    }

    /// The lines under a row: why its switch is disabled, and that its change was not saved.
    @ViewBuilder private func notes(under row: SettingsContent.Row) -> some View {
        let lines = content.notes(under: row)
        ForEach(lines, id: \.self) { line in
            Text(line)
                .font(.token(.caption))
                .foregroundStyle(Color(ColourToken.textSecondary))
                .lineLimit(1)
                .frame(height: SettingsLook.note)
        }
        if !lines.isEmpty, SettingsLook.isOverHairline(row) {
            Color.clear.frame(height: SettingsLook.belowNote)
        }
    }

    private func heading(_ title: String) -> some View {
        Text(title)
            .font(.token(.caption).weight(.medium))
            .foregroundStyle(Color(ColourToken.textSecondary))
            .lineLimit(1)
            .frame(height: TypeToken.caption.line)
            .padding(.top, SettingsLook.aboveHeading)
            .padding(.bottom, SettingsLook.belowHeading)
            .accessibilityAddTraits(.isHeader)
    }

    private var hairline: some View {
        Color(ColourToken.lineHair).frame(height: SettingsLook.hairline)
    }

    /// The folders, which scroll when the window has not the room for all of them.
    @ViewBuilder private var folders: some View {
        if !content.folders.isEmpty {
            ScrollViewReader { scroll in
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(content.folders, id: \.path) { folder in
                            if folder != content.folders.first { hairline }
                            row(of: folder).id(folder.path)
                        }
                    }
                    // The ring round a minus reaches beyond its row, and the list cuts off what reaches beyond it.
                    .padding(.trailing, Self.ringReach)
                }
                .scrollBounceBehavior(.basedOnSize)
                // A bar that takes room, as with a mouse, would move the minus of each row.
                .scrollIndicators(.never)
                .onChange(of: focus) {
                    if case .folder(let path) = focus { scroll.scrollTo(path) }
                }
            }
            .frame(height: SettingsLook.listRoom(content, inWindow: model.windowHeight))
            .padding(.trailing, -Self.ringReach)
        }
    }

    private func row(of folder: SettingsContent.Folder) -> some View {
        HStack(spacing: Space.four.points) {
            Image(systemName: "folder")
                .font(.system(size: 11))
                .foregroundStyle(Color(ColourToken.textSecondary))
                .accessibilityHidden(true)
            Text(folder.name)
                .font(.token(.path))
                .lineLimit(1)
                .truncationMode(.middle)
                .help(folder.path)
                .frame(maxWidth: .infinity, alignment: .leading)
            SymbolButton(.removeFolder(folder.name)) {
                // The row goes, and the keyboard would go with it if it is there.
                focus = .add
                press(.removeFolder(folder.path))
            }
            .focusable(false)
            .focusRing(hasRing(.folder(folder.path)), radius: .radiusControl)
            .part(.folder(folder.path), $focus) { key in
                guard key == .space else { return false }
                takeOff(folder)
                return true
            }
        }
        .frame(height: SettingsLook.folderRow)
    }

    private var add: some View {
        PushButton("Add folder", symbol: "plus") { press(.addFolder) }
            .focusable(false)
            .focusRing(hasRing(.add), radius: .radiusControl)
            .part(.add, $focus) { key in
                guard key == .space else { return false }
                isKeyboardUsed = true
                model.take(.addFolder)
                return true
            }
            .frame(height: SettingsLook.addHeight)
            .padding(.top, SettingsLook.aboveAdd)
    }

    /// The small drawing at the left, its ground line level with the lower edge of `Done`.
    private var foot: some View {
        HStack(alignment: .bottom, spacing: 0) {
            GroundDrawingView()
            Spacer(minLength: 0)
            ProminentButton("Done", press: model.done)
                .focusable(false)
                .focusRing(hasRing(.done), radius: .radiusControl)
                .part(.done, $focus) { key in
                    guard key == .space else { return false }
                    model.done()
                    return true
                }
                .frame(height: SettingsLook.doneHeight)
        }
        .padding(.top, SettingsLook.aboveDone)
    }

    private func hasRing(_ stop: Stop) -> Bool { isKeyboardUsed && focus == stop }

    /// What Space does on a switch, and VoiceOver's press. VoiceOver may be at a switch where the keyboard is not: then
    /// no ring comes to where the keyboard is.
    private func flip(_ stop: Stop, to step: SettingsStep) {
        if focus == stop { isKeyboardUsed = true }
        model.take(step)
    }

    /// What Left and Right do at the appearance, and VoiceOver's steps, with the ring as for a switch.
    private func stepAppearance(by places: Int) {
        if focus == .appearance { isKeyboardUsed = true }
        if let next = Appearance.allCases.next(to: content.appearance, by: places) {
            model.take(.appearance(next))
        }
    }

    /// A click has moved the control already. When macOS refuses what it asks for, or it cannot be saved, the switch is
    /// as it was and nothing would draw the control anew: it is made again, as things are.
    private func click(_ step: SettingsStep, on stop: Stop) {
        let before = isOn(stop)
        press(step)
        if isOn(stop) == before { refusals += 1 }
    }

    private func isOn(_ stop: Stop) -> Bool {
        switch stop {
        case .login: content.startsAtLogin
        case .overload: content.tellsOfOverload
        case .health: content.tellsOfHealth
        case .appearance, .folder, .add, .done: false
        }
    }

    /// A click on a segment takes the keyboard along, without a ring, as in a view: Left and Right go on from there.
    private func click(on choice: Appearance) {
        focus = .appearance
        press(.appearance(choice))
        if content.unsaved.contains(.appearance) { refusals += 1 }
    }

    /// A press of the pointer: the ring goes.
    private func press(_ step: SettingsStep) {
        isKeyboardUsed = false
        model.take(step)
    }

    /// By the keyboard: its row goes, so the keyboard goes on to the next one.
    private func takeOff(_ folder: SettingsContent.Folder) {
        isKeyboardUsed = true
        let paths = content.folders.map(\.path)
        let next = paths.drop { $0 != folder.path }.dropFirst().first
        focus = next.map(Stop.folder) ?? .add
        model.take(.removeFolder(folder.path))
    }
}
