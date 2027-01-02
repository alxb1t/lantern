import AppKit
import LanternKit
import LanternLook
import LanternPretend

// Draws each screen that is built into a folder, `pictures <folder>`: each under the name of its frame in
// `design/html/`, for a reviewer who lays the two side by side. No window appears on the screen.
//
// `pictures --screenshots <folder> <name> …` takes a screenshot of each of these screens instead, for the README: the
// screen is shown in a window on the screen, in front, and macOS takes the picture (`Screenshot.swift`).

/// The window with the Load view.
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

/// The window with the Hogs view.
let hogs: [Picture] = HogsScene.allCases.flatMap { scene in
    let content = WindowContent(scene.overview, clock: PopoverScene.clock)
    return Picture.ofWindow(
        scene.frame, height: scene == .services ? 640 : 520,
        WindowView(content, view: .hogs, hogs: scene.content))
}

/// What no frame shows of the list of services: *Apple* unfolded, and a service in a crash loop, whose word is the
/// widest. Both in the smallest window.
var appleUnfolded = HogsScene.listing
appleUnfolded.opened = nil
appleUnfolded.unfolded = [.otherSoftware: false, .apple: true]
var looping = HogsScene.listing
let twelveMinutesAgo = looping.now - 12 * 60
looping.services?.insert(
    KnownService(
        id: ServiceID(label: "com.acme.loom-watcher", domain: .system), state: .crashLooping,
        since: twelveMinutesAgo, lastExit: .signal(6), runs: 40,
        owner: .otherSoftware), at: 0)
// The list is longer than the window: with a bar that takes room a row ends left of it.
let barRoom = MacScrollBars().room
let serviceStates: [Picture] = [
    ("hogs-services-apple", appleUnfolded), ("hogs-services-looping", looping),
].flatMap { name, listing in
    Picture.ofWindow(
        name, width: Dimension.windowMinimumWidth.points,
        height: Dimension.windowDefaultHeight.points,
        WindowView(
            WindowContent(HogsScene.services.overview, clock: PopoverScene.clock), view: .hogs,
            hogs: HogsScene.content(of: listing), barRoom: barRoom))
}

/// The window with the Disk view.
let disk: [Picture] = DiskScene.allCases.flatMap { scene in
    let content = WindowContent(scene.overview, clock: PopoverScene.clock)
    let height: Double =
        switch scene {
        case .scanned: 666
        case .scanning: 706
        case .firstScan, .notScanned: 520
        case .notAllowed: 690
        case .noCodeFolders: 640
        }
    return Picture.ofWindow(
        scene.frame, height: height,
        WindowView(content, view: .disk, disk: scene.content, pointed: scene.pointed))
}

/// The Disk view in the narrowest window, as high as it opens so that the last place is in it. No frame.
let narrowDisk: [Picture] = Picture.ofWindow(
    "disk-watch-narrow", width: Dimension.windowMinimumWidth.points,
    height: Dimension.windowDefaultHeight.points,
    WindowView(
        WindowContent(DiskScene.notAllowed.overview, clock: PopoverScene.clock), view: .disk,
        disk: DiskScene.crowded))

/// The same, as high as the projects need: one lies deep in its code folder, its name whole and its path cut. No frame.
let narrowProjects: [Picture] = Picture.ofWindow(
    "disk-projects-narrow", width: Dimension.windowMinimumWidth.points, height: 820,
    WindowView(
        WindowContent(DiskScene.notAllowed.overview, clock: PopoverScene.clock), view: .disk,
        disk: DiskScene.crowded))

/// The same while a scan runs. No frame.
let narrowScan: [Picture] = Picture.ofWindow(
    "disk-scanning-narrow", width: Dimension.windowMinimumWidth.points,
    height: Dimension.windowDefaultHeight.points,
    WindowView(
        WindowContent(DiskScene.scanning.overview, clock: PopoverScene.clock), view: .disk,
        disk: DiskScene.crowdedScanning))

/// A known place and a code folder that are not on this Mac, in the window as it is and in the narrowest. No frame.
let elsewhereDisk: [Picture] =
    [("disk-elsewhere", 760.0), ("disk-elsewhere-narrow", Dimension.windowMinimumWidth.points)]
    .flatMap { name, width in
        Picture.ofWindow(
            name, width: width, height: 730,
            WindowView(
                WindowContent(DiskScene.scanned.overview, clock: PopoverScene.clock), view: .disk,
                disk: DiskScene.elsewhere))
    }

/// A known place and a code folder that were not read to their ends, in the window as it is and in the narrowest. No
/// frame.
let notReadDisk: [Picture] =
    [("disk-not-read", 760.0), ("disk-not-read-narrow", Dimension.windowMinimumWidth.points)]
    .flatMap { name, width in
        Picture.ofWindow(
            name, width: width, height: 780,
            WindowView(
                WindowContent(DiskScene.scanned.overview, clock: PopoverScene.clock), view: .disk,
                disk: DiskScene.notRead))
    }

