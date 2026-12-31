# Iteration 10 — The load's limits, the window and the lists · settled 2026-12-31

**`overloaded` is said when the Mac is in real trouble, and no sooner: the limits of the load move far up. The window
keeps its smallest size. No column moves when a scroll bar comes. And the one window test that hung on GitHub says
where it stands.**

- **Where:** a cloud session (`AGENTS.md`, *In a cloud session*): GitHub's run on each push is the check. It builds
  on the MacBook as well, with `make check` there. **Needs on `main`:** 0 to 7 and 9. **After it:** 11, and the other
  findings of the review in 12 to 17; then 18, the documents.
- **Design:** `docs/design/SPEC.md` sections 2 (states and rules), 3 (the icon), 4 (the popover), 5 (the window's
  sizes), 5.1 (Load), 6 (the notification), 9 (`state.watch`, `line.scale`), 10 (*Charts, one family*), 12 (what
  VoiceOver reads of a chart) and 14 (the decisions); `tokens.json`, `chart`. Frames: every
  `load-*`, every `popover-*` with a chart, `settings*` (the window behind the sheet), `component-charts`,
  `notifications`. Row 7 below brings them along.
- **From:** the first sitting of iteration 8 on the operator's Mac (2026-12-31), findings F1, F4 and F5; and the
  review of 2026-12-31, a reading of the whole code by one reader for each of ten views, each finding checked by a
  second reader. Its findings have ids such as R4-2. Each one that this iteration closes is written out under
  [The findings](#the-findings), for whoever builds sees this repo only.

## What is made

| | what | why |
|---|---|---|
| 1 | the window test `theKeyboardStaysOnRescanWhileAScanRuns` and the waits it shares say where they stand when time runs out, each with a limit of its own | F4: it hung once on GitHub for 73 s and said only that its minute was over. A cloud session reads a red run as its own fault, so this is built first |
| 2 | one place says when a load is overloaded on this Mac; all that asks goes by it: the level, the row of the record, the peaks, the run of a level, the notification, the choice of a click, both charts | R5-1: nine places compare with the case by name, and the charts have an arithmetic of their own |
| 3 | the limits, in times the cores: `busy` from 6, `overloaded` above 13. Three levels, as before | R4-2: `overloaded`, amber and a notification at a load that the Mac does not feel |
| 4 | a row of the record written before this iteration gives no overload and no peak, unless its load is above the limit in force | R5-1: the record keeps the answer of the old rule for 30 days |
| 5 | the charts: the line stands at the limit of the overload, and only what is above it is amber. With D5: the scale stays as it is, and the line is drawn when the scale reaches it | R4-2, R5-1 |
| 6 | a load of 100 or more is written without a decimal: `142`, where `18.9` stood | a peak is now 130 or more on 10 cores, and the pill of its number is 36 wide |
| 7 | the design brought along: `SPEC.md`, `tokens.json`, the frames with a load that is busy or overloaded, the frames with a chart, the pictures | the design stays the source of truth, and a picture still has its frame |
| 8 | the reading each 10 seconds follows `busy`, so it starts at 6 times the cores | R3-3: at 0.6 it never ended on a Mac whose usual load is above that |
| 9 | `make peak` takes the number of its loops and its words from the limit | it promises one real peak, and four loops more than the cores make none now |
| 10 | the window keeps its smallest size, 680 × 440, also after it was shown and laid out | F5, R4-3: on the real Mac it was dragged to about 170 wide |
| 11 | in Load, Hogs (processes and services), Disk and Health the columns stand where they stand, whether a scroll bar shows or not | F1, R4-1, R10-1: with scroll bars that take room, every column jumped left when the bar came |
| 12 | what only the operator's Mac shows: rows in `docs/look.md` and `docs/mac-pass.md` | a cloud session opens no window and has no Mac |

## Decisions

| | decision | by |
|---|---|---|
| D1 | three levels stay: `calm`, `busy`, `overloaded`. `busy` begins at 6 × the cores, `overloaded` above 13 × the cores: 60 and 130 on 10 cores. No fourth level and no grade | operator |
| D2 | all that followed `overloaded` follows it still: the word and the *watch* mark, the third look of the icon, the line of the popover, a peak, the notification after 5 minutes. So a peak begins above 13 × the cores | operator |
| D3 | the line of the chart stands at the limit of the overload, not at the cores | operator |
| D4 | the reading of the load and the processes each 10 seconds goes with `busy`, as plan 01 (D1) has it: now from 6 × the cores | operator |
| D5 | the scale of both charts comes from the day as it does now: 0 to twice the cores, and above that it grows to the highest bar. The line and what stands at it are drawn when the highest bar is at the limit or above; on a day below it the chart has no line and no amber. The hour chart is no longer cut off at twice the cores: it grows as the chart of 24 hours does. *The other way:* a fixed scale up to twice the limit keeps the line in view on every day, and a usual day, with a load of 5 to 20 on 10 cores, is then a row of bars 2 to 8 high in a plot of 108 | operator |
| D6 | where `10 cores` stood at the line, the load of the limit stands, written as any load: `130` on 10 cores. `load now, against 10 cores` beside the large number stays | operator |
| D7 | `LoadLevel` keeps its three cases. One name answers "is it overloaded", and no file but `Load.swift` compares with `.overloaded` by itself | agent |
| D8 | the limit as a load of this Mac, 13 × its cores, is worked out in `LanternKit` once. `LoadBars` and `DayChart` carry it to the drawings, which no longer reckon with the cores; `LoadChoice` asks the same place | agent |
| D9 | the record is not rewritten and gets no new version. What a row holds in `over_from` and `over_until` is read only when the highest load of that row is above the limit in force. A row from before whose load is above it keeps the stretch that was written, though it began at the old limit: it is gone after 30 days | agent |
| D10 | a load below 100 is written with one decimal, as before; from 100 on as a whole number. In one place, for the window, the popover, the chart, the notification and VoiceOver | agent |
| D11 | the frames keep their Mac of 10 cores and their day. Only what must be overloaded rises: the two peaks become `142` (21:08) and `189` (10:41), with the bars beside them; `18.9` becomes `189` wherever it stands. `4.3 calm` and every other load of the frames stay: they are calm under the new limits too | agent |
| D12 | the colours stay: the line is `line.scale`, in the hour chart `chart.ink`; above the line `state.watch`. No new token | agent |
| D13 | the three words of the icon's label stay, `load calm`, `load busy`, `overloaded`: `make trial` waits for them (`Makefile`, line 69) and goes on doing so. R11-9 is not mended here | agent |
| D14 | the smallest size is held in three places, whatever took it away: the window is given it again after its content is set; the root of the SwiftUI content asks for at least 680 × 440; and the window's delegate answers a resize below it with the smallest size | agent |
| D15 | what stands in a scroll view is as wide as the view, with the 20 of `content.padding.side` at each side, whether a bar shows or not. A bar that takes room stands in the 20 at the right: it is about 15 wide. The folders list of the settings keeps its bar hidden, as it is | agent |
| D16 | which kind of scroll bar the Mac has is read through an interface, as the appearance is (plan 09, D5): a test gives a pretend one that takes room | agent |
| D17 | the ring that the keyboard draws round a whole list ends left of a bar that takes room | agent |
| D18 | earlier plans are not rewritten. This plan wins over plan 01 (D1, "0.6 × the cores"), plan 03 ("above the cores", and the loops of `make peak` in its D1) and plan 07 (D2, "above the cores for 5 minutes") | agent |

D5 and D6 are the operator's word of 2026-12-31.

## Facts

- `Limits.busyLoad` is 0.6 and `Limits.overloadedLoad` is 1.0 (`Sources/LanternKit/Limits.swift`, lines 7 and 9).
  `LoadLevel.init` is the only reader of both (`Load.swift`, lines 25 to 30).
- On the operator's Mac, with 10 cores: a load of 15 is not noticed, 100 hardly, and at 150 the Mac is hard to use.
  On 2026-12-31 the app said `overloaded` at 11.7.
- The scale of the 24-hour chart is 0 to twice the cores, and grows to the highest bar: `DayChartDrawing.swift`,
  line 79. The hour chart cuts each bar at twice the cores: `HourChartDrawing.swift`, line 28. `tokens.json` has
  `pointsPerLoadUnit` 5.4 and 1.25 for them: a load of one on 10 cores. Under D5 both figures stay.
- A test holds each chart to the SVG of its frame, mark by mark: `DayChartDrawingTests.swift`
  (`theDayChartIsThatOfItsFrame`, for every `LoadScene`, dark and light) and `HourChartDrawingTests.swift`. The loads
  of the frames' day are in `Sources/LanternPretend/PretendLoadScenes.swift` (lines 157 to 165 and 180 to 192), those
  of the popover in `PretendOverviews.swift`.
- The frames with the 24-hour chart: `load-now`, `load-on-battery`, `load-asleep`, `load-moment-selected`,
  `load-peak-selected`, `load-first-day`, `load-no-data`, `load-no-record`, `settings`, `settings-off-and-empty`,
  `settings-refused`, `component-charts`. With the hour chart: `popover-normal`, `popover-warnings`,
  `popover-all-is-well`, `popover-on-battery`, `component-charts`. With `18.9` or `overloaded` in words besides:
  `notifications`, `popover-warnings`, `load-peak-selected`. Each has a dark and a light file.
- A load is put into words in two places: `DayChart.words(forLoad:)` (`DayChart.swift`, line 89) and
  `PopoverContent.swift`, line 119. The pill of a peak's number is 36 × 16 (`DayChartDrawing.swift`, line 16).
- `make frame` works in a cloud session. On a branch GitHub's run also draws every picture into its log
  (`make pictures-in-log`) and starts the app (`make app trial`).
- The window tests are the suite `OnScreen`: they run where `CI` is set, so on GitHub only, and one after the other.
- The two test targets run in a process each (`Makefile`, lines 22 to 30).
- `docs/design/SPEC.md`, section 5: the window is 760 × 520, resizable, smallest size 680 × 440. The tokens are
  `window.minimum.width` and `window.minimum.height` (`LengthTokens.swift`, lines 83 and 84).
- A place of the window that was kept below the smallest size is brought up to it when the window opens:
  `WindowPlace.frame(on:least:)`, used in `LanternWindow.bringToFront`. That holds and stays.
- macOS has two kinds of scroll bar: one that lies over the content and shows while it scrolls, and one that takes
  room beside it. The second is what a Mac with a mouse has, and what *Show scroll bars: Always* in System Settings
  gives. Only the folders list of the settings knows of it, and hides its bar (`SettingsView.swift`, lines 252 and 253).
- `AGENTS.md`: a session changes no setting of the Mac. *Show scroll bars* is the operator's to set.

## The findings

Lines are those of `main` at `7715bde`. The conductor checks each against `main` as it is then.

### F4 · a window test hung once on GitHub

- **Where:** `Tests/LanternLookTests/DiskWindowTests.swift`, line 192, `theKeyboardStaysOnRescanWhileAScanRuns`; its
  helpers `send` (lines 42 to 58), `ready` (67 to 72), `tab` (74 to 80) and `show` in the test; `press` and `inOwnLoop`
  in `LanternWindowTests.swift` (lines 943 to 949 and 909 to 917); `keepTheTestsGoing` (lines 15 to 30).
- **What was seen:** on 2026-12-31 the run on commit `c6e35ae` was red: `Time limit was exceeded: 60.000 seconds`,
  `failed after 73.671 seconds with 1 issue`. The same commit was green on the next run, in 3.5 s. The change of that
  commit did not touch the Disk view.
- **What the log shows:** one issue only, that of the limit. `send` records an issue of its own when its 8 seconds
  are over, and there was none: no key was lost for 8 seconds. Before the test the log has
  `The loop of the tests was stopped, and goes on (2)`, as the green run has; the red run has 41 such lines in all,
  the green one 30. So the cause is **not known**.
- **What the code shows** (R8-1, R8-2, R8-10 of the review): `send` goes on after its deadline instead of ending the
  test; six of them, `ready` with up to 5.1 s, three sleeps of 200 ms and the pumps of 0.2 s add up to about 56 s
  of the 60 at the worst. `inOwnLoop` runs the main loop until a time of the wall clock and cannot be cancelled, and
  the limit of a test is a task that can only cancel a `Task.sleep`: so a stall of the main thread shows as a limit
  that comes late and names nothing. After AppKit has stopped the main loop once, the tests go on inside the
  handler of an exit that is under way (`keepTheTestsGoing`).
- **What must hold after:** a wait that runs out ends the test there and names itself: the key or the click that
  did nothing, with what the window had then. A pump that took more than twice its time says so, with its name. The
  limits of the waits of this test add up to no more than 40 s of its 60. Nothing of what the test proves is taken
  out. The same helpers serve the other tests of the Disk window: they gain the same.

### R4-2 · `overloaded` at a load the Mac does not feel

- **Where:** `Sources/LanternKit/Load.swift`, lines 25 to 30; `Limits.swift`, lines 7 and 9.
- **What is wrong:** a load above 1.0 × the cores is `overloaded`. That one level gives *watch* (`Status.swift`,
  line 12), the third look of the icon and its label (`MenuBarIcon.swift`, lines 11 and 32), the mark in the popover
  (`PopoverContent.swift`, line 120) and in Load (`LoadContent.swift`, line 81), the overload of each row
  (`Stretch.swift`, line 31; `EngineAnswers.swift`, line 78), from it the peaks (`Peak.swift`, line 29), and the
  notification after 300 s (`NoticeRule.swift`, lines 76 to 80). The load average of macOS counts every thread that
  waits, and stands above the cores in usual work: the warning is on most of the day and says nothing when it matters.
  This is the design's own rule (`SPEC.md`, lines 27, 36, 50 to 52, 132, 264 and 812 to 814), so the design changes
  with the code.
- **What must hold after:** D1 and D2. On 10 cores: 59.9 is `calm`, 60 is `busy`, 130 is `busy`, 130.1 is
  `overloaded`. On 8 cores the limits are 48 and 104.

### R5-1 · the rule of the overload is written in many places

- **Where and what is wrong:**
  - nine places outside `Load.swift` name the case `.overloaded` to ask or to answer: `Stretch.swift` 31,
    `EngineAnswers.swift` 78, `LevelRun.swift` 42, 46 and 58, `NoticeRule.swift` 76, `LoadContent.swift` 81,
    `PopoverContent.swift` 120, `Status.swift` 12. The switch of `MenuBarIcon.swift`, line 11, gives each level its
    look, and stays;
  - the record stores the answer and not the question: `over_from` and `over_until` are worked out when a row is
    written (`Record.swift`, lines 104 and 130 to 131), `overloadedMinutes` reads `WHERE over_from IS NOT NULL`
    (lines 260 to 266), `Record.minute` hands the stored stretch back (lines 272 to 280), and `Peak.peaks` reads
    `row.overload` alone. After the limit has moved, a row from before has an overload at a load that is `calm`;
  - the drawings reckon by themselves: `HourChartDrawing.swift`, lines 15 and 28 to 45, and `DayChartDrawing.swift`,
    lines 78 to 80 and 131 to 149, draw amber above the number of the cores, whatever `Limits` says; the line and
    its words `10 cores` are at lines 85 to 91;
  - `LoadChoice.swift`, line 95, takes a bar for part of a peak when its load is above the cores;
  - `Limits.swift`, lines 1 and 2, says that a limit is changed there and nowhere else. For this one it is not so.
- **What must hold after:** D7, D8 and D9. Changing `Limits.overloadedLoad` alone moves the level, the peaks, the
  notification, the amber of both charts, the line and the choice of a click together. A test proves it for the
  charts and for a click: on a pretend Mac of 4 cores the line stands at 52.

### R3-3 · the reading each 10 seconds never ends on a Mac that is always busy

- **Where:** `Sources/LanternKit/Engine.swift`, line 307 (`isBusy = load.level >= .busy`); `Schedule.swift`,
  lines 61 to 65.
- **What is wrong:** from 0.6 × the cores the load and the processes are read each 10 s, with nothing open and with
  no end while the load stays there: 8,640 runs of `ps` a day in place of 1,440. It was planned for a busy spell.
- **What must hold after:** D4. No code of the schedule changes: the level does. On 10 cores, with nothing open and
  on mains, a load of 20 is read each minute and a load of 60 each 10 seconds.

### F5, R4-3 · the window does not keep its smallest size

- **Where:** `Sources/LanternLook/MainWindow.swift`, line 32 (`contentMinSize = Self.least`, set once in `init`,
  before the `NSHostingView` of lines 34 to 37 becomes the content); `LanternWindow.swift`, lines 355 to 396, the
  delegate: it has no `windowWillResize`; `Tests/LanternLookTests/MainWindowTests.swift`, lines 68 to 78, the one
  test: it reads the sizes right after `init`, on a window that is never ordered or laid out.
- **What was seen:** on the real Mac the open window was dragged to about 170 wide, where only its three buttons are
  left. The views are laid out for 680 × 440 at the least, and the place is then kept for the next opening.
- **What is not known:** what takes the smallest size away. Nothing in the package lowers it, and nothing holds it.
  Most likely the hosting view sets the limits of the window anew from the SwiftUI content when it is first laid
  out on a screen. That is to be seen in a window test on GitHub: if the limits are gone there after the layout,
  the cause is found.
- **What must hold after:** D14. The window that was ordered and laid out has 680 × 440 as `contentMinSize`. Asked
  as a drag asks, through its delegate, for a smaller size, it answers with one whose content is 680 × 440 at the
  least; a larger size is left as asked.

### F1, R4-1, R10-1 · the columns jump when a scroll bar comes

- **Where:** the five scroll views `Sources/LanternLook/ServicesView.swift`, line 22, `HogsView.swift`, line 34,
  `LoadView.swift`, line 23, `DiskView.swift`, line 37, and `HealthView.swift`, line 21. Each puts its content
  straight into a `ScrollView`, with `viewPadding()` round it (`ViewContent.swift`, lines 46 to 49: 20 at each
  side); `keyScrolled` (lines 52 to 64) sets nothing of the bars. In a row the name takes the room that is left and
  every other column has a fixed width at the right (`HogList.swift`, lines 48 to 57, `ProcessList.swift`, lines 48
  to 57, `ServicesView.swift`, lines 144 to 154). The chart of Load takes its width from a `GeometryReader`
  (`DayChartView.swift`, line 18). The rings of the keyboard round the lists of Processes and Health stand 6 inside
  the edge (`HogsView.swift`, lines 46 to 54; `HealthView.swift`, lines 40 to 50).
- **What was seen:** on the operator's Mac, whose scroll bars take room: in Hogs, Services, a group was opened; the
  list grew past the window, the bar came, and every column moved left by its width. Folding the group moved them
  back.
- **What is wrong:** a bar that takes room makes the content about 15 narrower, so all that stands from the right
  moves. The same holds in Processes, in Disk at `Show N more`, in Health in a low window, and in Load when a moment
  is chosen and its list appears: there the chart is also drawn again, narrower. The ring of a list is then drawn
  over the track of the bar.
- **What must hold after:** D15, D16 and D17, in all five. With the lying-over kind of bar nothing changes from today.

## Done when

**The window test**

- With a key that never arrives, `theKeyboardStaysOnRescanWhileAScanRuns` fails within 10 seconds and names the
  key. The builder shows it once by leaving a key out, and takes that out again.
- A pump of the main loop that took more than twice its time is an issue that names it.
- The limits of the waits of that test are written beside it, and add up to 40 s or less.
- GitHub's run is green on the commit of this phase. It proves nothing about the hang; a later red run then says
  where it stood.

**The load**

- On a pretend Mac of 10 cores, a test proves each: 59.9 is `calm`, 60 and 130 are `busy`, 130.1 is `overloaded`;
  at 130.1 the status of the load is *watch*, the icon has its third look and says `Lantern, overloaded`, and the
  popover and Load mark the word; at 130 none of it.
- A pretend load of 131 for 16 minutes gives one peak and one notification, 5 minutes after it began. A load of 129
  for an hour gives no peak and no notification, and the line of the popover reads `Busy since …`.
- A record that holds rows written by the old rule, with `over_from` set at a load of 12 on 10 cores: the day has no
  peak, `‹` and `›` are disabled, and the popover does not say `Overloaded since`. A row of the same record with a
  load of 140 gives its peak.
- With `Limits.overloadedLoad` at another value in a test's own copy of the rule, or on a pretend Mac of 4 cores:
  the level, the peaks, the amber of both charts, the line and the choice of a click all stand at 52. No file of
  `Sources` but `Load.swift` compares a level with `.overloaded`, and none of `LanternLook` reckons a limit from the
  cores: a test reads the sources for it, as the guard of the record's writers does.
- On 10 cores, on mains and with nothing open: at a load of 20 the next reading of the load and the processes is due
  after 60 s, at a load of 60 after 10 s.
- `99.9` is written `99.9`, 100 is `100`, 142.3 is `142`: in the large number of Load, in the popover, over a peak,
  in `16 min, up to 189`, in the notification (`Load 189 on 10 cores.`) and in the sentence that VoiceOver reads of
  the chart.

**The charts** (D5 and D6)

- A day whose highest bar is 18.9 on 10 cores: the scale is 0 to 20, no bar has amber, and no line but the baseline
  is drawn.
- A day with a bar of 189: the scale ends at 189, the line stands at 130 with `130` at its right, and each bar has
  amber above the line and its own colour below.
- A day with a bar of exactly 130: the line is at the top of the plot, and nothing is amber.
- The hour chart by the same rule: a bar of 189 is not cut at 20, and the line of 130 is drawn in `chart.ink`.
- With a choice, the bars beside it step back as before, the amber too.

**The design**

- `SPEC.md` says the new rule wherever it said the old one: section 2 (the table and the line under it: 60, 130,
  `6 × cores`, `13 × cores`), section 3 (the table of the looks), section 4 (`189` and the mark), section 5.1 (a
  peak begins above 130; `Peak, 10:41 to 10:57`, `16 min, up to 189`; the first day keeps its axis, and its line as
  any day), section 6 (`above 130 for 5 minutes`, `Load 189 on 10 cores.`), section 9 (what `line.scale` is used for), section 10 (*Charts, one family*:
  the line of the overload in place of the 10-core line, and the scale of the hour chart), section 12 (the sentence
  for VoiceOver, with `142` and `189`), section 14 (the decisions on *overloaded*, *busy* and the 5 minutes), and
  D10 of this plan where a load is written. `grep -n "10-core" docs/design`
  finds nothing.
- `tokens.json` says the same of the hour chart's lines; its figures stay.
- Each frame named under *Facts* is drawn by the new rule, dark and light, and `make frame` shows it whole. The
  tests that hold a drawing or a scene to its frame are green, and none was loosened to get there.
- The pictures of those frames stand in the log of GitHub's run, and the reviewer finds each equal to its frame on
  size, tokens, text and positions.

**The window**

- A window test proves: after the window was ordered where nobody sees it and laid out, `contentMinSize` and
  `minSize` are 680 × 440.
- Asked through its delegate for 300 × 200, the window answers with a frame whose content is 680 × 440; asked for
  900 × 600, with that.
- The tests of the window's place from iterations 2 to 9 are green as they are.

**The lists**

- With a pretend Mac whose scroll bars take room, a window test proves for each of the five lists: the place of its
  last column, from the left of the window, is the same with content that fits the window and with content that is
  longer. In Load the chart is as wide in both.
- The same test fails on `main`, for the right reason: the builder shows it before the change.
- With such a bar showing, the ring round the list of Processes and of Health ends left of the bar.
- With the kind of bar that lies over the content, every picture of the five views is as it was.

**For the operator's Mac**

- `docs/look.md` has rows for: the window dragged as small as it goes; with *Show scroll bars: Always*, a group of
  Services opened and folded, `Show N more` in Disk, a moment chosen in Load, Health in the smallest window; the
  popover and Load at the Mac's usual load: `calm`, the small flame, no amber; the chart of a day with no overload.
- `docs/mac-pass.md` has rows, each with its command and what it must show, for: with a load between 0.6 and 6 times
  the cores and nothing open, the processes are read each minute and not each 10 seconds; `make cost-app` stays
  under its limits at that load; `make peak` at the new limit, marked as the operator's to choose (see *Open*).
- `docs/sources.md` and the comment over `peak` in the `Makefile` say the new rule where they said "above the cores".
- GitHub's run is green on the merge.

## The order

The conductor cuts the phases. This order ends green at each step:

1. **The window test** (row 1). Until it is on the branch, a red run in which that test alone fails, with
   `Time limit was exceeded` and no other issue, is the known one: start the run again, and say so in the report.
   After it, a red run of that test names a wait, and is repaired.
2. **One place for the rule** (rows 2 and 4), with the limits as they are: every test and every frame stays as it is.
3. **The limits move, with the design** (rows 3, 5, 6, 7, 8, 9). The limits, the scenes of `LanternPretend` and the
   frames go together: a phase that moves one without the others leaves the tests of the scenes red.
4. **The window** (row 10).
5. **The lists** (row 11), and the rows for the Mac (row 12) with the phase each belongs to.

## By the operator

- D5 and D6, before the phase of the charts.
- The rows of `docs/look.md` and `docs/mac-pass.md` of this iteration, on the Mac, after the merge.

## Open

- **What made the window test hang** is not known. This iteration makes the next hang say where; it does not
  promise that there is none.
- **What takes the smallest size from the real window** is seen on GitHub at the earliest, and for certain only on
  the operator's Mac.
- **A day with one overload is a flat day with one spike**, for the scale grows to the highest bar. So it is today
  above twice the cores.
- **The operator knows:** a peak is now a load above 130 on 10 cores. The 82.8 of 2026-12-31 has no number over it
  any more; a click on its bar chooses those ten minutes as any other, with what ran then. It stays so in this version,
  as D2 has it.
- `make peak` now needs 134 busy loops for 4 minutes on 10 cores to lift the load above
  130, which is a Mac that is hard to use for that time. The row stands in `docs/mac-pass.md`; whether it is run
  is settled at the Mac pass. The pretend Mac proves the peak.
