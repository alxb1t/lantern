# Iteration 16 — One place for each thing · settled 2026-12-31

**Whoever adds a value of the health, a view, a setting, a notification or a thing that acts outside the app
finds one place for it, and the compiler names the rest. Nothing that a user sees changes.**

- **Where:** a cloud session; GitHub's run on each push is the check (`AGENTS.md`, *In a cloud session*).
  **Needs on `main`:** 0 to 7 and 9 to 15. **After it:** 17, which moves the files into their folders and
  targets: this iteration moves no file to another folder.
- **From:** the review of 2026-12-31, six findings on the architecture: R5-5, R5-6, R5-7, R5-8, R5-10, R5-13.
  The review traced what a newcomer must touch for four additions; each trace is written out below, as the code
  stood at `7715bde`.
- **Design:** none. No frame, no token and no word of `docs/design/SPEC.md` changes.
- **D1 is settled:** no change `.settings` is added in this version.

## What is made

| | what | why | closes |
|---|---|---|---|
| 1 | what is said of one value of the health stands in one file for that value: its state, its name, its words in the row and in the popover, its warning. The switches over the values stay, each case a call into that file | a new value was 13 files of the library, and its words lived in three | R5-5 |
| 2 | the engine's stored state is grouped as the notices and the scan already are; a question for the peaks of a stretch reads the rows of that stretch; the record's questions stand in the record's files; the engine names no content of a screen | 44 stored properties in one actor, and a question that read every overloaded row of 30 days | R5-10 |
| 3 | the notices under way are kept by their kind, so that ending and waiting are loops; whether a notice is wanted is asked in one place | a third kind left out of two lists by name would be neither cancelled nor waited for | R5-8 |
| 4 | a setting is named once where it is kept; the height of the sheet is counted from the rows that the sheet draws | each setting was kept in four places by hand, and the sheet's height counted its rows by a literal | R5-7 |
| 5 | what acts outside the app is one value beside `Mac`, handed whole from the start of the app to who needs it | eleven parameters at the top, and `say` threaded through eight types | R5-13 |
| 6 | the four views are followed, forgotten and closed in a loop over the views; a content is kept once; the popover's count has words for any number | a fifth view meant six edits by name in the window, and one left out showed old figures beside a new time | R5-6 |

## Decisions

| | decision | by |
|---|---|---|
| D1 | **no change `.settings` is added to what the engine tells.** R5-7 asks for one, for the sessions to follow after any change of a setting. No setting of this version changes what a view shows but the code folders, and those tell `.scan` already. R9-8 of the same review counts a change that no session reads, `.givesWay`, as a cost: each session lists it among those it ignores. The two findings pull apart here. The case is added with the first setting that a view must follow, and the document on the architecture that iteration 18 writes says so | agent; told to the operator, 2026-12-31 |
| D2 | no new abstraction for the health: no protocol of a value, no table of closures. A file per value holds extensions; the exhaustive switches stay as the place where the compiler names a new case. Where a test with `==` picks values out (`Engine.mayAsk`, which asks the battery and the SSD once a day), it becomes a property of the value with a switch | agent |
| D3 | the line that `make engine` prints for a value stays with the terminal's lines (`EngineLines.swift`), and takes the words of the row where the two say the same. Iteration 17 moves that file out of the app's library | agent |
| D4 | the engine stays one actor, and every question still runs on it. A second connection to the record for reading is not made: the review calls it the next step "if history questions grow" | agent |
| D5 | the value for the outside is `Outside`, in `LanternKit` beside `Mac`: the file actions, the notices, the login items, the folder chooser, the appearance, the Dock, and `say`. It is built in `Sources/app/main.swift`, once for the app and once for a start that stands apart; a pretend one is built in `LanternPretend`. The Dock is always said: a start that left it out would never show the icon | agent |
| D6 | `Mac.init` keeps its parameters: it is called in two places, `Mac.real` and `Mac.pretend`. `clock:` stays a parameter of the four sessions: it is how a test gives them a time zone | agent |
| D7 | the four sessions get one protocol of two functions, `follow()` and `leave()`; the window keeps them by `Topic`. `WindowModel` is made with the window, with an empty content, so the window keeps no copy of a content beside it. What a test read from the window's copy, it reads from the model | agent |
| D8 | the settings file stays as it is on disk: the same names, the same values, an entry that this Lantern does not know is kept, and one with a value it does not know reads as the default (plan 07, D3; plan 09, D4). A file written by `main` before this iteration and one written after are the same bytes for the same settings | agent |
| D9 | whether a notice is wanted is asked by `Notifier` alone, when the tests of the switch stay green as they are. Where the rule of the overload needs the answer earlier, so that an overload nobody wanted is not counted as told, the question stays there too, and the report says why | agent |
| D10 | a test changes only where it builds what this iteration builds otherwise: a `LanternApp`, a `LanternWindow`, a `SettingsSession`, a `WindowModel`. What it expects stays | agent |
| D11 | a finding that an earlier iteration has already mended, or whose code is gone from `main`, is dropped; the report says which and why. Lines and names below are those of `7715bde`: the conductor goes by what `main` says | agent |

