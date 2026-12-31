# Iteration 15 — Less to carry · settled 2026-12-31

**What no screen of the app reads goes from the code, and what is written twice is written once. Nothing that a
user sees changes: the same screens, the same words, the same record.**

- **Where:** a cloud session; GitHub's run on each push is the check (`AGENTS.md`, *In a cloud session*).
  **Needs on `main`:** 0 to 7 and 9 to 14. **After it:** 16, then 17, which moves the files that are left.
- **From:** the review of 2026-12-31, the eleven findings on simplicity, R9-1 to R9-11. Each is written out below,
  as the code stood at `7715bde`.
- **Design:** `docs/design/SPEC.md` section 10 (*List row*, the line *Room for a later version*) and the frames
  `component-row` and `notifications`. Row 4 below changes one line of the design, by the operator's word.
- **D1 and D2 are settled**, the first by the operator and the second with their knowledge, on 2026-12-31.

## What is made

| | what | why | closes |
|---|---|---|---|
| 1 | the temperature is read from the controller alone; the second source behind it goes | its result never reached a screen | R9-1 |
| 2 | a folder is measured in one way, by the scanner; the older reader of one folder goes | two interfaces for one walk | R9-4 |
| 3 | the programs `health` and `services` go, with `make health` and `make services` | the Health view and the list of services show what they print | R9-3 |
| 4 | a row has one form, the one every list of the app draws; the form with a slot at its right goes, and the design says so | no view uses it, and each change to a row had two forms to keep | R9-2 |
| 5 | of the tests that carry an old record over, those from the second and the third version go | no released Lantern wrote such a file, and the test from the first version passes through the same steps | R9-5 |
| 6 | the picture `notifications` is drawn from the words that the app would send | it drew words of its own, so it agreed with its frame whatever the app said | R9-9 |
| 7 | the tokens that no view uses are marked as held for the design; the popover's radius in the pictures is its token | the enums promise that a length is changed in one place | R9-11 |
| 8 | one list of processes for Load and Hogs; one scrolling stop of the keyboard; one ring inside an edge; one calendar of a time zone | each was written twice or three times, and the copies can drift apart | R9-7 |
| 9 | the helpers of the tests are written once for each test target | a change to the scanner's interface had six doubles to answer | R9-10 |
| 10 | the comment on what the engine tells says which changes carry a value, and for whom | it said "the new value is asked for" above four cases that carry one | R9-8 |
| 11 | the comments that no longer hold are rewritten, and the three that cite `docs/sources.md` carry their fact themselves | a reader who follows them looks for views that are built, a slot that no row has, a file that is to go | R9-6 |

## Decisions

| | decision | by |
|---|---|---|
| D1 | **the rows stay as they are drawn now, flush, and the form with the slot goes.** Section 10 of `SPEC.md` says "Keep the space in the layout"; no list of the app does. The line is reworded: the slot of 116 × 20 and the line of 16 pt are named in the tokens for a later version, and no row of this version keeps them; where a row has a control (`Show in Finder`, `Copy path`, `Open System Settings`), it stands in the last column. The other way, rows with the slot as the design has it, changes every list on screen and is no part of this iteration | operator, 2026-12-31 |
| D2 | **`make health` and `make services` go; `make readings`, `make disk`, `make engine`, `make peak`, `make cost` and `make cost-app` stay.** Each of those that stay holds a proof that is run again when the code under it changes; plan 07 asks for both `cost` and `cost-app` | agent; told to the operator, 2026-12-31 |
| D3 | the record keeps its version and all its steps. The tests that carry a file over from the first version and from the fourth stay, and so does the one of a step that was cut off; those from the second and the third go, with their fixtures. Before they go, the test from the first version is seen to prove that the tables of the second and third step are there and take a row; where it does not, it gains that | agent |
| D4 | with D1, the tokens `row.reservedControl` and `row.reservedLine` stay in `tokens.json` and in `Dimension`, marked as held; the frame `component-row` stays in the design as it is and has no picture any more; `docs/design/README.md` says so in its row | agent |
| D5 | no token leaves `tokens.json`: it is the design's. The eight that no view uses, and with D1 the two of the slot, stand together in their enum under one comment that says they are held for the design and why (the system draws the control that they colour) | agent |
| D6 | the picture `notifications` keeps its plain panel and the frame's own colours as numbers: macOS draws a notification, and none of that is Lantern's. Only its words change their source. The hyphens at which no line breaks are put in by the picture | agent |
| D7 | the values that a change carries stay: the `engine` program prints each of them. Row 10 is the comment alone. `Engine.cost` and `Engine.recordSize` stay too, for `cost` and `engine` | agent |
| D8 | a helper that both test targets need and that a pretend Mac may hold, the scanner that forwards to another, lives in `LanternPretend`. A helper of tests alone, `wait(until:)` and what gathers the contents a session showed, has one file in each test target | agent |
| D9 | `Date.clock(in:)` of `EngineLines.swift` stays beside `ClockStyle.words(for:withSeconds:)`: it is the terminal's form, and iteration 17 moves it out of the app's library | agent |
| D10 | a finding that an earlier iteration has already mended, or whose code is gone from `main`, is dropped; the report says which and why. Lines and names below are those of `7715bde`: the conductor goes by what `main` says | agent |

