import AppKit
import SwiftUI

// The questions of the look that code can answer: `look <picture.png>`.
// A window that is never shown holds a view with its own grounds and the system's controls; the view is drawn
// into a picture, and the place of the window's three buttons is read. No window appears on the screen.

func colour(_ hex: UInt32) -> Color {
    Color(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
}

struct Frame: View {
    @State private var on = true
    @State private var off = false
    @State private var period = 0
    private let fill = colour(0x4370D4)

    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 4) {
                ForEach(["Load", "Hogs", "Disk", "Health"], id: \.self) { name in
                    Text(name).font(.system(size: 13)).foregroundStyle(colour(0xE8EDF5))
                        .frame(maxWidth: .infinity, minHeight: 28, alignment: .leading).padding(.horizontal, 10)
                        .background(name == "Load" ? colour(0x283A62) : .clear, in: RoundedRectangle(cornerRadius: 7))
                }
                Spacer()
            }
            .padding(.top, 52).padding(.horizontal, 8)
            .frame(width: 156).background(colour(0x0E1626))
            VStack(alignment: .leading, spacing: 14) {
                Text("Load").font(.system(size: 15, weight: .semibold)).foregroundStyle(colour(0xE8EDF5))
                HStack(alignment: .firstTextBaseline) {
                    Text("4.3").font(.system(size: 40, weight: .medium)).monospacedDigit().foregroundStyle(colour(0xE8EDF5))
                    Text("calm").font(.system(size: 13)).foregroundStyle(colour(0xA6B2C7))
                }
                Picker("", selection: $period) {
                    Text("24 hours").tag(0)
                    Text("7 days").tag(1)
                }
                .pickerStyle(.segmented).labelsHidden().frame(width: 180)
                Toggle("Start at login", isOn: $on).toggleStyle(.switch).tint(fill).foregroundStyle(colour(0xE8EDF5))
                Toggle("Health warning", isOn: $off).toggleStyle(.switch).tint(fill).foregroundStyle(colour(0xE8EDF5))
                HStack {
                    Button("Rescan") {}
                    Button("Done") {}.buttonStyle(.borderedProminent).tint(fill)
                }
                Text("~/Library/Caches").font(.system(size: 11, design: .monospaced)).foregroundStyle(colour(0xA6B2C7))
                Spacer()
            }
            .padding(20).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(LinearGradient(colors: [colour(0x121B2E), colour(0x1B2740)], startPoint: .top, endPoint: .bottom))
        }
        .frame(width: 760, height: 520)
    }
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)

let window = NSWindow(
    contentRect: NSRect(x: 0, y: 0, width: 760, height: 520),
    styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
    backing: .buffered, defer: false)
window.titlebarAppearsTransparent = true
window.titleVisibility = .hidden
window.appearance = NSAppearance(named: .darkAqua)
window.contentMinSize = NSSize(width: 680, height: 440)
window.contentView = NSHostingView(rootView: Frame())

func settle() {
    window.contentView?.layoutSubtreeIfNeeded()
    RunLoop.main.run(until: Date().addingTimeInterval(0.4))
}

func buttons(_ what: String) {
    guard let close = window.standardWindowButton(.closeButton), let zoom = window.standardWindowButton(.zoomButton)
    else { return print("\(what): the window has no buttons") }
    let box = close.convert(close.bounds, to: nil)
    let last = zoom.convert(zoom.bounds, to: nil)
    print(String(format: "%@: buttons from x %.1f to %.1f, %.1f pt from the top, %.0f high", what, box.minX, last.maxX, window.frame.height - box.maxY, box.height))
}

settle()
print("screens: \(NSScreen.screens.count); the window's scale: \(window.backingScaleFactor)")
print("content fills the window: \(window.contentLayoutRect.height < window.frame.height ? "under the title bar too" : "no")")
buttons("no title bar")

// Can the buttons be moved to 18 pt from the top, and do they stay there after a layout?
if let close = window.standardWindowButton(.closeButton), let bar = close.superview {
    for kind in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton] {
        guard let button = window.standardWindowButton(kind) else { continue }
        button.setFrameOrigin(NSPoint(x: button.frame.minX + 10, y: bar.bounds.height - 18 - button.frame.height))
    }
    buttons("moved by hand")
    window.setContentSize(NSSize(width: 800, height: 560))
    settle()
    buttons("after a resize")
    window.setContentSize(NSSize(width: 760, height: 520))
}

// The other way: a unified toolbar makes the title bar taller.
window.toolbar = NSToolbar(identifier: "probe")
window.toolbarStyle = .unified
settle()
buttons("with an empty unified toolbar")
window.toolbar = nil
settle()

// The picture.
let path = CommandLine.arguments.dropFirst().first ?? "look.png"
if let target = window.contentView?.superview ?? window.contentView,
    let picture = target.bitmapImageRepForCachingDisplay(in: target.bounds)
{
    target.cacheDisplay(in: target.bounds, to: picture)
    if let data = picture.representation(using: .png, properties: [:]) {
        try? data.write(to: URL(fileURLWithPath: path))
        print("picture: \(picture.pixelsWide) x \(picture.pixelsHigh) pixels, at \(path)")
    }
} else {
    print("picture: nothing to draw from")
}
// The cloud trial pushed this line.