## The findings

Each as the review found it, then what holds after.

**R5-5, a new value of the health.** `HealthValue` (`Health.swift:63-68`) is switched over at every stage. Files
that must change for a sixth row: a new file for the value and its reader; `Mac.swift` in four places;
`Health.swift` (the case, the field and init of `Health`, `status(of:)`); `Status.swift`; `HealthAskers.swift`
(`HealthAnswer`, an `Asker`, `ask(for:)` at 46-61); `DailyHealth.swift:38-62`; `RecordHealth.swift:84-98`;
`HealthWords.swift` (name 41-52, `words(of:)` 56-65, a `Words.init`); `HealthTrend.swift:75`;
`PopoverContent.swift:189-200`; `EngineLines.swift:83-115`; `HealthReport.swift:25-41`; `Report.swift:25-52`. If
it can warn: `Notice.swift:27`, `NoticeRule.swift:158-166`, `NoticeWords.swift:21-45`. The words of one value
are written three times, for the row, the popover and the line of `make engine`. The pairing of heat with degrees
and of memory with pressure is written twice (`HealthAskers.swift:50-57`, `HealthReport.swift:27-39`). The
compiler names the exhaustive switches; it does not name `Engine.mayAsk` (`Engine.swift:377-380`), a test with
`==`, nor `HealthReport.healthNow`, whose `Health` init has defaults.
*After:* six files, one for each case of `HealthValue`, each with what is said of that value: its state, its
name, the words of its row, the words of the popover, and its warning with the notice's words where it has one.
`HealthWords.swift`, `PopoverContent.swift`, `Health.status(of:)`, `NoticeRule.swift` and `NoticeWords.swift`
keep their switch, and each case is one call. `mayAsk` asks a property of the value. Where `HealthReport.swift`
is still there (plan 15, D2), `healthNow` uses the pairing of `HealthAskers`; the pairing is written once.
`.disk`, which is a value and no row of Health, keeps `inView` and its comment.

**R5-10, the engine.** `Engine.swift` declares 44 stored properties (lines 7-69) for nine jobs, and is extended in
13 more files, so `record`, `time`, `notices` and `scanState` are internal and any file of the library reaches
them: `HealthSession.swift:19-25` holds a query on `record.database`. `peaks(in:)` calls
`record.overloadedMinutes(until: now)` with no lower bound (`EngineHistory.swift:33-37`, `Record.swift:260-266`)
and filters afterwards, so every row with an overload of the 30 days kept is read each time. The engine calls
upward: `EngineScan.swift:38` asks `DiskContent.order`, `NoticeWords.swift:9` asks `DayChart.words`.
*After:* two structs hold what belongs together, as `NoticeState` and `ScanState` do: one for the services
(`knownServices`, `areServicesRead`, `areServicesAsked`, `unwritten`, `unwrittenTallies`) and one for the load
(`lastLoad`, `levelRun`, `dataEnds`, `heaviest`, `stretch`, `meter`). `overloadedMinutes` takes the start of the
stretch that is asked for, less `Limits.peakIsOver`, and a peak that began before the stretch is still whole.
`healthBegan` stands in `RecordHealth.swift`. The order of the places and the words of a load are where the
engine and the content both reach them, in no content's file. If iteration 12 gave `overloadedMinutes` its bound
(R3-5 of the same review), that part is dropped.

