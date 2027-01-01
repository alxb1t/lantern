import AppKit
import LanternKit
import SwiftUI

/// The sidebar of the window: the four views, with room for a fifth, and the settings at its foot. The three buttons of
/// the window stand on its top.
///
/// It is no list of the system. That one takes the ground of the design, but it draws the chosen item in a colour of its own,
/// stands its items further apart, and shows neither the pointer nor a press.
struct Sidebar: View {
    private let model: WindowModel
    @FocusState private var focus: Part?
    /// The ring shows where the keyboard is, once it is used.
    @State private var isKeyboardUsed = false

    /// What Tab goes to. In the views the arrows go on.
    private enum Part: Hashable { case views, settings }

    init(_ model: WindowModel) {
        self.model = model
    }

    var body: some View {
        VStack(spacing: 0) {
            DragArea()
                .frame(height: 52)
            VStack(spacing: Space.one.points) {
                ForEach(Topic.allCases, id: \.self) { view in
                    SidebarButton(
                        .view(view), mark: model.content.mark(of: view),
                        isSelected: model.view == view,
                        isFocused: hasRing(.views) && model.view == view
                    ) {
                        isKeyboardUsed = false
                        focus = .views
                        model.view = view
                    }
                    .accessibilityLabel(model.content.label(of: view))
                    .accessibilityAddTraits(model.view == view ? .isSelected : [])
                }
            }
            .part(.views, $focus) { key in
                switch key {
                case .upArrow: model.move(.up)
                case .downArrow: model.move(.down)
                default: return false
                }
                isKeyboardUsed = true
                return true
            }
            Spacer(minLength: 0)
            SidebarButton(.settings, isFocused: hasRing(.settings)) {
                model.pressSettings()
            }
            .accessibilityLabel(SidebarPlace.settings.name)
            .part(.settings, $focus) { key in
                guard key == .space || key == .return else { return false }
                model.pressSettings()
                return true
            }
        }
        .padding(.horizontal, Space.five.points)
        .padding(.bottom, Space.six.points)
        .padding(.trailing, 1)
        .frame(width: Dimension.sidebarWidth.points)
        .background(Color(ColourToken.groundSidebar))
        .overlay(alignment: .trailing) {
            Color(ColourToken.lineHair).frame(width: 1)
        }
        .onAppear { focus = .views }
        // The window keeps this view while it is open, so it does not appear again when it is opened on another view.
        .onChange(of: model.openingsAgain) {
            isKeyboardUsed = false
            focus = .views
        }
        .noteKeyboard(focus, in: $isKeyboardUsed)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Views")
    }

    private func hasRing(_ part: Part) -> Bool { isKeyboardUsed && focus == part }
}

extension NSApplication {
    /// Whether what happens now comes from a click: the last event is one, in a window that is on the screen. That of a
    /// window that has closed since stays the last until another event is taken, as in the tests.
    var isAtAClick: Bool {
        guard let event = currentEvent, event.type == .leftMouseDown || event.type == .leftMouseUp
        else { return false }
        return event.window?.isVisible == true
    }
}

extension View {
    /// Notes each time that the focus moves whether a key moved it: only then the ring shows. Where the view moves it
    /// by itself, it says in `handed` what the ring is to do.
    func noteKeyboard(
        _ focus: some Equatable, in isKeyboardUsed: Binding<Bool>,
        handed: Binding<Bool?> = .constant(nil)
    ) -> some View {
        onChange(of: focus) {
            isKeyboardUsed.wrappedValue =
                handed.wrappedValue ?? (NSApplication.shared.currentEvent?.type == .keyDown)
            handed.wrappedValue = nil
        }
    }

    /// Makes this one stop for the keyboard, unless it cannot be used. It says of a key whether it was for it.
    ///
    /// Space and Return press once: held down they do nothing more, for what a press opens or takes away hands the
    /// keyboard on, and the next one would press that too.
    func part<Part: Hashable>(
        _ part: Part, _ focus: FocusState<Part?>.Binding, isEnabled: Bool = true,
        take: @escaping (KeyEquivalent) -> Bool
    ) -> some View {
        focusable(isEnabled)
            .focused(focus, equals: part)
            .focusEffectDisabled()
            .onKeyPress(phases: [.down, .repeat]) { press in
                let held = press.modifiers.intersection([.command, .control, .option, .shift])
                guard held.isEmpty else { return .ignored }
                if press.phase == .repeat, press.key == .space || press.key == .return {
                    return .handled
                }
                return take(press.key) ? .handled : .ignored
            }
    }
}