## The findings

Each as the review found it, then what holds after.

**R9-1, the second source of the temperature.** The app's only use of the temperatures is
`temperatures?.hottestCore?.degrees` (`HealthAskers.swift:53`), and `hottestCore` begins with
`guard source == .controller else { return nil }` (`Temperatures.swift:49`). A reading with `source: .powerUnit`
(`Temperatures.swift:93-97`) so never gives the app a figure. Behind it stands `PowerUnitSensors.swift`, 65 lines
that load private functions of IOKit by name. Only `make readings` prints what it gives (`Report.swift:184`).
*After:* `TemperatureReader` is made with the controller alone and asks it alone; `PowerUnitSensors.swift`,
`Temperatures.Source`, `isFixed` and the `powerUnit` argument (`Mac.swift:91`) are gone. `Family` and `families`
stay: they also serve the controller's detail lines of `make readings`. The tests that name the fallback go or
are rewritten for the controller: `TemperatureReaderTests.swift:29-56` and `75-83`, `ReportTests.swift:275-283`,
`LiveReadingsTests.swift:136-160`. Where `docs/sources.md` and `docs/mac-pass.md` are still in the repo, their
line for `degrees` loses its second source.

**R9-4, the reader of one folder.** `FtsFolderSizeReader.read` calls
`FtsFolderScanner().measure(path, goesOn: { true })` and copies two fields (`FolderSize.swift:27-36`). The app
measures through `Mac.folders`; `Mac.folderSize` is read only by the `one folder` line of `make readings`
(`Report.swift:22`, `39-41`, `146-152`). A pretend Mac must be given both (`PretendMac.swift:16`, `:32`).
*After:* `Report.swift` reads `folders.measure(folder, goesOn: { true })` and prints the same line;
`FolderSize.swift`, `PretendFolderSizeReader.swift` and the field `folderSize` of `Mac` are gone. First, the two
tests of `FolderSizeReaderTests.swift` that have no twin, `aLinkIsNotFollowed` and
`aFileIsCountedWithoutBeingOpened`, move to `FolderScanTests.swift` against the scanner; then the file goes.
`ReportTests.swift:51`, `131`, `243` and `LiveReadingsTests.swift:83-93` ask the scanner.

**R9-3, two programs that print what the app shows.** `healthReport` builds a `Health` from the readers a second
way (`HealthReport.swift:25-41`) only to print the rows of `HealthContent`; `servicesReport` builds a
`KnownServices` to print the groups that Hogs shows. Each change to `HealthContent`, `KnownServices` or
`ServiceOwner` must also keep two reports and 171 lines of their tests green.
*After, with D2:* the targets `health` and `services` are gone from `Package.swift`, from the Makefile (the two
targets and `.PHONY`) and from the table of `AGENTS.md`; so are `Sources/health/`, `Sources/services/`,
`HealthReport.swift`, `ServicesReport.swift`, `HealthReportTests.swift`, `ServicesReportTests.swift` and the test
`healthReport` of `LiveReadingsTests.swift:195-196`. `headline`, `inColumn`, `startsInWords` and `isGuarded` stay:
Hogs uses them. Where `docs/mac-pass.md` is still in the repo, its rows for these two programs keep their results,
and their commands say that the program is gone since this iteration.

**R9-2, the slot of a row.** All six rows of the app pass `isFlush: true` and none passes `controls:`,
`keepsControls:` or `line:` (`HogList.swift:34`, `ProcessList.swift:35`, `DiskPlaces.swift:50`,
`DiskProjects.swift:89`, `ServicesView.swift:198` and `:243`). So `RowSlot` (`ListRow.swift:225-252`), the
`Controls` generic with both `where Controls == EmptyView` initialisers, `keepsControls`, `line`, the
`if !isFlush` slot, and `RowLook.showsControls`, `RowLook.slot` and `height(hasLine:)` are reached only from
`Sources/pictures/ComponentRows.swift` (190 lines) and from `ListRowTests.swift` and `RowLookTests.swift`. Disk
puts its buttons into the last column (`DiskPlaces.swift:127-150`). `RowLook.swift:24` says the room "is there in
every row", and `SPEC.md` says to keep it: the code does neither.
*After, with D1:* `ListRow` and `ListRowButton` have the one form; the parameter `isFlush` is gone with the form
it told apart, and so are the parts named above, `ComponentRows.swift` with its line in `pictures/main.swift`, and
the tests of the slot (`aRowKeepsItsSlotWithAndWithoutItsControls`, `aControlThatIsWiderThanTheSlotKeepsItsWidth`,
the line's half of `aRowIsHigherWithAChartAndWithALineUnderItsName`,
`theControlsOfARowAppearWithThePointerOrTheKeyboard`, `theReservedSlotOfARowIsThatOfTheDesign`, the line's half
of `aRowHasRoomForAChartAndForOneLineUnderTheName`).
`isInPointedRow` stays: `DiskPlaces.swift` sets it. The line of section 10 is reworded as D1 says.