**R5-8, a new notification.** A new warning of the health is three files. A new kind must touch `Notice.Kind` and
`NoticeTarget`; a task of its own in `NoticeState` and in `cancel()` (`NoticeRule.swift:20-36`);
`Engine.settle()`, which awaits `notices.overload` and `notices.health` by name (`Engine.swift:138-139`), while
the errands beside it are a dictionary (`Engine.swift:58`); a call site in the round; `Notifier.isWanted`; and
`LanternWindow.open(clicked:)`. The last two are exhaustive switches. A task left out of `cancel()` and
`settle()` is, on quit, neither cancelled nor waited for while macOS may still be asking the user. The switch of
the overload is asked at `NoticeRule.swift:75` and at `Notifier.swift:26`, that of the health at
`Notifier.swift:27` only.
*After:* `NoticeState` keeps its tasks by kind in one dictionary; `cancel()` and `settle()` loop over it. D9 for
the question.

**R5-7, a new setting.** `Settings.swift` keeps each setting in four places by hand: the property (7-14), `Name`
(31-37), `write` (64-68), `init` (84-90). One left out of `write` works until quit and is gone at the next start.
`SettingsLook.swift:41` is `let rows = 4 * row + 2 * hairline`, while `SettingsView` lays its rows by hand
(`SettingsView.swift:129-142`) and is given its height by `SettingsLook`: a fifth row without that line is 38
points too low. `SettingsStore` has no listeners.
*After:* a setting is named in `Settings.swift` where it is declared with its default and at most once more,
where it is read from the file; writing names none. One list of the sheet's rows, with their hairlines, stands
in a file that names no SwiftUI: `SettingsLook` counts its height from it, and `SettingsView` draws from it. D1
for the listeners, D8 for the file.

**R5-13, what comes from outside.** `LanternApp.init` takes 11 parameters (`LanternApp.swift:29-34`),
`LanternWindow.init` 7 and a `SettingsSources` of 5 (`LanternWindow.swift:5-11`, `100-104`),
`SettingsSession.init` 8 (`SettingsSession.swift:28-33`), `WindowModel.init` 9, seven of them closures
(`WindowModel.swift:39-46`). `say` passes through `main.swift`, `LanternApp`, `LanternWindow`, `SettingsSession`,
`WindowMemory`, `MacDock`, `MacNoticeCenter` and `AppEngine.run`. One more thing from outside is a protocol, its
real form, `main.swift`, three initialisers, a pretend form, and every test that builds an app or a window.
*After, with D5:* `LanternApp.init` takes the engine, the data folder, the outside, whether the window is unseen
and the one copy; `LanternWindow.init` and `SettingsSession.init` take the outside whole in place of its parts.
`SettingsSources` is gone or is built from the outside in one place. `say` is a parameter of no initialiser but
where the outside is built. The closures of `WindowModel` are one value.

**R5-6, a fifth view.** `LanternWindow.swift` names the four views at six sites: a copy of each content beside a
lazy session (34-69), `isFollowingX` (116-119), `followView` (234-239), four `forgetX` (258-281), `make`
(302-310) and `windowWillClose` (372-375). Each content lives twice (`self?.loadContent = $0;
self?.model?.load = $0`), four times over. The close is what clears the chosen view, so a fifth left out there
keeps its content with no word from the compiler. `turnOver` is the same code in `DiskSession.swift:137-140` and
`HealthSession.swift:92-95`; `run`, `errands` and `settled` in `DiskSession.swift:157-164` and
`SettingsSession.swift:145-152`. `["No", "One", "Two", "Three", "Four"][count]` (`PopoverContent.swift:55-57`)
is out of range at five. `Sidebar.swift:5` says "with room for a fifth"; the code has none.
*After, with D7:* following, forgetting and the close are loops over `Topic.allCases`; forgetting a view is one
function that takes the view. The model holds each content once. `turnOver` is written once, and so are the
errands of a session. `inWords` gives the number in figures where it has no word, as `DayChart.sentence` does:
a test asks it for five. Iteration 12 has worked on the window (what it keeps after it is closed): the shape is
taken from `main`.

