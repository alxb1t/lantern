import AppKit

// Draws each screen that is built into a folder, `pictures <folder>`: each under the name of its frame in
// `docs/design/html/`, for a reviewer who lays the two side by side. No window appears on the screen.

/// All that is built so far: a new screen is added here.
let screens = Picture.inBoth("icon-looks", width: 760, height: 250) { IconLooks(isDark: $0) }

guard let folder = CommandLine.arguments.dropFirst().first else {
    print("Into which folder?")
    exit(1)
}
NSApplication.shared.setActivationPolicy(.accessory)
do {
    for picture in screens {
        let file = URL(filePath: folder).appending(path: "\(picture.name).png")
        try picture.draw().write(to: file)
        print(file.path(percentEncoded: false))
    }
} catch {
    print("\(error)")
    exit(1)
}