**R9-5, the old versions of the record.** `Record.version` is 5 and
`steps = [tables, countTables, scanTables, [], noticeTables]` (`Record.swift:29`, `:90`). The repo has no tag, so
no released Lantern wrote a file of version 1 to 4. `RecordVersionTests.swift` builds a record of each old version
by hand and proves that each is carried over.
*After, with D3:* the mechanism, the number and the steps are as they were, and a step that a later iteration
added stays untouched. `aRecordOfTheSecondVersionIsCarriedOverWhole` and
`aRecordOfTheThirdVersionIsCarriedOverWhole` are gone with the fixtures that only they used.

**R9-9, the picture of the notifications.** `Sources/pictures/Notifications.swift` holds the two titles and texts
as string literals (lines 12-18) and calls nothing of `Notice` or `NoticeWords.swift`, which make the real words.
If the words of a notification change, `make pictures` still draws the old ones under the name of the frame.
*After:* the two notices of the picture are made by `Notice(overload:lasted:heaviest:stretch:)` and
`Notice(_:of:)` from a scene of the pretend Mac with the figures of the frame as it then stands; a test proves
that the scene's titles and texts are those of the frame `notifications`.

**R9-11, tokens that no view uses.** No file of the app uses `Dimension.radiusPopover`, `panelPaddingMost`,
`panelGapPopover` or `diskBarWidthOnPanel`, nor `ColourToken.surfaceRaised`, `lineControl` or `controlOn`, nor
`MotionToken.reduced`; `Sources/pictures/Picture.swift:76` writes the popover's radius as `cornerRadius: 14`.
`TokenTests.swift` compares the enums with `tokens.json` by name both ways, so a case cannot go alone.
*After, with D5:* the cases stand together under the comment of D5, and `Picture.swift` reads
`Dimension.radiusPopover`. The widths of columns that views write as numbers stay: each says that it is the
width of the frame.

**R9-7, written twice.** `ProcessList.swift` and `HogList.swift`, 59 lines each, are the same view: a header
through `columnHeader()`, a `ForEach` over indices, a row with five columns and the same `columns(...)` function
with other widths; one column of `HogList` is a chart. The scrolling stop of the keyboard is written twice with
the same four states, ring, `.part` closure and `noteKeyboard` (`HogsView.swift:20-62`, `HealthView.swift:9-58`).
The ring inside an edge is drawn by hand three times (`HogsView.swift:48`, `HealthView.swift:42`,
`ListRow.swift:215`) beside `focusRing` of `Panel.swift:17`. The Gregorian calendar of a time zone is made at
`ClockStyle.swift:28` and at `Day.swift:39`.
*After:* one view lists processes and takes its columns, their widths and whether one of them is a chart; one
modifier makes a scrolling stop with its ring; one modifier draws the ring inside an edge, beside `focusRing`;
one function gives the calendar of a zone. Iterations 10 and 14 have changed these views: the shape is taken
from `main`.

**R9-10, helpers of the tests.** A private class `Shown` that gathers what a session showed is declared in seven
test files (`LoadSessionTests.swift:69`, `HogsSessionTests.swift:12`, `HogsSessionServicesTests.swift:16`,
`DiskSessionTests.swift:32`, `HealthSessionTests.swift:65`, `LoadContentTests.swift:267`,
`NoticeClickTests.swift:12`). The loop `while !isSo() { try await Task.sleep(for: .milliseconds(5)) }` is written
as a `wait(until:)` in eight files and inline in about twenty more places. A `FolderScanner` that wraps another
is written six times (`GateScanner.swift:9`, `EngineScanTests.swift:189` and `:237`, `DiskCheckTests.swift:27`,
`EngineScanCostTests.swift:19`, `LanternWindowTests.swift:204`). `packageFolder` is declared in both test targets.
*After, with D8:* one generic `Shown<Content>` with its `wait(until:)`, and one `wait(until:)` function, in one
file of each test target; the inline loops call it. One forwarding scanner with closures to override, in
`LanternPretend`; the six doubles are uses of it, but for `GateScanner` where its gate is more than a closure.
Iteration 13 has worked on the same helpers (waits without a limit, the path of the design): what it already
made is used, not made again.

