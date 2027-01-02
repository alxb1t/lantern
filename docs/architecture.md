# Architecture

**Three layers: a library that reads, keeps and decides, a library that draws, and a library that acts outside the
app.** The app is a few lines that put them together. Where each file lies is in [code-map.md](code-map.md), what
happens at run time in [how-it-works.md](how-it-works.md), and what is read for each value in
[readings.md](readings.md). The numbers are in [limits.md](limits.md), and why it is so in
[decisions.md](decisions.md). How to add something is in [extending.md](extending.md), how to test it in
[testing.md](testing.md), and what the app promises in [security.md](security.md).

## Targets

An arrow reads "links". All of it is one Swift package, `Package.swift`, with no code from others; SQLite is the
system's.

```
  app                    pictures                readings disk engine cost peak
   |                      |    |                          |
   v                      |    v                          v
  LanternOutside          |   LanternPretend         LanternTools
   |                      |    |                          |
   v                      v    |                          |
  LanternLook  <----------+    |                          |
   |                           |                          |
   v                           v                          v
  LanternKit  <-------------------------------------------+
```

Left out of the picture: `app`, `pictures`, `LanternOutside` and the programs also link `LanternKit` directly, and `app`
also links `LanternLook`. The tests link what they test and `LanternPretend`: `LanternKitTests` has `LanternKit` and
`LanternTools`, `LanternLookTests` has `LanternKit`, `LanternLook` and `LanternOutside`.

| target | what belongs in it | what must not |
|---|---|---|
| `LanternKit` | what is read from the Mac, what is kept of it, the rules, the engine, what each screen says, and the interfaces for what acts outside | anything that imports AppKit or SwiftUI; what only a program runs |
| `LanternLook` | tokens, drawings, parts of a view, views, the window, the menu bar icon and its popover | what a screen says, which is `LanternKit`'s; what acts outside, but for the popover's watch for a click in another app |
| `LanternOutside` | the real forms of what acts outside: Finder, the clipboard, System Settings, the login item, notifications, the Dock, the folder panel, the appearance, announcements, app activities, the port of the one copy, and the app's delegate | what only draws |
| `app` | the start: which folder, which copy, which parts | logic; a type of `LanternOutside` named `Mac…` |
| `LanternTools` | the bodies of the command line programs | anything the app runs; no library links it |
| `LanternPretend` | the pretend Mac and the states of the pictures | anything the app links |
| the programs | their own start | a body that `LanternTools` can hold |

Within `LanternLook`, `Sources/LanternLook/Tokens/` and `Sources/LanternLook/Drawings/` import no SwiftUI and no
AppKit, so that they compile and are tested without macOS.

## Seams

| seam | one side | other side | where |
|---|---|---|---|
| a reader behind its interface, `Reader` | whoever needs a value | the real reader, or a pretend one | `Sources/LanternKit/Mac/Reading.swift` |
| `Mac`, all readers in one value | the engine and the programs | `Mac.real`, or the pretend Mac of `Sources/LanternPretend/` | `Sources/LanternKit/Mac/Mac.swift` |
| `EngineTime`, the clock | the engine | `SystemTime`, or `PretendTime` | `Sources/LanternKit/Engine/EngineTime.swift` |
| `Engine` and what a screen asks it | the sessions of the screens | an actor that answers, and a stream of `Engine.Change` | `Sources/LanternKit/Engine/Engine.swift` |
| `Outside`, all that acts outside in one value | the screens and the engine's notices | the real parts of `LanternOutside`, or pretend ones | `Sources/LanternKit/Outside/Outside.swift` |
| `ToolRunner` | the readers that need a system tool | `SystemToolRunner`, the one place that starts a process | `Sources/LanternKit/Mac/SystemTool.swift` |
| `Record` | the engine, which alone has it | one SQLite file in the data folder | `Sources/LanternKit/Record/Record.swift` |

A caller of `SystemToolRunner` chooses a case of `SystemTool`, a closed set of questions, never a program or its
arguments.

## Who runs where

| who | where it runs | so that |
|---|---|---|
| `Engine` | its own actor: every round and every question of a screen | its state and the record are touched by one at a time |
| the app's delegate, the window, the popover, the sessions, `Notifier` | the main actor | AppKit and SwiftUI are used from one place |
| a reading | a queue of its reader's own, in `Asker` | one that hangs holds up no other, and is not asked again until it answers |
| a scan of the disk | a thread of its own at the lowest priority, `ScanRun` and `ScanThread` | a long walk takes nothing from the round |
| a system tool | the queue of the reading that asked; the runner blocks it until the tool ends or its time is up | the engine's actor waits for no tool |

