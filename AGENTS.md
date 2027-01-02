# AGENTS.md

Lantern is one person's steward for their Mac: a macOS menu bar app, always on and light on the battery, that reads
the machine and shows its load, its resource hogs, its disk and its health. This version only reads and shows.
"The operator" is that person: the owner and only user.

## Where things are

| | |
|---|---|
| `.factory/brief.md` | the version being built: what is made and why, what it does not do, the order of the iterations, "done when". Read it before a plan |
| `.factory/iterations/` | the plan of each iteration: what is made, the decisions, "done when" |
| `docs/design/` | the design; `README.md` there says how to read it and names every frame. `SPEC.md` is its source of truth; its section 14 lists what the design left open and what is untested |
| `docs/sources.md` | where each value on screen is read from, and whether code has read it yet |
| `docs/probes/` | four small programs that read the real Mac as the app will; `docs/sources.md` holds what they gave. Evidence to start from, outside the package: `make check` does not build them |
| `docs/look.md` | the answers to the design's four tests of the look, and what only a real screen shows |
| `docs/mac-pass.md` | every proof that needs the operator's Mac and was not run where the code was written, each with its command and, once run, its result |
| `docs/release.md` | the steps of a release, in order; the tag and the release are made on the operator's MacBook alone |
| `CHANGELOG.md`, `LICENSE` | what each version does, its number that of `Sources/app/Info.plist`; the MIT licence |
| `Sources/LanternKit/` | all that has no looks: what is read from the Mac, what is kept of it, the rules, and what each screen says. It imports no AppKit and no SwiftUI. A file lies in the folder of its layer; at the top only what fits none: the app's name, how a start stands to the user, the lock of the one copy, what a running copy says to a second, and how the app ends |
| `Sources/LanternKit/Mac/` | a reader for each value, and what a reader reads through: `Mac`, which holds them, the one runner of the three tools, the walk through folders and the thread of a scan. A new value to read goes here |
| `Sources/LanternKit/Record/` | the record and its database, and the two files beside it: the settings and the window's place |
| `Sources/LanternKit/Rules/` | the limits, the states, and what is worked out of readings with no clock and no file |
| `Sources/LanternKit/Engine/` | the engine, which answers what a screen asks, its schedule, and what it keeps between two rounds |
| `Sources/LanternKit/Screens/` | the sessions, the contents and the words of the four views, the popover, the icon and the settings: what a screen says, with none of how it looks |
| `Sources/LanternKit/Outside/` | the interfaces for what acts outside the app, `Outside`, which holds them in one value, and what a notification says and when it is sent. The real forms are in `LanternOutside` |
| `Sources/LanternLook/` | what is seen: the tokens, the drawings, the icon in the menu bar, the screens. Every file of it lies in one of these folders |
| `Sources/LanternLook/Tokens/` | the colours, lengths, type and motion of the design. No SwiftUI and no AppKit, so that Linux tests them |
| `Sources/LanternLook/Drawings/` | the coordinates of the drawings and the looks of a part. No SwiftUI and no AppKit here either |
| `Sources/LanternLook/Parts/` | what a view is built from: `ListRow`, the controls of `Controls.swift`, the panel, `StateMark`, the charts, the lantern sign |
| `Sources/LanternLook/Views/` | the views: Load, Hogs with its services, Disk and Health. A view is built from the parts that are there |
| `Sources/LanternLook/Window/` | the window, its sidebar, its model, the settings sheet and the menu of the app. What a view puts into the window goes into `ViewContent.swift` |
| `Sources/LanternLook/MenuBar/` | the icon in the menu bar and its popover |
| `Sources/LanternOutside/` | all that acts outside the app is here, and a new thing that does goes here: Finder, the clipboard and System Settings (`MacFileActions`), the login item (`MacLoginItems`), notifications (`MacNoticeCenter`), the Dock (`MacDock`), the system's folder panel (`MacFolderChooser`), the appearance (`MacAppAppearance`), announcements (`MacAnnouncer`), what macOS is told the app does (`MacAppActivities`), the port of the one copy (`OneCopy`) and the app's delegate (`LanternApp`); `RealOutside.swift` puts the parts into one `Outside`. `pictures` does not link it |
| `Sources/LanternTools/` | what only a command line program runs: the report of the readings, the check of the disk, what the engine and the app cost, the peak and its loops, the engine's lines, and the one `say`. The app never links it, and no library does: what only a program runs goes here |
| `Sources/app/` | the app itself, small, with its `Info.plist`: `main.swift` puts it together, with the delegate and the real parts of `LanternOutside`. `make app` puts `Lantern.app` together in `.build/`, writes the commit into it, and is red when the program holds code of `LanternTools`; `make version` prints the version of the `Info.plist`, and `make dmg` makes `.build/Lantern-<version>.dmg` of the bundle; `make trial` starts one for a few seconds, under a name and with a folder of its own, and with `LANTERN_UNSEEN` set: its window is not seen, and its bundle is removed |
| `Sources/pictures/` | `make pictures`: each screen drawn into `.build/pictures/`, under the name of its frame. No window appears |
| `Sources/LanternPretend/` | the pretend Mac: the same readers, as a test fills them. The app never links it |
| `Sources/readings/` | `make readings`: every value read from this Mac and printed, with its source and the time it took. No part of the app |
| `Sources/disk/` | `make disk`: the known places that macOS does not guard, scanned at the lowest priority and set against `du -sk`, which the Makefile runs after the scan; red above 5%, and when a place was not allowed. It writes only into `.build/`. No part of the app |
| `Sources/engine/` | `make engine`: the engine by itself, with a line for each minute that it records. The engine and its record are in `LanternKit`; the words of its lines are in `LanternTools` |
| `Sources/peak/` | `make peak`: busy loops, copies of itself, make a real peak, and it is printed with its processes; about 10 minutes. The run and the work of a loop are in `LanternTools`. No part of the app, and never of `make check` |
| `Sources/cost/` | `make cost`: what the engine costs in 20 minutes, red above the limit; `make cost-app`: the same for the finished app, a trial's bundle that runs without a window, read by its number; with `WINDOW=1` with its window open, red above 90 MB of memory; `MINUTES=2` for a trial. The measure and its report are in `LanternTools`. No part of the app |
| `Tests/` | two test targets, flat: `LanternKitTests` for `LanternKit` and `LanternTools`, `LanternLookTests` for `LanternLook` and `LanternOutside` |
| `.claude/skills/` | the harness: `/build <NN>` builds one iteration, `/build-all` builds them all in order, `/cloud-trial` tells what a cloud session can do, `/mac-pass` runs on the MacBook what the cloud could not |

