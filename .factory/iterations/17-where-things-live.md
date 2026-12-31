# Iteration 17 — Where things live · settled 2026-12-31

**Each file lies where its job says: the bodies of the command line programs in a library the app does not link,
all that acts outside the app in a target of its own, and the rest in folders by layer. No line of code changes
what it does.**

- **Where:** a cloud session; GitHub's run on each push is the check (`AGENTS.md`, *In a cloud session*).
  **Needs on `main`:** 0 to 7 and 9 to 16. **After it:** 18, the documents: its map of the code and its page on
  the architecture describe the folders and targets that this iteration leaves. `docs/design/` is not moved here:
  18 moves it.
- **From:** the review of 2026-12-31, three findings on the architecture: R5-9, R5-11, R5-12. Each is written out
  below, as the code stood at `7715bde`. They come last of the structure on purpose: iterations 15 and 16 remove
  and reshape code, and a file is moved once, after it has settled.
- **Design:** none. No frame, no token and no word of `docs/design/SPEC.md` changes.
- **No decision waits for the operator.**

## What is made

| | what | why | closes |
|---|---|---|---|
| 1 | the two guards that read the sources find every file of `Sources/` wherever it lies, and name a file by its path from there | a file moved into a folder would drop out of the scan for writes with no failure, and the other guard names a file by its last two parts | what R5-11 stands on |
| 2 | a library `LanternTools` for the bodies of the command line programs. The programs link it; the app and `pictures` do not | the library that an app which only reads links held a loop that asks all it can of a core, and 12 files that no screen runs | R5-9 |
| 3 | a library `LanternOutside` for all that acts outside the app: the six forms of the Mac, the one-copy port and the app's delegate. `pictures` does not link it | whoever checks "the app only reads" had to know to look among the views, and the next thing that acts outside had no named place | R5-12 |
| 4 | the files of `LanternKit` and of `LanternLook` lie in folders by layer | 134 and 72 files of four layers lay side by side | R5-11 |
| 5 | a type that many files use lies in a file of its name | `Topic` lay in the engine's answers, and the state of a service among the states | R5-11 |
| 6 | `Package.swift` and the table of `AGENTS.md` say what each target and each folder holds, and which one a new thing belongs in | both described `LanternLook` as the tokens, the drawings, the icon and the screens | R5-11, R5-12 |

## Decisions

