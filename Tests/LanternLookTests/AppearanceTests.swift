import AppKit
import LanternPretend
import Testing

@testable import LanternKit
@testable import LanternLook

/// What an appearance of macOS is nearest to.
let lightOrDark: [NSAppearance.Name] = [.aqua, .darkAqua]

/// A folder of a test's own, with this settings file when there is one. Who asks for it takes it away.
private func ownFolder(settings: String? = nil) throws -> URL {
    let folder = FileManager.default.temporaryDirectory.appending(
        path: "lantern-test-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    if let settings {
        try Data(settings.utf8).write(to: folder.appending(path: "settings.json"))
    }
    return folder
}

/// The app as `main.swift` makes it, but for what is outside Lantern.
@MainActor
private func app(
    engine: AppEngine, folder: URL, appearance: any AppAppearance
) -> LanternApp {
    LanternApp(
        engine: engine, folder: folder, actions: PretendFileActions(),
        notices: PretendNoticeCenter(), loginItems: PretendLoginItems(),
        chooser: PretendFolderChooser(), appearance: appearance, dock: PretendDock(),
        isWindowUnseen: true, say: { _ in })
}

/// What a test has waited for in vain.
struct NotCome: Error, CustomStringConvertible {
    let description: String
}

/// Waits for what comes by itself, however late. It throws which did not come: the test ends there.
@MainActor
func wait(for name: String, until isSo: @MainActor () throws -> Bool) async throws {
    let end = ContinuousClock.now + .seconds(20)
    while try !isSo() {
        guard ContinuousClock.now < end else { throw NotCome(description: "No \(name)") }
        try await Task.sleep(for: .milliseconds(20))
    }
}

/// Whether the view has drawn this colour of the design at a point of it, counted from its top left.
@MainActor
func hasDrawn(
    _ token: ColourToken, in appearance: NSAppearance.Name, at point: (x: Int, y: Int),
    of view: NSView
) throws -> Bool {
    // In the colours of the design, and not in those of the screen that this Mac has.
    let picture = try #require(
        NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: Int(view.bounds.width),
            pixelsHigh: Int(view.bounds.height), bitsPerSample: 8, samplesPerPixel: 4,
            hasAlpha: true, isPlanar: false, colorSpaceName: .calibratedRGB, bytesPerRow: 0,
            bitsPerPixel: 0)?.retagging(with: .sRGB))
    view.cacheDisplay(in: view.bounds, to: picture)
    var pixel = [0, 0, 0, 0]
    picture.getPixel(&pixel, atX: point.x, y: point.y)
    let value = token.value(in: appearance)
    return zip(pixel, [UInt32(16), 8, 0]).allSatisfy { abs($0 - Int((value >> $1) & 0xFF)) < 3 }
}

/// On a view of the test's own, in the place of the app: the app of the tests keeps its appearance.
@MainActor @Test func macOSIsGivenLightOrDarkAndNothingWhereTheAppFollowsIt() {
    let view = NSView()
    let app = MacAppAppearance(view)

    app.hold(.dark)
    #expect(view.effectiveAppearance.bestMatch(from: lightOrDark) == .darkAqua)
    app.hold(.light)
    #expect(view.effectiveAppearance.bestMatch(from: lightOrDark) == .aqua)
    app.hold(nil)
    #expect(view.appearance == nil)
}

/// Plan 09, D6. macOS gives a test no appearance with more contrast: it has one only while the user has set it so.
/// So the test holds the names that are asked for, and their colours.
@MainActor @Test func withIncreaseContrastWhatIsHeldTakesTheColoursOfHighContrast() {
    let light = ShownAppearance(isDark: false, isHighContrast: true)
    let dark = ShownAppearance(isDark: true, isHighContrast: true)

    #expect(ShownAppearance.light.name == .aqua)
    #expect(ShownAppearance.dark.name == .darkAqua)
    #expect(light.name == .accessibilityHighContrastAqua)
    #expect(dark.name == .accessibilityHighContrastDarkAqua)
    #expect(ColourToken.lineHair.value(in: ShownAppearance.light.name) == 0xD0D8E5)
    #expect(ColourToken.lineHair.value(in: light.name) == 0x6F7C98)
    #expect(ColourToken.lineHair.value(in: ShownAppearance.dark.name) == 0x2B3754)
    #expect(ColourToken.lineHair.value(in: dark.name) == 0x6F7D99)

    // While *Increase contrast* is off macOS takes the plain one for it: light stays light, and dark dark.
    let view = NSView()
    let app = MacAppAppearance(view)
    app.hold(light)
    #expect(view.effectiveAppearance.bestMatch(from: lightOrDark) == .aqua)
    app.hold(dark)
    #expect(view.effectiveAppearance.bestMatch(from: lightOrDark) == .darkAqua)
}

