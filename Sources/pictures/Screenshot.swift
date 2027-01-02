import AppKit
import LanternKit
import LanternLook
import LanternPretend
import ScreenCaptureKit
import SwiftUI

/// The screenshots of the README (`make readme-pictures`). Each screen is shown as the app shows it: the window is the
/// app's own, on the screen, in front and with the keyboard, and the popover is the system's, as Lantern sets it up,
/// under a lantern in the menu bar. What they show is the sample data of the pretend Mac. macOS takes each picture of
/// the window alone, without its shadow and without anything else of the screen.
///
/// macOS asks once whether the program that started this may record the screen: that is for the person at the Mac to
/// answer. Nothing here can be tried where there is no screen, so no test runs it.
@MainActor
enum Screenshot {
    struct NotTaken: Error, CustomStringConvertible {
        let description: String
    }

    /// Takes them one after the other, says the path of each, and ends the program. It never returns.
    static func take(_ names: [String], of screens: [Picture], into folder: String) -> Never {
        let application = NSApplication.shared
        Task { @MainActor in
            do {
                for name in names {
                    guard let picture = screens.first(where: { $0.name == name }) else {
                        throw NotTaken(description: "there is no screen \(name)")
                    }
                    let file = URL(filePath: folder).appending(path: "\(name).png")
                    try await shot(of: picture).write(to: file)
                    print(file.path(percentEncoded: false))
                }
            } catch {
                print("error: \(error)")
                exit(1)
            }
            exit(0)
        }
        application.run()
        exit(1)
    }

    private static func shot(of picture: Picture) async throws -> Data {
        picture.isWindow ? try await shotOfWindow(picture) : try await shotOfPopover(picture)
    }

    private static func appearance(of picture: Picture) -> NSAppearance? {
        NSAppearance(named: picture.isDark ? .darkAqua : .aqua)
    }

    /// The window of the app with this screen in it, as large as the picture asks.
    private static func shotOfWindow(_ picture: Picture) async throws -> Data {
        let window = MainWindow(picture.view)
        window.appearance = appearance(of: picture)
        window.setContentSize(picture.size)
        window.center()
        (NSApplication.shared as any ComesInFront).comeInFront()
        window.makeKeyAndOrderFront(nil)
        defer { window.close() }
        try await waitUntil("the window did not come to the front") { window.isKeyWindow }
        return try await taken(of: window)
    }

    /// The popover under a lantern in the menu bar, which is there for as long as the picture takes.
    private static func shotOfPopover(_ picture: Picture) async throws -> Data {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        defer { NSStatusBar.system.removeStatusItem(item) }
        guard let button = item.button else {
            throw NotTaken(description: "the menu bar gave no place for the lantern")
        }
        button.image = .lantern(MenuBarIcon(look: .calm))
        try await Task.sleep(for: .milliseconds(500))

        let screen = NSHostingView(rootView: picture.view)
        screen.sizingOptions = []
        screen.frame = CGRect(origin: .zero, size: picture.size)
        let controller = NSViewController()
        controller.view = screen
        let popover = NSPopover()
        popover.beLanterns()
        popover.appearance = appearance(of: picture)
        popover.contentViewController = controller
        (NSApplication.shared as any ComesInFront).comeInFront()
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        popover.fitLanterns(around: screen)
        button.highlight(true)
        defer { popover.close() }
        guard let window = screen.window else {
            throw NotTaken(description: "the popover did not open")
        }
        window.makeKey()
        try await waitUntil("the popover did not open") { popover.isShown && window.isVisible }
        return try await taken(of: window)
    }

    /// Waits until it is so, and then for the screen to be drawn whole: a chart and a list take some turns.
    private static func waitUntil(_ else: String, _ isSo: () -> Bool) async throws {
        for _ in 0..<50 where !isSo() { try await Task.sleep(for: .milliseconds(100)) }
        guard isSo() else { throw NotTaken(description: `else`) }
        try await Task.sleep(for: .milliseconds(1_500))
    }

    /// The picture that macOS takes of one window, at the sharpness of its screen, as a PNG.
    private static func taken(of window: NSWindow) async throws -> Data {
        let shown: SCShareableContent
        do {
            shown = try await SCShareableContent.excludingDesktopWindows(
                false, onScreenWindowsOnly: true)
        } catch {
            throw NotTaken(
                description: """
                    macOS did not allow a screenshot (\(error.localizedDescription)). Allow the program that runs this, \
                    under System Settings, Privacy & Security, Screen & System Audio Recording, and run it again.
                    """)
        }
        let number = CGWindowID(window.windowNumber)
        guard let onScreen = shown.windows.first(where: { $0.windowID == number }) else {
            throw NotTaken(description: "macOS does not list the window among those on the screen")
        }
        let filter = SCContentFilter(desktopIndependentWindow: onScreen)
        let scale = Double(filter.pointPixelScale)
        let configuration = SCStreamConfiguration()
        configuration.width = Int((Double(filter.contentRect.width) * scale).rounded())
        configuration.height = Int((Double(filter.contentRect.height) * scale).rounded())
        configuration.showsCursor = false
        configuration.ignoreShadowsSingleWindow = true
        let image = try await SCScreenshotManager.captureImage(
            contentFilter: filter, configuration: configuration)
        guard
            let data = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
        else { throw NotTaken(description: "the screenshot could not be written as a PNG") }
        return data
    }
}

/// What can come in front of the app that has the keyboard.
@MainActor
private protocol ComesInFront {
    func comeInFront()
}

/// A program that a shell has started is not brought in front by `activate()`: macOS leaves the keyboard with the app
/// that has it, and the window would be shown as one in the background. The older call still takes it, as this Mac
/// showed. It is called through the protocol, which keeps the build quiet about its age.
extension NSApplication: ComesInFront {
    @available(macOS, deprecated: 14)
    fileprivate func comeInFront() { activate(ignoringOtherApps: true) }
}
