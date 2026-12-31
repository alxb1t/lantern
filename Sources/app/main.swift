import AppKit
import LanternKit
import LanternLook

@MainActor
func say(_ words: String) {
    FileHandle.standardError.write(Data((words + "\n").utf8))
}

// Before anything is read or written. Without a bundle, as `swift run app` starts it, the app has no name to be known by.
var copy: OneCopy?
if let name = Bundle.main.bundleIdentifier {
    switch OneCopy.start(as: name) {
    case .first(let first): copy = first
    case .second:
        say("\(Lantern.name) runs already, and opens its window")
        exit(0)
    case .noAnswer:
        say("Another \(Lantern.name) runs, and does not answer")
        exit(1)
    }
}

// A trial, and any start with a data folder of its own, stands apart from the user: it has macOS ask them nothing
// (plan 07, D4), and it leaves their login items alone, for its settings are not theirs.
let isApart = copy == nil || ProcessInfo.processInfo.environment[DataFolder.variable] != nil

// Asked once: one that is refused, such as for the files of somebody else in it, gets nothing written into it.
let folder = Result { try DataFolder.url() }

let lantern = LanternApp(
    engine: AppEngine { try Engine(mac: .real, folder: folder.get()) },
    folder: try? folder.get(), actions: MacFileActions(),
    notices: isApart ? SpokenNoticeCenter(say: say) : MacNoticeCenter(say: say),
    loginItems: isApart ? UntouchedLoginItems() : MacLoginItems(), chooser: MacFolderChooser(),
    // Also of a trial: the appearance is the app's own, and the choice that of its data folder.
    appearance: MacAppAppearance(),
    // The icon is there while the window is open. A trial, whose window nobody sees, never asks for it. Where macOS
    // refuses it, that is said.
    dock: MacDock(say: say),
    scrollBars: MacScrollBars(),
    // `make trial` sets it: nobody is to see the window of a trial.
    isWindowUnseen: ProcessInfo.processInfo.environment["LANTERN_UNSEEN"] != nil, copy: copy,
    say: say)
NSApplication.shared.delegate = lantern
NSApplication.shared.run()