| | decision | by |
|---|---|---|
| D1 | the guards first, in a phase of their own, before any file moves. If an earlier iteration has already made the scan for writes walk `Sources/` (R5-3 of the same review), that half is done; the guard against starting a process still names a file by its last two path components, and changes to the path from `Sources/` here | agent |
| D2 | **a file moves into `LanternTools` only if nothing of `LanternKit`, `LanternLook`, `LanternOutside` or `app` names what it declares.** At `7715bde` those are `Report.swift`, `ReportLines.swift`, `DiskCheck.swift`, `CostMeasure.swift`, `CostReport.swift`, `PeakRun.swift`, `BusyLoop.swift`, `EngineLines.swift`, `ProcessCost.swift`, `ProcessCostReader.swift`, and `HealthReport.swift` and `ServicesReport.swift` if plan 15 left them. `EndSignals.swift` stays: the app ends by it | agent |
| D3 | what the tools need of the library and no other module may have is `package`, not `public`: the engine's initialiser with a patience, its cost, the size of its record. `Mac.user` leaves `Mac` and becomes an argument of the report, the only thing that reads it | agent |
| D4 | the one `say` that `engine`, `cost` and `peak` each wrote for themselves is written once, in `LanternTools` | agent |
| D5 | the app's delegate, `LanternApp.swift`, moves to `LanternOutside` with the adaptors: it is the app itself, and it is what ends it. The types of `LanternLook` that it names, the window, the icon, the popover and the menu, become `package` with what their initialisers name. The review's other way, the eight files in the executable target `app`, is not taken: their tests would import an executable | agent |
| D6 | `Outside` (plan 16, D5) is built in `LanternOutside`, once for the app and once for a start that stands apart; `Sources/app/main.swift` asks for one of the two and holds no name of a `Mac…` type | agent |
| D7 | the tests stay in their two targets, flat: a test is found by the name of what it tests. `LanternKitTests` also links `LanternTools`, and `LanternLookTests` also links `LanternOutside`; a test file imports the module its subject moved to. No test changes but for that line | agent |
| D8 | the folders of `LanternKit`: `Mac` (a reader for each value, and what a reader reads through), `Record` (the record, its database, and the two files beside it: the settings and the window's place), `Rules` (the limits, the states, and what is worked out of readings with no clock and no file), `Engine` (the engine, its schedule, and what it keeps between two rounds), `Screens` (the sessions, the contents and the words of the four views, the popover, the icon and the settings), `Outside` (the interfaces for what acts outside, and `Outside` itself). A file that fits none lies at the top of the target; there are five or fewer | agent |
| D9 | the folders of `LanternLook`: `Tokens`, `Drawings` (the coordinates and looks that name no SwiftUI and no AppKit), `Parts` (the row, the controls, the panel, the mark, the charts), `Views` (Load, Hogs, Disk, Health), `Window` (the window, its sidebar, its model, the settings sheet), `MenuBar` (the icon and the popover) | agent |
| D10 | `LanternPretend`, `pictures` and the programs keep their flat folders: none has more than 24 files | agent |
| D11 | no type, function or case is renamed. The words that mean several things (`stretch`, `errand`, `Mac`, `Look`, `Topic` beside `view`, `Minute` for a row of five) go into the glossary of iteration 18, which the review asks for first. The types that move to a file of their name: `Topic` with its name and `inPopover`; `ServiceState` to the file of the services; `Destination`; `FolderChooser`; `NoticeCenter`, `NoticeSender` and `SpokenNoticeCenter` together; and each answer of the engine that lies in a session's or a content's file, to a file whose name begins with `Engine` | agent |
| D12 | a file is moved with `git mv`, in a commit that changes no line of it but an `import` or an access word, so that its history follows it | agent |
| D13 | a finding that an earlier iteration has already mended, or whose code is gone from `main`, is dropped; the report says which and why. Lines, names and counts below are those of `7715bde`: the conductor goes by what `main` says | agent |

## The findings

Each as the review found it, then what holds after.

**R5-9, the bodies of the programs in the app's library.** `Report.swift` (239 lines), `ReportLines.swift` (80),
`ServicesReport.swift` (65), `HealthReport.swift` (42), `DiskCheck.swift` (137), `CostMeasure.swift` (107),
`CostReport.swift` (106), `PeakRun.swift` (216), `BusyLoop.swift` (15), `EngineLines.swift` (159),
`ProcessCost.swift` and `ProcessCostReader.swift` serve `make readings`, `services`, `health`, `disk`, `cost`,
`peak` and `engine`, which `AGENTS.md` calls "no part of the app". They are public in the library that the app
links: about 1,250 of its 12,310 lines. `BusyLoop.run` is a loop that asks all it can of a core
(`BusyLoop.swift:7-14`); whether the shipped binary holds it, only the built binary can show. `Mac.folderSize`
and `Mac.user` (`Mac.swift:7`, `:23`) are read only by the report (`Report.swift:22`, `:68`). `EndSignals.swift`
was counted with them and is not one: `LanternApp.swift:97` uses it.
*After, with D2 to D4:* `Sources/LanternTools/` holds those files; `Package.swift` has the library, and
`readings`, `disk`, `engine`, `cost` and `peak` depend on it. `app` and `pictures` depend on nothing that depends
on it. `Mac` has no `user` (and no `folderSize`: plan 15 took it). A newcomer tells from the folder which files
the app runs.

**R5-12, what acts outside lies among the views.** `Sources/app` is 42 lines of wiring. The app delegate with
quit and logout (`LanternApp.swift`, 159 lines), the one-copy port (`OneCopy.swift`), and all that acts on macOS
live in `LanternLook` among 72 files of views and drawings: `MacFileActions.swift` (Finder, the clipboard,
System Settings), `MacLoginItems.swift` (`SMAppService`, register and unregister), `MacNoticeCenter.swift`
(UserNotifications), `MacDock.swift` (the activation policy), `MacFolderChooser.swift`, `MacAppAppearance.swift`.
`Package.swift` has `pictures` link `LanternLook`, so the program that draws frames links the login item and the
notifications. The guard against starting a process does name these files as its exceptions; no document does.
*After, with D5 and D6:* `Sources/LanternOutside/` holds the eight files; `Package.swift` has the library, which
depends on `LanternKit` and `LanternLook`, and `app` depends on all three. `pictures` depends on `LanternKit`,
`LanternLook` and `LanternPretend` alone. Every exception of the guard that names a way to act on macOS is a file
of `LanternOutside`, and its comment in `Package.swift` and its row in `AGENTS.md` say: all that acts outside the
app is here, and a new thing that does goes here.

**R5-11, one flat folder.** `Sources/LanternKit` has no subfolder: readers, engine and record, sessions and
contents, and the reports of the programs lie side by side, 134 files; `LanternLook` has 72. Types that are not
where their name says: `Topic` in `EngineAnswers.swift:113`, its `name` and `inPopover` in
`PopoverContent.swift:150-163`; `ServiceState` in `Status.swift:70`; `Destination` in `PopoverStop.swift:2`;
`FolderChooser` in `SettingsContent.swift:58`; `NoticeCenter`, `NoticeSender` and `SpokenNoticeCenter` in
`Notice.swift:77-116`; answers of the engine in `LoadDay.swift`, `HogsDay.swift`, `LoadChoice.swift`,
`Overview.swift` and `HealthSession.swift`. A newcomer who looks for where the views are listed greps `Topic` and
lands in the engine's answers; one who looks for what may act outside finds `Mac.swift`, which only reads.
*After, with D8 to D11:* each file of the two targets lies in one of the folders, and `AGENTS.md` has a line for
each folder with what belongs in it. The types of D11 lie in files of their names. The words with several
meanings are left as they are, for the glossary.

## Facts

- SwiftPM takes every Swift file below a target's folder, at any depth: a folder inside a target needs no line in
  `Package.swift`. `swift format` reads `Sources` and `Tests` at any depth too.
- `package` is an access level of Swift 6: seen by every module of this package and by no other.
- The scan for writes (`OwnFolderTests.swift`, `nothingButTheRecordWrites`) lists `LanternKit`, `LanternLook` and
  `app` and reads each one level deep; its exceptions, and the one file that may open a database, are keyed
  `LanternKit/<file>`. The guard against starting a process (`OnlyThreeToolsTests.swift`) walks `Sources/` at any
  depth and keys a file by its last two path components.
- `LanternKit` imports no AppKit and no SwiftUI; the files of `LanternLook` that hold the tokens, the coordinates
  of the drawings and the looks of a part name neither, so that they can be tested without a Mac. Both hold after
  the moves: D9 gives those files their own folders.
- The tests of the files that move to `LanternTools` are `ReportTests`, `CostReportTests`, `CostScheduleTests`,
  `DiskCheckTests`, `EngineLinesTests`, `PeakRunTests`, `ProcessCostTests`, `LiveCostTests` and
  `LiveProcessCostTests`; those of `LanternOutside` are among `DockTests`, `AppearanceTests`, `OneCopyTests`,
  `NoticeWindowTests` and every test that builds a `LanternApp`.
- On a push to a branch GitHub also runs `make app trial`: the bundle is put together, signed, started and ended.
  That run is the proof that the app still starts after its delegate has moved.
- A push to a branch has GitHub draw every picture into the log of its run; `make pictures-from-log LOG=<log>`
  turns a log into pictures again.
- The Makefile names `Sources/app/Info.plist` and no other path below `Sources/`.

## The order

The conductor cuts the phases; this order must hold, and each phase ends green on GitHub before the next moves
a file.

1. **The pictures before, and the guards:** the branch's first commit is empty, `17: the pictures before`, pushed
   by itself and without `[skip ci]`, so that its run draws the pictures of `main` into its log. Then row 1,
   proven by a test on a folder of its own with a file two levels deep.
2. **`LanternTools`:** row 2. It takes files out of `LanternKit` before the folders are made.
3. **`LanternOutside`:** row 3. It takes files out of `LanternLook` before the folders are made.
4. **The types to their files:** row 5, while the folders are still flat, so that a file is cut once and moved
   once.
5. **The folders:** row 4, `LanternKit` in one commit and `LanternLook` in another, each by `git mv` alone.
6. **The words:** row 6.

## Done when

- GitHub's run on the last commit is green: `make check`, the pictures, and `make app trial`. Its log shows both
  test runs to their end.
- No test is removed or loosened, and none changes but for an `import` (D7) and the guards of row 1. The count of
  tests in the log is that of the first run of the branch, plus the tests of the guards.
- The pictures of the last run, taken from its log, are the same files as those of the first run. Where a file
  differs and the code gives no reason, the reviewer lays the two side by side and finds the same size, words and
  positions.
- Each guard can be given a folder to read. A test gives the scan for writes a folder of its own with a Swift
  file two levels deep that holds a `.write(`, and the guard against starting a process one that holds
  `posix_spawn`: each finds its file and names it by its path from the top. The scan for writes of the real
  sources also reads `LanternOutside`, and counts no fewer files than lie in the targets it reads.
- `Package.swift`: `app` depends on `LanternKit`, `LanternLook` and `LanternOutside`; `pictures` on `LanternKit`,
  `LanternLook` and `LanternPretend`; neither on `LanternTools`, and no library depends on `LanternTools`.
- `make app` fails when the binary of the bundle holds a symbol of `BusyLoop` or of the peak's run, and says so;
  on GitHub's run it passes.
- `Sources/app/main.swift` names no type that begins with `Mac`. No file of `LanternLook` names `NSWorkspace`,
  `NSPasteboard`, `SMAppService`, `UNUserNotificationCenter`, `NSOpenPanel` or `setActivationPolicy`.
- `Sources/LanternKit/` and `Sources/LanternLook/` each hold five Swift files or fewer at their top; every other
  file lies in a folder of D8 or D9. The report gives the table of folder to files, for iteration 18.
- `git log --follow` on a moved file shows its history from before the move.
- `Topic`, `ServiceState`, `Destination`, `FolderChooser` and `NoticeCenter` each lie in the file that D11 names.
- No file of `LanternKit` is `public` for a program alone: what only `LanternTools` uses is `package`.
- `AGENTS.md`, *Where things are*, has a row for `LanternTools` and one for `LanternOutside`, a line for each
  folder of D8 and D9, and no row for a path that is gone. `Package.swift` says of each target what it holds.

## Open

- Whether the linker leaves `BusyLoop` out of the app's binary already today. Either way the check of
  *Done when* stands: after this iteration the app does not link the library that holds it.
- Whether the release build keeps the names of Swift symbols, so that `make app` can look for them. If it strips
  them, the check reads the link map or the list of what the binary was linked from instead; the builder says
  which.
