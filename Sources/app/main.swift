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

let lantern = LanternApp(
    engine: AppEngine { try Engine(mac: .real, folder: DataFolder.url()) },
    folder: try? DataFolder.url(), actions: MacFileActions(),
    // A trial has a data folder of its own, and never has macOS ask the user something (plan 07, D4).
    notices: copy == nil || ProcessInfo.processInfo.environment[DataFolder.variable] != nil
        ? SpokenNoticeCenter(say: say) : MacNoticeCenter(),
    loginItems: MacLoginItems(), chooser: MacFolderChooser(),
    // `make trial` sets it: nobody is to see the window of a trial.
    isWindowUnseen: ProcessInfo.processInfo.environment["LANTERN_UNSEEN"] != nil, copy: copy,
    say: say)
NSApplication.shared.delegate = lantern
NSApplication.shared.run()