## Rules

- **`make check` is the one answer to "is it done".** A new kind of check is added to it. GitHub runs it too, on a
  Mac that is not the operator's. Its Xcode stands in `.xcode-version`, and `make toolchain`, its first step, says when
  another is in use. Its tests run in two steps: all but the suite `OnScreen`, the window tests, and then that suite.
- **The Makefile holds on any Mac.** A path stands in quotes, for GitHub runs it in a folder with a space; `make` stops
  in a translated shell (`arch -arm64 make …`).
- **Test first.** A test fails for the right reason before the code that makes it pass.
- **The app only reads.** It writes inside its own data folder and nowhere else, opens no network connection, and
  has no control that quits, stops, deletes or cleans. Besides its login item (plan 07, D1, by the operator) and
  its notifications, three buttons are the only things in it that act outside it, and none changes a file. `Show in Finder` opens a Finder window on a file or folder, and `Copy path` puts its path
  on the clipboard: both stand on the detail of a service and on a place in Disk. `Open System Settings` stands on a
  place in Disk that macOS does not let it read, and opens Privacy & Security there. Four more things reach outside
  it and change nothing there. A port under the app's name lets a second start ask the running app to open its window:
  it carries no data. While the popover is open, macOS tells the app of a click in another app; it takes only that
  there was one, not where or on what, so that the popover can close. `Add folder` opens the system's own panel.
  An announcement gives macOS a few words of Lantern's for VoiceOver to say, with no data of the Mac in them. macOS
  keeps for the app, in the app's preferences, the place of the icon in the menu bar and what that panel remembers.
- **A reading comes from the system's own interfaces.** Where they refuse without a password, the app runs one of
  three system tools, read-only: `ps`, `launchctl print`, `system_profiler`. One runner starts them, by full path,
  with fixed arguments and without a shell. Nothing else in `Sources` starts a process, but for `make peak`, no part of
  the app, which starts copies of its own program as busy loops. A test may start one of its own.
- **A test reads a pretend Mac.** Every reading is behind an interface, and a test gives it the values. A test that
  reads the real Mac has `Live` in its name, only reads, and holds for any Mac: it checks the shape of a reading,
  never a figure. Where a reading needs what a virtual Mac, as GitHub's, lacks, the drive or the sensors, the test says
  so and is skipped there. A test that shows a window runs only where `CI` is set: `make check-screen` sets it, and
  windows open and take the keyboard.
- **A session and a test keep to their own.** The data folder is the test's own, given as `LANTERN_FOLDER`, a full path;
  without it `make engine` keeps its record in `.build/engine/`. A folder given so, with files in it and no record of
  Lantern's, is refused. `LANTERN_FOLDER` and `LANTERN_UNSEEN` count only in a program without a bundle and in a bundle
  whose identifier ends in `.trial`: the released app ignores them. A trial's bundle without a folder of its own refuses
  to start. A trial of the app has a bundle identifier of its own, opens its windows where nobody sees them, and stops
  only what it started, by its number. Installing into Applications, registering at login and answering a permission
  prompt of macOS are the operator's to do.
- **One heavy thing at a time.** The operator's Mac has 16 GB: one build or one run of the tests, then the next.
- **What wins:** an iteration's plan, then `docs/design/SPEC.md`, then `tokens.json`, then the HTML frames.
- **`make frame NAME=load-now.dark`** draws a frame of the design as a picture, in `.build/frames/`. Where the design
  names a file in `screenshots/`, this is how to see it: the repo holds the HTML only.
- **The figures and names in the frames are sample data.** The app shows what it reads.
- **The name on screen is `Lantern`.**
- **One Swift package, with no code from others.** SQLite is the system's. The target is macOS 27.
- This repo is public: write nothing about the operator beyond what it needs.

## In a cloud session

A cloud session runs Linux: it has no Swift, no macOS and none of the operator's Mac.

- **GitHub's run on the pushed commit is the check.** `make check` cannot run here. Push the branch, wait for the
  run, and read its log: `gh api "repos/{owner}/{repo}/commits/<sha>/check-runs"`, then
  `gh api "repos/{owner}/{repo}/actions/jobs/<job>/logs"`.
- **A run may wait for a runner.** GitHub cancels a job that found none in 15 minutes: that says nothing about the
  code. Start it again.
- **A proof that names the operator's Mac is not run here.** Build its command, and add its line to
  `docs/mac-pass.md`: the plan and the point of *Done when*, the command, and what it must show.
- `make frame` works here: Chrome is at `/usr/bin/google-chrome`.
- `gh pr` and `gh issue` are refused; `gh api` works. A tag cannot be pushed.
- What is not pushed is lost when the session ends.
