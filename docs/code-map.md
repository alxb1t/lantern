# Code map

**Where a thing lies, and what the names say.** Looking for one thing: [I look for](#i-look-for). The parts and what may
depend on what are in [architecture.md](architecture.md); what happens at run time is in
[how-it-works.md](how-it-works.md).

## Folders

The folders of the libraries are layers. A file that fits none of a library's folders lies at its top.

| folder | what lies there |
|---|---|
| `Sources/` | the code of the app and of the programs, a folder for each target |
| `Sources/LanternKit/` | all that has no looks. At the top: the app's name, how a start stands to the user, the lock of the one copy, what a running copy says to a second, and how the app ends |
| `Sources/LanternKit/Engine/` | the engine, which answers what a screen asks, its schedule, and what it keeps between two rounds |
| `Sources/LanternKit/Mac/` | a reader for each value, and what a reader reads through: `Mac`, which holds them, the one runner of the three tools, the walk through folders and the thread of a scan. A new value to read goes here |
| `Sources/LanternKit/Outside/` | the interfaces for what acts outside the app, `Outside`, which holds them in one value, and what a notification says and when it is sent |
| `Sources/LanternKit/Record/` | the record and its database, the data folder, the settings and the window's place |
| `Sources/LanternKit/Rules/` | the limits, the states, and what is worked out of readings with no clock and no file |
| `Sources/LanternKit/Screens/` | the sessions, contents and words of the four views, the popover, the icon and the settings: what a screen says |
| `Sources/LanternLook/` | what is seen. Every file of it lies in one of the folders below |
| `Sources/LanternLook/Drawings/` | the coordinates of the drawings and the looks of a part; no SwiftUI and no AppKit |
| `Sources/LanternLook/MenuBar/` | the icon in the menu bar and its popover |
| `Sources/LanternLook/Parts/` | what a view is built from: `ListRow`, the controls of `Controls.swift`, the panel, `StateMark`, the charts, the lantern sign |
| `Sources/LanternLook/Tokens/` | the colours, lengths, type and motion of the design; no SwiftUI and no AppKit |
| `Sources/LanternLook/Views/` | the views: Load, Hogs with its services, Disk and Health, each built from the parts |
| `Sources/LanternLook/Window/` | the window, its sidebar, its model, the settings sheet and the menu of the app. What a view puts into the window goes into `ViewContent.swift` |
| `Sources/LanternOutside/` | what acts outside the app, but for the popover's watch for a click in another app: the real forms of the interfaces of `Outside`, the port of the one copy and the app's delegate. A new thing that acts outside goes here, and `RealOutside.swift` puts the parts into one `Outside` |
| `Sources/LanternPretend/` | the pretend Mac, as a test fills it, and the states that a picture shows |
| `Sources/LanternTools/` | the bodies of the command line programs. What only a program runs goes here: the app never links it, and no library does |
| `Sources/app/` | the start of the app, and its `Info.plist` |
| `Sources/cost/` | the start of `make cost` and `make cost-app` |
| `Sources/disk/` | the start of `make disk` |
| `Sources/engine/` | `make engine`: starts the engine and prints its lines |
| `Sources/peak/` | the start of `make peak`, and the busy loops |
| `Sources/pictures/` | `make pictures`: draws each screen from the pretend Mac |
| `Sources/readings/` | the start of `make readings` |
| `Tests/` | the two test targets, each flat: a test is found by the name of what it tests |
| `Tests/LanternKitTests/` | the tests of `LanternKit` and `LanternTools`, and of the repo itself |
| `Tests/LanternLookTests/` | the tests of `LanternLook` and `LanternOutside`, among them those that show a window |

Outside `Sources/` and `Tests/`: `design/` is the design, `docs/` what you read here, `.factory/` the brief and the plan
of each iteration, `.claude/skills/` how an iteration is built, `.github/workflows/check.yml` the run on GitHub.

## Targets

Each is declared in `Package.swift`. What may depend on what is in [architecture.md](architecture.md#targets).

| target | kind | what it is |
|---|---|---|
| `LanternKit` | library | readings, record, rules, engine and what each screen says |
| `LanternTools` | library | the bodies of the command line programs |
| `LanternLook` | library | tokens, drawings, parts, views, window, menu bar |
| `LanternOutside` | library | what acts outside the app |
| `LanternPretend` | library | the pretend Mac, for tests and pictures |
| `app` | program | Lantern itself |
| `readings` | program | prints each value of this Mac |
| `disk` | program | scans the known places and sets the sizes against `du` |
| `engine` | program | runs the engine without a screen |
| `cost` | program | measures what the engine or the app costs |
| `peak` | program | makes a real peak with busy loops |
| `pictures` | program | draws the screens into files |
| `LanternKitTests` | tests | of `LanternKit` and `LanternTools` |
| `LanternLookTests` | tests | of `LanternLook` and `LanternOutside` |

## Make targets

`make check` is the answer to "is it done". It runs the four steps below it in this order, and stops at the first red
one.

| command | what it does |
|---|---|
| `make check` | all the checks |
| `make toolchain` | says when another Xcode is in use than that of `.xcode-version` |
| `make format` | the format and the lint rules; changes nothing |
| `make build` | builds everything, the tests too, with warnings as errors |
| `make tests` | all tests but the window tests, and then the window tests, which run where `CI` is set |
| `make check-screen` | the window tests on the Mac you type on: windows open and take the keyboard |
| `make app` | puts `Lantern.app` together in `.build/`, writes the commit into it and signs it for this Mac; red when the program holds code of `LanternTools` |
| `make version` | prints the version of the `Info.plist` |
| `make dmg` | makes `.build/Lantern-<version>.dmg`, the disk image of a release, from the bundle |
| `make uninstall` | takes Lantern off this Mac: the app in Applications, its data folder and its preferences; it stops while Lantern runs. The user's to run, never a session's |
| `make trial` | starts a trial's bundle for a few seconds, with a name and a folder of its own and no window to see, and removes the bundle |
| `make readings` | prints every value of this Mac, with how it was read and how long that took |
| `make disk` | scans the places that macOS does not guard and sets them against `du`; red above 5%, and when a place was not allowed |
| `make engine` | runs the engine by itself, with a record in `.build/engine/`; Ctrl-C ends it |
| `make cost` | what the engine costs in 20 minutes, red above the limit; `MINUTES=2` for a trial |
| `make cost-app` | the same for the finished app; `WINDOW=1` with its window open |
| `make peak` | a real peak, printed with its processes; never a part of `make check` |
| `make frame` | draws a frame of the design as a picture: `NAME=load-now.dark` |
| `make pictures` | draws each screen into `.build/pictures/`, under the name of its frame; no window |
| `make readme-pictures` | takes a screenshot of each screen of the README, in the app's window on the screen with the sample data, into `docs/pictures/` |
| `make pictures-in-log` | the pictures as text in the output, for a run on GitHub |
| `make pictures-from-log` | turns such a log back into pictures: `LOG=job.log` |

## Names

| a name | is | such as |
|---|---|---|
| `…Content` | what a screen says at one moment, with none of how it looks | `LoadContent`, `PopoverContent` |
| `…Session` | what lives as long as the app for one view or sheet: it follows the engine and says a new content | `DiskSession`, `SettingsSession` |
| `…Scene` | a state of a screen with the figures of its frame, in the pretend Mac | `LoadScene`, `SettingsScene` |
| `Record…` | the record, and one file of its questions for each kind of row | `Record`, `RecordHealth` |
| `Engine…` | the engine, and one file of what it does or answers for each subject | `Engine`, `EngineScan` |
| `Pretend…` | the pretend form of an interface or of the Mac | `PretendTime`, `PretendReader` |
| `Mac…` | the real form, in `LanternOutside`, of an interface that acts on macOS; `MacScrollBars`, which only reads, lies in `LanternLook` | `MacDock`, `MacLoginItems` |
| `…Look` | how a part looks: its colours and lengths | `RowLook`, `SettingsLook` |
| `…Drawing` | the coordinates of one drawing of the design | `SignDrawing`, `TrendDrawing` |
| `…Reader` | what reads one value or one thing from the Mac | `CrashReportReader`, `LaunchctlServiceReader` |
| `Health…` in `Rules/` | one value of the health: its state, name and words | `Sources/LanternKit/Rules/HealthBattery.swift` |

`SignLook` and `IconLook`, in `Sources/LanternKit/Screens/`, are an exception: they say which look is wanted, not how it
is drawn. A view on screen is a `Topic` in the code.

## I look for

| I look for … | ▶ file |
|---|---|
| a limit or a threshold | `Sources/LanternKit/Rules/Limits.swift` |
| what is read of the Mac, all in one place | `Sources/LanternKit/Mac/Mac.swift` |
| the three system tools and their arguments | `Sources/LanternKit/Mac/SystemTool.swift` |
| the one place that starts a process | `Sources/LanternKit/Mac/SystemToolRunner.swift` |
| the round of the engine: a tick | `Sources/LanternKit/Engine/Engine.swift` |
| how often each thing is read | `Sources/LanternKit/Engine/Schedule.swift` |
| when the engine reads less often | `Sources/LanternKit/Engine/Thrift.swift` |
| what the engine tells a screen | `Sources/LanternKit/Engine/EngineAnswers.swift` |
| a reader that hangs | `Sources/LanternKit/Engine/Asker.swift` |
| when a notification is sent | `Sources/LanternKit/Engine/EngineNotices.swift` |
| what a notification says | `Sources/LanternKit/Outside/NoticeWords.swift` |
| the tables of the record and when rows go | `Sources/LanternKit/Record/Record.swift` |
| where the data folder is | `Sources/LanternKit/Record/DataFolder.swift` |
| the settings and their file | `Sources/LanternKit/Record/Settings.swift` |
| the login item | `Sources/LanternKit/Outside/StartAtLogin.swift` |
| the daily scan and `Rescan` | `Sources/LanternKit/Engine/EngineScan.swift` |
| the walk through folders | `Sources/LanternKit/Mac/FolderWalk.swift` |
| the known places of Disk | `Sources/LanternKit/Rules/KnownPlaces.swift` |
| who installed a service | `Sources/LanternKit/Rules/ServiceOwner.swift` |
| the state of a service | `Sources/LanternKit/Mac/Services.swift` |
| a crash loop | `Sources/LanternKit/Rules/KnownServices.swift` |
| the state of each value of the health: *ok*, *watch*, *warn* | `Sources/LanternKit/Rules/Health.swift` |
| the start of the app | `Sources/app/main.swift` |
| the delegate: quit, a second start, a clicked notification | `Sources/LanternOutside/LanternApp.swift` |
| the one copy that runs | `Sources/LanternOutside/OneCopy.swift` |
| the icon in the menu bar | `Sources/LanternLook/MenuBar/StatusIcon.swift` |
| the popover | `Sources/LanternLook/MenuBar/IconPopover.swift` |
| the window and when it follows the engine | `Sources/LanternLook/Window/LanternWindow.swift` |
| what stands in the window under the header | `Sources/LanternLook/Window/ViewContent.swift` |
| the settings sheet | `Sources/LanternLook/Window/SettingsView.swift` |
| the colours of the design | `Sources/LanternLook/Tokens/ColourTokens.swift` |
| a row of a list | `Sources/LanternLook/Parts/ListRow.swift` |
| the pretend Mac | `Sources/LanternPretend/PretendMac.swift` |
| the tests that keep these documents true | `Tests/LanternKitTests/DocumentsTests.swift` |