## Invariants

The structural rules of `AGENTS.md`. "no test" means that nothing in `make check` holds the rule by itself.

| rule | shown by |
|---|---|
| the app writes in its data folder and nowhere else | `nothingButTheRecordWrites`, `theEngineWritesInItsOwnFolderAlone`, `theRealWalkOfAScanChangesNothingOutsideItsOwnFolder` |
| the app opens no network connection | `nothingOpensAConnection` |
| the app has no control that quits, stops, deletes or cleans | `nothingEndsAnotherProgram`, `nothingButTheRecordWrites`, `eachToolIsRunWithFixedArguments` |
| `NSWorkspace`, `NSPasteboard`, `SMAppService`, `UNUserNotificationCenter`, `NSOpenPanel` and `setActivationPolicy` are named in `LanternOutside` alone; `pictures` also keeps itself out of the Dock. The watch for a click in another app lies in `Sources/LanternLook/MenuBar/IconPopover.swift` | `whatActsOutsideIsNamedInItsLibraryAlone`, `theStartOfTheAppNamesNoTypeOfTheMac` |
| what acts outside changes no file of the user's; each call of Finder, the clipboard and the login items is known by its file | `nothingButTheRunnerStartsAProcess`, `nothingButTheRecordWrites` |
| one place starts a process, and `make peak` its own loops | `nothingButTheRunnerStartsAProcess` |
| the tools are three, each by its full path with fixed arguments and without a shell | `theThreeToolsAreAClosedSet`, `eachToolIsRunWithFixedArguments`, `aToolGetsItsArgumentsAsTheyAreWithoutAShell` |
| the app links no code that only a program runs, and no library depends on `LanternTools` | `theAppAndThePicturesLinkWhatIsTheirsAlone`, `aProgramWithCodeOfTheToolsIsRedAndNamed`, `Makefile` |
| `LanternKit` imports no AppKit and no SwiftUI | `whatHasNoLooksImportsNoAppKitAndNoSwiftUI` |
| `Tokens/` and `Drawings/` import no SwiftUI and no AppKit | `whatHasNoLooksImportsNoAppKitAndNoSwiftUI` |
| every reading is behind an interface, and a test that reads the real Mac has `Live` in its name | no test |
| the released app ignores the variables of the trials | `theReleasedAppIgnoresTheVariablesOfTheTrials` |
| a trial's bundle needs a folder of its own | `aTrialWithoutAFolderOfItsOwnIsRefused` |
| a folder named for it that holds somebody else's files is refused | `aFolderWithSomebodyElsesFilesIsRefused` |
| the app is signed ad hoc, with the hardened runtime and no entitlement | `theAppIsSignedWithTheHardenedRuntimeAndNoEntitlement` |
| one package, no code from others, built for macOS 26 and later and tried on macOS 27 alone | `Package.swift` |

The tests that read the sources look for the usual names of a thing. They are nets against a slip, not proof against
somebody who hides a call.

## Known costs

What the reviews found of the structure and later iterations left. Each is named by its finding or its plan.

| id | cost | where it shows |
|---|---|---|
| R5-7 | a setting tells no change of its own: a view that must follow one needs a new case of `Engine.Change`. Only the code folders tell one, as `.scan` | `Sources/LanternKit/Record/Settings.swift` |
| R5-10 | the engine is one actor and every question runs on it, on the one connection to the record | `Sources/LanternKit/Engine/Engine.swift` |
| R5-5 | the files of a value of the health in `Rules/` also hold its words, which extend `HealthWords` of `Screens/` | `Sources/LanternKit/Rules/HealthBattery.swift` |
| R5-11 | `ServiceState`, a state, lies with the services in `Mac/` and not in `Rules/` | `Sources/LanternKit/Mac/Services.swift` |
| plan 17, D11 | words that mean several things: `stretch`, `errand`, `Mac`, `Look`, `Topic` beside "view", `Minute` for a row that is five minutes on battery | the names in the code |
| plan 15, D9 | a time of day is written in two forms: the terminal's, and that of the screens | `Sources/LanternKit/Engine/EngineCost.swift`, `Sources/LanternKit/Screens/ClockStyle.swift` |
| R5-9 | what only the tools need of `LanternKit` is `package`, which no test holds | `Package.swift` |