## Facts

- The cut between the targets holds and stays: `LanternKit` imports no AppKit and no SwiftUI, and `LanternLook`
  never calls the engine but through `AppEngine` and the sessions.
- State flows one way: the engine tells a change without the new value, a session asks for a snapshot, a content
  that is told only when it differs, a model, the view. This iteration keeps that flow.
- `Reader<Value>` has one method and `Mac` is built in two places; `Outside` follows that shape.
- The settings file keeps what it does not know (plan 07, D3), and an unknown value of `appearance` reads as
  `auto` (plan 09, D4). `SettingsLookTests` pin the figures of the sheet: 38 for a row, 39 with its hairline.
- The errands beside the round are a dictionary already (`beside: [Errand: Task]`); the notices follow it.
- `LanternApp` is built four times in `Sources/` and `Tests/`, `LanternWindow` four times.
- The window tests run on GitHub only, where `CI` is set: a change to `LanternWindow` is proven there.
- A push to a branch has GitHub draw every picture into the log of its run; `make pictures-from-log LOG=<log>`
  turns a log into pictures again.

## The order

The conductor cuts the phases; this order goes from the library outward, and each ends green.

1. **The pictures before.** The branch's first commit is empty, `16: the pictures before`, pushed by itself and
   without `[skip ci]`: its run draws the pictures of `main` into its log.
2. **The health, a file for each value:** row 1.
3. **The engine's state and the notices:** rows 2 and 3.
4. **The settings:** row 4.
5. **The outside as one value:** row 5. It changes how the tests build an app and a window, once.
6. **The views in a loop:** row 6, last: it stands on the outside of row 5, and it is the one that GitHub's
   window tests prove.

## Done when

- GitHub's run on the last commit is green, and its log shows both test runs to their end.
- No test is loosened or removed. A test differs from `main` only as D10 allows; the count of tests in the log is
  that of the first run of the branch, plus the test of `inWords` and any other that this plan adds.
- The pictures of the last run, taken from its log, are the same files as those of the first run. Where a file
  differs and the code gives no reason, the reviewer lays the two side by side and finds the same size, words and
  positions.
- Each case of `HealthValue` has one file with its state, name, row words, popover words and warning. The
  reviewer lists every other place of `Sources/` that names a case of it: each is a switch with every case and
  no `default`, so that the compiler names it for a seventh. `mayAsk` is on the list, which is in the report.
- `Engine.swift` declares 35 stored properties or fewer. `peaks(in:)` asks the record for the rows of its stretch
  and no others: a test with an overload before the stretch and one inside proves that both the bound and a peak
  that began earlier hold.
- No file whose name begins with `Engine`, and no file of the notices, names a type whose name ends in `Content`,
  nor `DayChart`. `extension Record` stands in no file but those whose name begins with `Record`.
- `NoticeState.cancel()` and `Engine.settle()` name no kind of notice.
- `Settings.swift` names each setting twice at the most. A settings file written before this iteration is read
  with every value, and written back as the same bytes when nothing changed: a test holds a file of `main`
  against it.
- `SettingsLook.swift` holds no count of rows as a number, and `SettingsView` draws the rows of the same list.
- `LanternApp.init`, `LanternWindow.init` and `SettingsSession.init` each take five parameters or fewer, and none
  takes `say`.
- `LanternWindow.swift` names `loadSession`, `hogsSession`, `diskSession` and `healthSession` only where each is
  made; `windowWillClose` and `followView` name none of them.
- `PopoverContent`'s count says `5` for five, and `Five` is not asked for.

## Open

- Whether `Settings` can be `Codable` as it stands and still keep what it does not know and forgive a value it
  does not know. If not, D8 wins over the shape: the file on disk stays, and the setting is named twice.