/// The window with the Health view.
let health: [Picture] = HealthScene.allCases.flatMap { scene in
    let content = WindowContent(scene.overview, clock: PopoverScene.clock)
    return Picture.ofWindow(
        scene.frame, height: 520,
        WindowView(content, view: .health, health: scene.content))
}

/// The Health view in the narrowest window, with the longest words, as high as they need. No frame.
let narrowHealth: [Picture] = Picture.ofWindow(
    "health-narrow", width: Dimension.windowMinimumWidth.points, height: 620,
    WindowView(
        WindowContent(HealthScene.warnAndNotAvailable.overview, clock: PopoverScene.clock),
        view: .health, health: HealthScene.crowded))

/// The smallest window, with a peak chosen and the clock of 12 hours: the longest line that a choice has. No frame.
let twelveHours = ClockStyle(has24Hours: false, timeZone: PopoverScene.clock.timeZone)
let smallest: [Picture] = Picture.ofWindow(
    "load-peak-selected-smallest", width: Dimension.windowMinimumWidth.points,
    height: Dimension.windowMinimumHeight.points,
    WindowView(
        WindowContent(LoadScene.peakSelected.overview, clock: twelveHours), view: .load,
        load: LoadScene.peakSelected.content(clock: twelveHours)))

/// The popover with the memory at *warn*, which no frame shows: its words are among the longest of a row.
var short = PopoverScene.normal.overview
if case .read(let read) = short.health, let memory = read.memory {
    let critical = MemoryUse(pressure: .critical, memory: memory.value.memory)
    short.health = .read(
        Health(battery: read.battery, memory: Dated(critical, date: memory.date)))
}

/// The settings sheet over the window with Load.
let settings: [Picture] = SettingsScene.allCases.flatMap { scene in
    let load = LoadScene.now
    let content = WindowContent(load.overview, clock: PopoverScene.clock)
    let sheet = SettingsView(scene.content, windowHeight: 520)
    return Picture.ofSheet(
        scene.frame, sheetHeight: sheet.height,
        under: WindowView(content, view: .load, load: load.content)
    ) { sheet }
}

/// What the app says when it cannot do its work (plan 12, D14 and D15), in its longest words. No frames.
let lost: Overview = {
    var overview = PopoverScene.normal.overview
    overview.trouble = .minuteNotRecorded
    return overview
}()
let trouble: [Picture] =
    Picture.inBoth("popover-record-in-use", width: 320, height: 247) { _ in
        PopoverView(PopoverContent(Overview(trouble: .recordInUse), clock: PopoverScene.clock))
    }
    + Picture.inBoth("popover-minute-not-recorded", width: 320, height: 247) { _ in
        PopoverView(PopoverContent(lost, clock: PopoverScene.clock))
    }
    + Picture.ofWindow(
        "load-record-in-use", width: Dimension.windowMinimumWidth.points,
        height: Dimension.windowDefaultHeight.points,
        WindowView(
            WindowContent(Overview(trouble: .recordInUse), clock: PopoverScene.clock), view: .load,
            load: LoadScene.noData.content))

/// The settings sheet after changes that could not be saved, under a row of each kind.
let notSaved: [Picture] = {
    let load = LoadScene.now
    var content = SettingsScene.on.content
    content.unsaved = [.startAtLogin, .overload, .folders]
    let sheet = SettingsView(content, windowHeight: 520)
    return Picture.ofSheet(
        "settings-not-saved", sheetHeight: sheet.height,
        under: WindowView(
            WindowContent(load.overview, clock: PopoverScene.clock), view: .load,
            load: load.content)
    ) { sheet }
}()

/// Every picture that is drawn: a new screen is added here.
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
    + Picture.inBoth("popover-memory-critical", width: 320, height: 247) { _ in
        PopoverView(PopoverContent(short, clock: PopoverScene.clock))
    }
    + Picture.inBoth(NoticeScene.frame, width: 460, height: 236) { Notifications(isDark: $0) }
    + windows
    + hogs
    + serviceStates
    + disk
    + narrowDisk + narrowProjects + narrowScan + elsewhereDisk + notReadDisk
    + health + narrowHealth
    + smallest
    + settings + trouble + notSaved
    // The items of the sidebar, the controls and the marks of a state, each as it looks by itself.
    + Picture.inBoth("component-controls", width: 740, height: 880) { _ in ComponentControls() }

// It keeps itself out of the Dock, with a window on the screen too.
NSApplication.shared.setActivationPolicy(.accessory)
let arguments = Array(CommandLine.arguments.dropFirst())
if arguments.first == "--screenshots" {
    guard arguments.count > 2 else {
        print("Of which screens, and into which folder? pictures --screenshots <folder> <name> …")
        exit(1)
    }
    Screenshot.take(Array(arguments.dropFirst(2)), of: screens, into: arguments[1])
}
guard let folder = arguments.first else {
    print("Into which folder?")
    exit(1)
}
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
