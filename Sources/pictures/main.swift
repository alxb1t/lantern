import AppKit
import LanternKit
import LanternLook
import LanternPretend

// Draws each screen that is built into a folder, `pictures <folder>`: each under the name of its frame in
// `docs/design/html/`, for a reviewer who lays the two side by side. No window appears on the screen.

/// The window with the Load view: the other views come with their own iterations.
let windows: [Picture] = LoadScene.allCases.flatMap { scene in
    let content = WindowContent(scene.overview, clock: PopoverScene.clock)
    let height: Double =
        switch scene {
        case .now, .firstDay, .noData, .onBattery: 520
        case .peakSelected: 700
        case .momentSelected: 672
        case .asleep, .noRecord: 566
        }
    return Picture.ofWindow(
        scene.frame, height: height, WindowView(content, view: .load, load: scene.content))
}

/// All that is built so far: a new screen is added here.
let screens: [Picture] =
    Picture.inBoth("icon-looks", width: 760, height: 250) { IconLooks(isDark: $0) }
    // The popover by itself: its frames show it under a menu bar, on a desktop.
    + PopoverScene.allCases.flatMap { scene in
        Picture.inBoth(scene.frame, width: 320, height: 247) { _ in
            PopoverView(PopoverContent(scene.overview, clock: PopoverScene.clock))
        }
    }
    // The ring of the keyboard, which the design shows in `component-panels`.
    + Picture.inBoth("popover-focused", width: 320, height: 247) { _ in
        PopoverView(
            PopoverContent(PopoverScene.normal.overview, clock: PopoverScene.clock),
            stop: .row(.hogs))
    }
    + windows
    // The parts that the later views are made of.
    + Picture.inBoth("component-row", width: 740, height: 644) { _ in ComponentRows() }
    + Picture.inBoth("component-controls", width: 740, height: 880) { _ in ComponentControls() }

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