**R9-8, what the engine tells.** The comment on `Engine.Change` says "the new value is asked for"
(`EngineAnswers.swift:4`), yet `.minute`, `.services`, `.asleep` and `.givesWay` carry values that only
`Sources/engine/main.swift` reads; `.notRecorded` carries its reason for the app.
*After, with D7:* the comment says that a screen asks for the new value, and that the values some cases carry
are for the line a terminal prints, but for the reason of `.notRecorded`.

**R9-6, comments.** `Sources/pictures/main.swift:9` says "the other views come with their own iterations", line
129 "All that is built so far", line 156 "The parts that the later views are made of": all four views are built.
`RowLook.swift:24` and `ListRow.swift:4-5` speak of a slot in every row. `ListRowTests.swift:36` says "As
`Open System Settings` in a row of the services"; that button stands in a place of Disk.
`EngineDiskTests.swift:49` says "A later iteration keeps more in the file"; iteration 07 did.
`CostReport.swift:35`, `IOKitBatteryRegistry.swift:5` and `Drive.swift:33` cite `docs/sources.md`.
*After:* each says what holds now. The three citations carry their fact in the comment itself, taken from
`docs/sources.md` while it is there, and name no document.

## Facts

- 44,566 lines of Swift in `Sources/` and `Tests/` at `7715bde`, 1033 tests (199 and 834).
- The rows of this plan take out about 1,300 lines: 100 and 45 of tests for row 1, 60 and 80 for row 2, 288 for
  row 3, about 360 for row 4, about 60 for row 5, 70 for row 8, 120 for row 9.
- A push to a branch has GitHub draw every picture into the log of its run (`make pictures-in-log`);
  `make pictures-from-log LOG=<log>` turns a log into pictures again, also in a cloud session.
- `TokenTests.swift` fails on a token that is in `tokens.json` and not in the enums, and the other way.
- The window tests run on GitHub only, where `CI` is set.
- What wins: this plan, then `SPEC.md`. D1 is the one place where this plan changes the design, and only its
  words: no frame is redrawn.

## The order

The conductor cuts the phases; this order keeps each one green by itself.

1. **The pictures before.** The branch's first commit is empty, `15: the pictures before`, pushed by itself and
   without `[skip ci]`: its run draws the pictures of `main` into its log. They are the ones to compare with.
2. **What no screen reads:** rows 1, 2, 3.
3. **The one row, and the tokens:** rows 4 and 7.
4. **The record's tests, the picture of the notifications:** rows 5 and 6.
5. **Written once:** rows 8 and 9.
6. **The comments:** rows 10 and 11, last, since the rows before change which comments are stale.

## Done when

- GitHub's run on the last commit is green, and its log shows both test runs to their end.
- No test is loosened. The tests that are gone are those this plan names; the count of tests in the log is that
  of the first run of the branch, less those, plus the ones that rows 2, 5, 6 and 9 add.
- The pictures of the last run, taken from its log, are the same files as those of the first run, compared
  byte by byte, but for `component-row`, which is gone. Where a file differs and the code gives no reason, the
  reviewer lays the two side by side and finds the same size, words and positions.
- `PowerUnitSensors.swift`, `FolderSize.swift`, `PretendFolderSizeReader.swift`, `ComponentRows.swift` are gone,
  and with D2 `HealthReport.swift`, `ServicesReport.swift`, `Sources/health/` and `Sources/services/`.
  `Package.swift`, the Makefile and `AGENTS.md` name none of them.
- No file of `Sources/` names `isFlush`, `keepsControls`, `RowSlot` or `showsControls`.
- A record of the first version and one of the fourth are carried over whole, and a step that was cut off is done
  anew: the three tests are as they were, but for what D3 adds to the first.
- The picture `notifications` has the words that `Notice` makes for its scene, and a test holds them against the
  frame.
- `Shown` is declared once in each test target that uses it; no test file holds a loop of
  `Task.sleep(for: .milliseconds(5))` of its own; one type forwards a `FolderScanner`.
- `HogList.swift` or `ProcessList.swift` is gone, or both are uses of one view; `HogsView.swift` and
  `HealthView.swift` hold no ring of their own.
- Section 10 of `SPEC.md` and the row of `component-row` in `docs/design/README.md` say what D1 and D4 say.
- The lines of Swift in `Sources/` and `Tests/` are fewer than on `main` before, by about what *Facts* counts
  for the rows that were built; the report gives both counts.

## Open

- Whether the pictures of two runs on GitHub's Mac are the same files byte by byte when nothing changed. The
  first two runs of the branch show it; if they are not, the reviewer compares by eye, as *Done when* says.