/// The choice goes from the settings of the app to its appearance: at its start, and at each step in the sheet.
@MainActor @Test func theAppHoldsTheChoiceFromItsStartAndTakesANewOneAtOnce() throws {
    let folder = try ownFolder(settings: #"{"appearance": "light", "colour": "green"}"#)
    defer { try? FileManager.default.removeItem(at: folder) }
    let mac = PretendAppAppearance(.dark)
    struct NoEngine: Error {}

    let lantern = app(engine: AppEngine { throw NoEngine() }, folder: folder, appearance: mac)
    #expect(mac.shown == .light)

    lantern.window.settingsSession.take(.appearance(.dark))
    #expect(mac.shown == .dark)
    mac.system = .light
    #expect(mac.shown == .dark)

    lantern.window.settingsSession.take(.appearance(.auto))
    #expect(mac.held == nil)
    let written = try JSONSerialization.jsonObject(
        with: Data(contentsOf: folder.appending(path: "settings.json")))
    #expect((written as? [String: Any])?["appearance"] as? String == "auto")
    #expect((written as? [String: Any])?["colour"] as? String == "green")
}

extension OnScreen {
    @MainActor @Suite struct AppearanceTests {
        /// The real window and the real sheet, which nobody sees, with the appearance of the app of the tests. Dark and
        /// light are both held, and one of them is not what the Mac of the test is set to.
        @Test(.timeLimit(.minutes(1)))
        func theWindowAndTheSheetTakeTheChoiceAtOnce() async throws {
            keepTheTestsGoing()
            NSApplication.shared.setActivationPolicy(.accessory)
            let folder = try ownFolder()
            defer { try? FileManager.default.removeItem(at: folder) }
            let engine = try Engine(mac: .pretend(), folder: folder)
            // Before the folder goes.
            defer { await engine.close() }
            let lantern = app(
                engine: AppEngine { engine }, folder: folder, appearance: MacAppAppearance())
            defer {
                lantern.window.closeSettings()
                lantern.window.window?.close()
                NSApplication.shared.appearance = nil
            }
            lantern.open(.settings)
            try await wait(for: "sheet") {
                lantern.window.settingsSheet != nil
                    && lantern.window.window?.attachedSheet === lantern.window.settingsSheet
            }
            let window = try #require(lantern.window.window)
            let sheet = try #require(lantern.window.settingsSheet)
            window.setContentSize(NSSize(width: 760, height: 520))
            let views = try #require(window.contentView)
            let rows = try #require(sheet.contentView)

            for (choice, name) in [
                (Appearance.dark, NSAppearance.Name.darkAqua), (.light, .aqua), (.dark, .darkAqua),
            ] {
                lantern.window.settingsSession.take(.appearance(choice))

                try await wait(for: "\(choice) window and sheet") {
                    [window, sheet].allSatisfy {
                        $0.effectiveAppearance.bestMatch(from: lightOrDark) == name
                    }
                }
                // What is drawn follows: the sidebar, and the top of the sheet.
                try await wait(for: "sidebar in \(choice)") {
                    try hasDrawn(.groundSidebar, in: name, at: (60, 300), of: views)
                }
                try await wait(for: "ground of the sheet in \(choice)") {
                    try hasDrawn(
                        .groundPopoverTop, in: name, at: (Int(rows.bounds.width) / 2, 2), of: rows)
                }
            }

            // Back to Auto, and they follow macOS again.
            lantern.window.settingsSession.take(.appearance(.auto))
            try await wait(for: "app without an appearance of its own") {
                NSApplication.shared.appearance == nil
            }
            try await wait(for: "window and sheet in the appearance of macOS") {
                let ofMacOS = NSApplication.shared.effectiveAppearance.bestMatch(from: lightOrDark)
                return [window, sheet].allSatisfy {
                    $0.effectiveAppearance.bestMatch(from: lightOrDark) == ofMacOS
                }
            }
        }
    }
}
