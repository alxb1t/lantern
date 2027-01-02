import AppKit
import LanternKit
import LanternLook
import LanternOutside

@MainActor
func say(_ words: String) {
    FileHandle.standardError.write(Data((words + "\n").utf8))
}

// How this start stands to the user, and which of the variables of the trials count (plan 11, D8; plan 13, D13). One that
// is refused ends here, before the data folder and the lock are touched.
let standing = Standing(
    environment: ProcessInfo.processInfo.environment, identifier: Bundle.main.bundleIdentifier)
if let ignored = standing.ignored { say(ignored) }
if case .refused(let words) = standing.answer {
    say(words)
    exit(1)
}

// Asked once, before the lock: one that is refused, such as for the files of somebody else in it, gets nothing written
// into it.
let folder = Result { try DataFolder.url(environment: standing.environment) }

// Before anything of the folder is read or written. Without a bundle, as `swift run app` starts it, the app has no name
// to be known by, and takes neither lock nor port.
var copy: OneCopy?
if let name = Bundle.main.bundleIdentifier {
    switch OneCopy.start(as: name, in: try? folder.get(), say: say) {
    case .first(let first):
        copy = first
        if !first.canBeAsked {
            say(
                "Another program has the name of \(Lantern.name): it cannot be asked for its window"
            )
        }
    case .second:
        say("\(Lantern.name) runs already, and opens its window")
        exit(0)
    case .noAnswer:
        say("Another \(Lantern.name) runs, and does not answer")
        exit(1)
    }
}

// What acts on the Mac is the user's own start's alone.
let notices: any NoticeCenter = standing.choose(
    usersOwn: MacNoticeCenter(say: say), apart: SpokenNoticeCenter(say: say))
let loginItems: any LoginItems = standing.choose(
    usersOwn: MacLoginItems(), apart: UntouchedLoginItems())

let engine = AppEngine { try Engine(mac: .real, folder: folder.get()) }

let outside = Outside(
    actions: MacFileActions(), notices: notices, loginItems: loginItems,
    chooser: MacFolderChooser(),
    // Also of a trial: the appearance is the app's own, and the choice that of its data folder.
    appearance: MacAppAppearance(),
    // The icon is there while the window is open. A trial, whose window nobody sees, never asks for it. Where macOS
    // refuses it, that is said.
    dock: MacDock(say: say),
    // Also of a trial, in which nothing is pressed.
    announcer: MacAnnouncer(),
    scrollBars: MacScrollBars(),
    // With no screen open the app asks macOS for the least that keeps its readings on time.
    activities: MacAppActivities(),
    say: say)

let lantern = LanternApp(
    engine: engine, folder: try? folder.get(), outside: outside,
    // `make trial` sets it: nobody is to see the window of a trial.
    isWindowUnseen: standing.isWindowUnseen, copy: copy)
NSApplication.shared.delegate = lantern
NSApplication.shared.run()
