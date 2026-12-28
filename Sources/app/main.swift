import AppKit
import LanternKit
import LanternLook

let lantern = LanternApp(
    engine: AppEngine { try Engine(mac: .real, folder: DataFolder.url()) },
    say: { FileHandle.standardError.write(Data(($0 + "\n").utf8)) })
NSApplication.shared.delegate = lantern
NSApplication.shared.run()
