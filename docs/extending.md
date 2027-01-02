# Extending

**Write the test first, see it fail for the right reason, and add what makes it pass.** Then build: the compiler names
most of the places that a new case needs, and the tests name most of the others. Each recipe says what neither names.

| I want to add | recipe |
|---|---|
| something to read from the Mac | [a reading](#a-reading) |
| a figure or a row to Load, Hogs, Disk or Health | [a value in a view](#a-value-in-a-view) |
| a view of the window | [a view](#a-view) |
| something the user can set | [a setting](#a-setting) |
| a notification | [a notice](#a-notice) |
| a threshold, a time or a count that decides something | [a limit](#a-limit) |
| a state of a screen as the design draws it | [a frame](#a-frame) |

Before any of them: where things lie is in [code-map.md](code-map.md), what may depend on what in
[architecture.md](architecture.md), and how to test in [testing.md](testing.md). The app only reads
([security.md](security.md)). What acts outside the app goes behind an interface of `Outside`
(`Sources/LanternKit/Outside/Outside.swift`), with its real form in `Sources/LanternOutside/` and a pretend one in
`Sources/LanternPretend/PretendOutside.swift`.

## A reading

1. Test: `Tests/LanternKitTests/<Name>ReaderTests.swift`. The reader takes its source from outside, as a closure or an
   interface, and the test gives it made-up values (`Tests/LanternKitTests/HeatReaderTests.swift` is a short one).
2. `Sources/LanternKit/Mac/<Name>.swift`: the value, and a `Reader` of it that gives `Reading(value, how:)`, or no
   value when macOS gives none.
3. `Sources/LanternKit/Mac/Mac.swift`: a property, its parameter of `init`, and the real reader in `Mac.real`.
4. `Sources/LanternPretend/PretendMac.swift`: its parameter of `Mac.pretend`, with a made-up value.
5. The engine asks it through an `Asker` (`Sources/LanternKit/Engine/Asker.swift`), never directly: a reading that hangs
   then holds up no other. A reading of the health goes into `Sources/LanternKit/Engine/HealthAskers.swift`; one of each
   round into `Sources/LanternKit/Engine/Engine.swift`, with its interval in `Sources/LanternKit/Engine/Schedule.swift`.
6. `Sources/LanternTools/Report.swift`: its line of `make readings`.
7. A test with `Live` in its name, in `Tests/LanternKitTests/LiveReadingsTests.swift`: it checks the shape, never a
   figure, and says why it is skipped where GitHub's Mac lacks the thing.

- A system tool is a new case of `SystemTool` (`Sources/LanternKit/Mac/SystemTool.swift`). A new program among the three
  is a change of the promise: `theThreeToolsAreAClosedSet` is red, and `AGENTS.md` names the three.
- Documents: a row in [readings.md](readings.md), and in [security.md](security.md) when something new is read or kept.
  No test asks for either.
- See it: `make readings` on a Mac.

## A value in a view

A value of the Health view, which is also a line of the record, goes so:

1. Tests: `Tests/LanternKitTests/HealthContentTests.swift` for the words, `Tests/LanternKitTests/HealthTests.swift` for
   the reading and the record.
2. The [reading](#a-reading), if it is not there.
3. `Sources/LanternKit/Rules/Health<Name>.swift`: its state, name, words and warning, as in
   `Sources/LanternKit/Rules/HealthHeat.swift`.
4. `Sources/LanternKit/Rules/Health.swift`: its case of `HealthValue`, before `disk`, in the order of the view. The name
   of the case stands in the record and never changes.
5. Build. The compiler asks for the case first in `Health.swift` (`isAskedOnceADay`, `status(of:)`), then in
   `Sources/LanternKit/Engine/DailyHealth.swift`, `Sources/LanternKit/Engine/HealthAskers.swift`,
   `Sources/LanternKit/Record/RecordHealth.swift`, `Sources/LanternKit/Screens/HealthWords.swift`,
   `Sources/LanternKit/Screens/HealthTrend.swift` and `Sources/LanternKit/Screens/PopoverContent.swift`, and last in
   `Sources/LanternTools/EngineLines.swift`.
6. By hand, for the compiler does not ask: the property of `Health` and its parameter of `init`, which has a default;
   the `Asker` and the case of `HealthAnswer` in `HealthAskers.swift`; a warning, if it has one (see [a
   notice](#a-notice)).
7. `Sources/LanternPretend/PretendHealthScenes.swift`: its figure in the scenes, and the [frames](#a-frame).

A value of Load, Hogs or Disk has no such list. It goes from the engine's answer
(`Sources/LanternKit/Engine/EngineAnswers.swift`) to the content and its words in `Sources/LanternKit/Screens/`, to the
view in `Sources/LanternLook/Views/`, to the scene in `Sources/LanternPretend/`; the test of the content first.

- A view is built from the parts in `Sources/LanternLook/Parts/`, with the colours and lengths of
  `Sources/LanternLook/Tokens/`.
- What is new in the record is a new table or column: a step in `Record.steps` and a higher `Record.version`
  (`Sources/LanternKit/Record/Record.swift`), with a test in `Tests/LanternKitTests/RecordVersionTests.swift`. A value
  of the health is kept as JSON and needs none.
- Documents: [readings.md](readings.md). No test asks.
- See it: `make pictures`, and `make frame NAME=health-now.dark` beside it.

## A view

1. Tests: `Tests/LanternKitTests/<Name>ContentTests.swift` for what it says,
   `Tests/LanternKitTests/<Name>SessionTests.swift` for when it says it.
2. `Sources/LanternKit/Screens/<Name>Content.swift` and `<Name>Session.swift`: the session follows `Engine.changes`
   while the view is seen, says a content when it is new, and drops what it read when the view is left. Give it
   `ViewSession` in `Sources/LanternKit/Screens/ViewSession.swift`.
3. What it asks the engine: `Sources/LanternKit/Engine/Engine<Subject>.swift`.
4. `Sources/LanternKit/Screens/Topic.swift`: a case of `Topic`. Build: the compiler asks in `Topic.name`, then
   `Sources/LanternKit/Screens/Overview.swift`, then `Sources/LanternLook/Drawings/SidebarItemLook.swift`,
   `Sources/LanternLook/Window/ViewContent.swift`, `Sources/LanternLook/Window/WindowModel.swift` and
   `Sources/LanternLook/Window/WindowSessions.swift`, and then in the switches of the tests.
5. By hand: the view in `Sources/LanternLook/Views/`; its property in `WindowModel`; its session in `WindowSessions`; a
   line in the popover, in `Topic.inPopover` and `Sources/LanternKit/Screens/PopoverContent.swift`.
6. `Sources/LanternPretend/`: its scenes. `Sources/pictures/main.swift`: a picture of each.

- The sidebar and the keys of the menu go through all topics: the new one is there.
- Tests on a window: `Tests/LanternLookTests/WindowSessionsTests.swift`, and one in the suite `OnScreen`.
- Documents: [readings.md](readings.md), and [how-it-works.md](how-it-works.md) if it asks something new.
- See it: `make pictures`.

## A setting

1. Tests: `Tests/LanternKitTests/SettingsSessionTests.swift` for what a press does, and the new entry in the file of
   `Tests/LanternKitTests/SettingsFileTests.swift`, which holds the bytes.
2. `Sources/LanternKit/Record/Settings.swift`: a property with its default, and the line in `init(_ entries:)` that
   reads it. Its name is the name in the file: a renamed one is lost.
3. `Sources/LanternKit/Screens/SettingsContent.swift`: the property and its parameter of `init`, a case of `Row`, its
   title, and a case of `SettingsStep`. The compiler then asks in `notes(under:)` and `switched(_:)`.
4. `Sources/LanternKit/Screens/SettingsSession.swift`: the step in `take`, and the property in `tell`.
5. `Sources/LanternLook/Window/SettingsView.swift`: the compiler asks in `control(of:)`; by hand, a case of `Stop` for
   the keyboard, with `isDisabled`.
6. `Sources/LanternLook/Drawings/SettingsLook.swift`: the row in `groups`. Without it
   `everyRowButThatOfTheFoldersStandsInTheListOnce` is red. With it, the sheet is higher by a row: the heights in
   `Tests/LanternLookTests/SettingsLookTests.swift` are those of the frames, so change the frames first.
7. The [frames](#a-frame) of the sheet, `design/html/settings.dark.html` and its sisters, section 7 of `design/SPEC.md`,
   the words that `Tests/LanternKitTests/SettingsSceneTests.swift` holds against them, and
   `Sources/LanternPretend/PretendSettingsScenes.swift`.

- The engine is not told that a setting changed. One that it acts on is read where it acts, as `Notifier` reads the two
  switches; a view that must follow one needs a case of `Engine.Change`.
- Documents: [how-it-works.md](how-it-works.md), *Beside the record*, and [security.md](security.md). No test asks.
- See it: `make pictures`, `make frame NAME=settings.dark`.

## A notice

A further warning of the health, under the switch `Health warning`:

1. Test: `Tests/LanternKitTests/NoticeHealthTests.swift`.
2. `Sources/LanternKit/Outside/Notice.swift`: a case of `HealthWarning`. Its name stands in the record and never
   changes.
3. Build: the compiler asks in `Sources/LanternKit/Outside/NoticeWords.swift` (`words`) and in
   `Sources/LanternKit/Engine/EngineNotices.swift` (`Health.warns`). The words and `warns` of the value stand in its
   file in `Sources/LanternKit/Rules/`.
4. `Sources/LanternPretend/PretendNoticeScenes.swift`, and `Sources/pictures/Notifications.swift` for its picture.

A notification of its own kind, with its own switch:

1. Test: one in `Tests/LanternKitTests/` as `NoticeOverloadTests.swift` is for the overload, and
   `Tests/LanternKitTests/NotifierTests.swift` for the switch.
2. `Notice.Subject` and `Notice.Kind`; the switch in `Sources/LanternKit/Outside/Notifier.swift` (`isWanted`), which is
   [a setting](#a-setting).
3. `Sources/LanternKit/Engine/EngineNotices.swift`: a function that looks whether there is something to tell and hands
   it to `goTelling`; `Sources/LanternKit/Engine/Engine.swift` calls it. What was sent is kept in the record by name.
4. If a click opens something new: a case of `NoticeTarget` with its entries, and `open(clicked:)` of
   `Sources/LanternLook/Window/LanternWindow.swift`, with a test in `Tests/LanternKitTests/NoticeTargetTests.swift`.

- Documents: [how-it-works.md](how-it-works.md), *A notice*; [security.md](security.md). No test asks.
- See it: `make engine` runs without notices; a trial says a notice on its standard error in place of sending it.

## A limit

1. Test: in the test of what it decides, a case on each side of it.
2. `Sources/LanternKit/Rules/Limits.swift`: a `static let` with a comment that says what it decides and why. One that
   only a reader or a screen needs stays beside its code.
3. Use it there, and type its number nowhere else, not in a test either.
4. [limits.md](limits.md): its row, with the value as the code writes it. Without it `everyLimitHasOneRow` is red.
5. [decisions.md](decisions.md): why it is so, when somebody decided it.

## A frame

A frame is a state of a screen as the design has it: the words, the sizes and the colours that the app is held to.

1. `design/html/<name>.dark.html` and `.light.html`, their first `div` with its width and height; their line in
   `design/README.md`, and what they show in `design/SPEC.md`.
2. See it: `make frame NAME=<name>.dark`.
3. A test that holds what the screen says against the words of the frame, as
   `Tests/LanternKitTests/DiskSceneTests.swift` does.
4. The scene in `Sources/LanternPretend/`, whose `frame` is the name of the file without the appearance.
5. `Sources/pictures/main.swift` draws every case of most scenes; check that the new one gets the right height.
6. `make pictures`, and hold `.build/pictures/<name>.dark.png` against `.build/frames/<name>.dark.png`.

A change of the design comes before the code: a plan wins over `design/SPEC.md`, which wins over `design/tokens.json`,
which wins over the frames. A new colour or length is a token in `Sources/LanternLook/Tokens/`, which
`Tests/LanternLookTests/TokenTests.swift` holds against `design/tokens.json`.
