# Iteration 12 — Cost, correctness and concurrency · settled 2026-12-31

**What the review of 2026-12-31 found in the cost of the app, in what it shows wrongly, and in how its parts wait
for each other: 22 findings, each mended with a test. Nothing new is made. The app costs less, says when its engine
does not run, and ends in a bounded time.**

- **Where:** a cloud session, with GitHub's run on each push as the check (`AGENTS.md`, *In a cloud session*); a
  session on the MacBook builds it as well, with `make check` there. **Needs on `main`:** 0 to 7, 9, 10 and 11.
  **After it:** 13.
- **Design:** `docs/design/SPEC.md` sections 3 (the mark on the icon), 4 and 5 (no data), 5.3 (a place that is not
  allowed), 7 (settings), 8 (the schedule) and 11 (every text for an empty or missing thing). Frames:
  `popover-no-data`, `load-no-data`, `disk-not-allowed`, `settings-refused`. No frame is new: rows 19 and 20 below
  add words to section 11, in layouts that are there.
- **The findings** are named by the review's numbers: `R3` its reading of the cost, `R4` of correctness, `R5` of the
  architecture, `R7` of concurrency. Each is written out here in full; nothing else needs to be read for them.
  A second reader went through every finding: *confirmed* means that it was traced in the code, *plausible* that
  the code allows it and only a run can show it.
- **The lines** named below are those of `main` at `7715bde`, before iterations 10 and 11. Both have moved some of
  them: go by the names, and by what `main` says.

## What is made

Five groups, and five phases in this order: the first is what the rest stands on, and each ends green by itself.

### The tools, the record's door and the end

| | finding | where | what is wrong | what must hold |
|---|---|---|---|---|
| 1 | **R7-3**, confirmed | `Sources/LanternKit/SystemToolRunner.swift:52-53`; `Sources/LanternKit/EndSignals.swift:9` | The runner starts a tool with `POSIX_SPAWN_SETPGROUP \| POSIX_SPAWN_CLOEXEC_DEFAULT` only. The app ignores SIGINT and SIGTERM for its whole process (`signal(number, SIG_IGN)`), and an ignored signal stays ignored in a started program: every `ps`, `launchctl print` and `system_profiler` runs deaf to SIGTERM, and with the signal mask of the thread that started it. A tool that is still running when the app ends cannot be ended but with `kill -9` | A tool starts with every signal at its default and with no signal held back: `posix_spawnattr_setsigdefault` with a full set, `posix_spawnattr_setsigmask` with an empty one, and the two flags `POSIX_SPAWN_SETSIGDEF` and `POSIX_SPAWN_SETSIGMASK` |
| 2 | **R7-5**, confirmed | `Sources/LanternKit/SystemToolRunner.swift:79-83` | `readAll(until:)` reads the clock at the `while` and once more for `left`, and gives `poll` the figure as it is: `poll(&waiting, 1, Int32(left.rounded(.up)))`. When the thread is held for 1 to 2 ms between the two readings as the limit passes, `left` rounds to -1, which `poll` takes as "no limit". A tool that then neither writes nor closes its pipe holds the reading thread for good, and that reader gives nothing until the app is started again | `poll` is never given a time below 0: the time left is worked out in one place that a test can ask, and what is over counts as 0 |
| 3 | **R4-4**, confirmed | `Sources/LanternKit/RecordHealth.swift:17-27`; `Sources/LanternKit/Engine.swift:377-380` (`mayAsk`); `Sources/LanternKit/DailyHealth.swift:24-28, 79-85`; `Sources/LanternKit/SystemToolRunner.swift:11` | The battery and the drive are asked of `system_profiler` once a day, and the day is noted as asked **before** the answer is known: `noteAsked` writes `(day, what, read, NULL)` and says no for the rest of that day, also after a restart. The tool has the limit of all three tools, 2 seconds. It is due when the engine starts, at login or under a heavy load, when it may well need longer: it is stopped, the day is spent, `DailyHealth.take` drops the value of the day before, and the battery's row shows no value until the first reading after midnight. (The drive keeps its wear, which comes from the drive itself, and loses only the self-test.) `afterARestartTheToolsAreNotAskedAgainThatDay` in `Tests/LanternKitTests/HealthTests.swift` pins this on purpose | Once a day holds for an **answer**, not for a try (D3). `system_profiler` has a limit of its own of 10 seconds; the other two tools keep 2 |
| 4 | **R7-1**, plausible | `Sources/LanternKit/Database.swift:27-37`; `Sources/LanternKit/Record.swift:43-49`; `Sources/app/main.swift:29`; `Sources/LanternKit/AppEngine.swift:26-29`; `Sources/LanternLook/OneCopy.swift:41-48` | A second start waits for an ending copy and becomes the first as soon as that one's port is free. It then opens the record once. The connection has no busy time, so a lock that the ending copy has not let go yet is `RecordError.inUse` at once, and `AppEngine.run` then sleeps for good: the app runs without an engine until it is started again. Whether macOS frees the port before the lock, reading could not show | The record waits for a lock for up to 2 seconds before it says `inUse` (D4). `make trial` starts a copy on the same folder while the first is ending, and that copy shows the load: GitHub's Mac proves the order that reading could not |
| 5 | **R7-2**, confirmed | `Sources/LanternLook/LanternApp.swift:96-104, 146-154`; `Sources/LanternKit/Engine.swift:121-142` (`settle`); `Sources/LanternLook/MacNoticeCenter.swift:44-75` | `applicationShouldTerminate` answers `.terminateLater`, and the answer to macOS comes only when the engine's task has returned. `Engine.settle()` waits for the two notice tasks, which wait in `withCheckedContinuation` for macOS to call back, with no way out when it does not. SIGTERM is ignored, so nothing but `kill -9` ends such an app, and a logout is held up | The end is bounded: 5 seconds after it was asked for, the app answers macOS and ends, whatever has not returned (D5). The record may be left at any moment: that is its design |

### What the engine costs by itself

| | finding | where | what is wrong | what must hold |
|---|---|---|---|---|
| 6 | **R3-1**, confirmed | `Sources/LanternKit/KnownServices.swift:88-92`; `Sources/LanternKit/Engine.swift:457-459, 479`; `Sources/LanternKit/MenuBarIcon.swift:56, 75-77`; `Sources/LanternKit/Overview.swift:80`; `Sources/LanternKit/EngineServices.swift:26-28` | `KnownServices.all` copies and sorts every service at each access, and builds a string (`domain.target`) for both sides of each comparison. `Engine.services` hands it on uncached. It is asked by the icon at **every** change (`hasWarning` ends in `services?.map(\.state.status).max()`), by `Engine.overview` at each change with a screen open, and by `service(_:)` once for each of Apple's services whose run count is read. With some 990 services that is three sorts a tick with nothing open, five with the window | What these three ask is answered without the list: the worst state and the two counts of `UnwellServices` are worked out when the services are taken, and one service is found by its id. The sorted list is made for the Hogs view alone, kept, and dropped when the services change |
| 7 | **R3-2**, confirmed | `Sources/LanternKit/Engine.swift:209`; `Sources/LanternKit/Thrift.swift:46-83`; `Sources/LanternKit/OwnCost.swift:13`; `Sources/LanternKit/Schedule.swift:40-48` | `Thrift` decides when the schedule gives way, from the CPU time of the **whole process** less the scan's. The drawing of the window, on the main thread, is in that figure, though no schedule makes it cheaper. A window that is opened in the first ten minutes and stays open for an hour is above 1%: the services are read each 120 s, then each 300 s, then the processes each 20 s and 60 s, one step an hour. The way back needs the day's figure below 0.5%, and the time with a screen stays in it for a day: the engine stays stepped down for most of a day after the window is closed | `Thrift` is given only what giving way can change: the CPU time of the process less the scan's **and less the main thread's** (D6). A window that draws for hours steps nothing down; readings that are dear still do, as `aScreenThatStaysOpenAllDayMakesTheScheduleGiveWay` has it, unchanged. The app says through `say` when the schedule gives way and when it comes back, so that a run on the Mac can be read |
| 8 | **R3-3**, plausible | `Sources/LanternKit/Schedule.swift:61-65`; `Sources/LanternKit/Engine.swift:307`; `Sources/LanternKit/Limits.swift:7, 43` | `isBusy` holds the load and `ps` at 10 s for as long as the load is `busy`, with no end. Under the old limit, 0.6 of the cores, the operator's Mac was busy round the clock: 8,640 runs of `ps` a day in place of 1,440, and a cost at the 1% limit by estimate. **Iteration 10 has moved `busy` to 6 times the cores**, so the fast cadence is again a spell and not the normal state: what was found is closed by that. What is left: nothing says what a Mac gets that does stay busy for hours | No change to the cadence (D7). A test on a pretend Mac that is busy for a whole day, with tools that cost what the Mac pass measured, pins what it gets: the schedule gives way in its order, the load is read to the end, and the way back is taken when the load falls. The conductor first checks on `main` that `isBusy` begins at the limit of iteration 10; if it does not, that is a fault of 10 and is repaired here |
| 9 | **R3-6**, plausible | `Sources/LanternKit/Engine.swift:246-259` (`noticeGap`); `Sources/LanternKit/Schedule.swift:34-38, 87-89`; `Sources/LanternKit/Engine.swift:350` | After any sleep above 1 s, `Schedule.begin` forgets the last time of every errand but the health, so the power, the load, `ps` and the services are all due at once: two listings of the jobs and some thirty `launchctl print`. A Mac that sleeps and is woken in the background every quarter of a minute (seen on mains in the Mac pass of 2026-12-31) starts them at each such wake, and a reading of the services that the next sleep cuts is thrown away and due again. Whether the engine's tick runs in such a wake on battery, reading could not show | After a gap the power and the load are due at once, and on mains the processes with them. The services are due 15 seconds after the wake, and on battery the processes too. A wake that is over before then starts no tool (D8) |
| 10 | **R3-8**, confirmed | `Sources/LanternKit/Engine.swift:222-224, 324-328`; `Sources/LanternKit/AppEngine.swift:76-93`; `Sources/LanternKit/Overview.swift:78-98`; `Sources/LanternKit/WindowContent.swift:9-16`; `Sources/LanternKit/DiskSession.swift:66` | The free space is compared to the byte, and it differs at nearly every reading of a Mac in use: `.disk` is told with every reading of the load. For each `.disk` and each `.load` the window's follower builds `engine.overview`, which reads the last hour from the record (two queries) and the services, though `WindowContent` uses only the sign, the read time and the four states. With the window open that is four queries each 5 s, of which two can change nothing | `.disk` is told only when what a screen shows of the disk differs: its state, or the free space in the words that `BytesInWords.onDisk` writes. The window's own content is built without the last hour |
| 11 | **R3-10**, confirmed | `Sources/LanternKit/Schedule.swift:87-89`; `Sources/LanternKit/ControllerSensors.swift:32-35, 62-85`; `Sources/LanternKit/CrashReports.swift:58-76, 138, 163-168`; `Sources/LanternKit/ServiceList.swift:47` | At the first tick every errand is due, the health among them: the list of the controller's keys (some thousands of calls), every crash report, both listings of the jobs and the first `loadDay` fall into the seconds in which AppKit and SwiftUI start. And at each reading of the health, hourly, every `.ips` in both report folders is opened and decoded with a new `JSONDecoder`, each date with a new `DateFormatter`; the check of the 30 days comes after the file is read | The health is due 10 seconds after the first tick, not with it. A report whose file was last changed more than 30 days ago is not opened. The decoder and the formatter are made once (D9) |
| 12 | **R3-13**, confirmed | `Sources/LanternLook/LanternApp.swift:22, 80-82` | `beginActivity(options: .userInitiatedAllowingIdleSystemSleep, …)` is begun at the start and never ended: for its whole life the app tells macOS that it does work a user waits for. App Nap is off, sudden and automatic termination are off, and its timers and its reading and writing have the priority of an app in use, also with nothing open and on battery | With no screen open the app asks for the least that keeps its readings on time, the activity `.background`; while the popover or the window is open, for what it asks today (D10). It goes through an interface: the app asks macOS, a test reads a pretend one |

### The record, the scan and what a view asks

| | finding | where | what is wrong | what must hold |
|---|---|---|---|---|
| 13 | **R3-5**, confirmed | `Sources/LanternKit/Record.swift:260-266`; `Sources/LanternKit/EngineHistory.swift:33-37`; `Sources/LanternKit/LoadDay.swift:54`; `Sources/LanternKit/LoadSession.swift:69, 85`; the comment on `overloadToTell` in `Sources/LanternKit/NoticeRule.swift` | `overloadedMinutes(until:)` has no start: `WHERE over_from IS NOT NULL AND ends <= ?`, a walk through the whole table `minute`, 30 days of it, with every hit made into a `Minute`. `Engine.peaks(in:)` reads them all and only then keeps those of the stretch. The Load view asks at each row and each sleep, on the engine's own actor, where it holds up the tick; the rule of the notification reads the same rows | The query has a start: no row is read that cannot belong to a peak of the stretch asked for. A peak that began before the stretch is still whole: its start and its length are what they were |
| 14 | **R3-9**, confirmed | `Sources/LanternKit/HogsSessionServices.swift:96-140`; `Sources/LanternKit/EngineServices.swift:21-28`; `Sources/LanternKit/HogsSession.swift:18-20, 138-142, 155, 222-231`; `Sources/LanternKit/HogsServices.swift:213-214` | With the group *Apple* unfolded and `Show … more` pressed, `readRuns` reads the run count of every row of Apple's, some 600, one `launchctl print` each and back to back; `nextOfApples` walks all rows anew for each; each count has the whole list of a thousand rows built again, twice a second. One that gave no answer is asked again at every row and at every reading of the services while the list is seen | The counts are read only for the rows of Apple's that are on screen, as the view tells the session; a row is asked when it comes into sight. One that gave no answer is not asked again while that list stays open. This narrows plan 04, D6, which read them all, once |
| 15 | **R7-4**, confirmed | `Sources/LanternKit/HogsSession.swift:138-143, 178-179, 203-216`; `Sources/LanternLook/LanternWindow.swift:246-250, 264-268` | In `HogsSession.follow`, `.minute` and `.asleep` ask again without a look at `Task.isCancelled`; the other cases, and the other three sessions, look. The window calls `leave()` and then cancels, and a change that was handed over already still comes: the late `askAgain()` takes a number above the one that `leave()` set, its answer is let through, and the old list is put back after it was forgotten. The next visit, perhaps hours later, opens with it until the new answer is there | A change that comes after the view was left does nothing: the body of the loop begins with the look at `Task.isCancelled`, before the `switch` |
| 16 | **R3-12**, confirmed | `Sources/LanternKit/FolderScan.swift:47, 71-73`; `Sources/LanternKit/FolderWalk.swift:37-38`; `Sources/LanternKit/ScanRun.swift:48-53` | The scan keeps one entry in `linked` for every file with more than one link, with no bound, for a whole place: a tree of a million hard links, as a package store makes them, is tens of MB for as long as the walk lasts, and the daily scan runs by itself. Before **every** entry `goesOn` reads the thread's CPU clock and takes two locks | The set has a bound (D11). The CPU clock is read once in some hundred entries; whether the scan was stopped is still asked before each |
| 17 | **R4-5**, confirmed | `Sources/LanternKit/ScanRun.swift:57-61`; `Sources/LanternKit/FolderScan.swift:19`; `Sources/LanternKit/FolderWalk.swift:37`; `Sources/LanternKit/DiskContentPlaces.swift:95-112`; `Sources/LanternKit/DiskContent.swift:132-135` | A walk that an error cut off (`fts_read` gives nothing and `errno` is set: short memory, a path past its length) gives no size, and `answer ?? .notAllowed` makes a refusal of it: the row says `not allowed` with the lock, `macOS has not let Lantern read this folder.` and offers `Open System Settings`, where there is nothing to change. `aPlaceWhoseWalkAnErrorCutsOffIsNotAllowedAndTheScanGoesOn` in `Tests/LanternKitTests/EngineScanTests.swift` pins it | A walk that was cut off has an answer of its own, with words of its own and no offer of System Settings (D12). The scan goes on to the next place as before |

### What a screen says

| | finding | where | what is wrong | what must hold |
|---|---|---|---|---|
| 18 | **R5-4**, confirmed | `Sources/LanternKit/Engine.swift:476-483`; `Sources/LanternKit/MenuBarIcon.swift:49-56, 73-78`; `Sources/LanternKit/Overview.swift:26-34, 85-88`; `Tests/LanternKitTests/MenuBarIconTests.swift:83-87`; `Tests/LanternKitTests/WholeAppTests.swift:297-308` | The state of a view is decided twice. `Engine.status(of:)` feeds only the dot on the icon; `Overview.status(of:)` feeds the popover and the marks of the sidebar, begins with `guard let now else { return nil }`, and takes the health another way. With no reading of the load and a view at *warn*, the icon is the unlit lantern with the dot, and the popover under it says `No reading yet.` with no mark. Each is pinned by a test of its own. A fifth view has to be added to both | One rule: the dot is worked out from `Overview.status(of:)`, and `Engine.status(of:)` is gone. Whether the dot shows with no data is decided once (D13) |
| 19 | **R5-2**, confirmed | `Sources/LanternKit/AppEngine.swift:24-36, 71, 91`; `Sources/app/main.swift:6-8`; `Sources/LanternKit/Overview.swift:4-23`; `Sources/LanternKit/PopoverContent.swift:16-20`; `Sources/LanternKit/WindowContent.swift:11`; `.notRecorded` under `continue` in the four sessions; `Sources/LanternKit/SettingsSession.swift:120-132` | A failure reaches only `say`, which writes to standard error, where nobody reads it. A record that is refused (`RecordError.inUse`, `.newer`, `.notARecord`) leaves the app with `No reading yet.` and four rows of `reading` for good, the same as before the first reading, with no word why. A row that could not be written leaves a hole in the history and nothing on screen. A setting that could not be written holds until the app ends and is then lost | `Overview` has one place for trouble, and the popover and the window say it in words (D14). The settings sheet says when a change could not be kept (D15). `say` stays for what a run writes down |
| 20 | **R5-3**, confirmed | `Tests/LanternKitTests/OwnFolderTests.swift:189-205`; `Tests/LanternKitTests/OnlyThreeToolsTests.swift:74-98` | `nothingButTheRecordWrites` lists three folders by name and reads each one level deep. A file that moves into a subfolder, or a new library that the app links, drops out of the check with no failure, and a `.write(` in it is no longer found. The files are to be put into folders in iterations 15 to 17 | The check walks `Sources/` whole, names a file by its path from there, and leaves out by name only the programs that are no part of the app. It fails when it has read fewer files than a floor. **Iteration 11 mended the nets under the promise (its R2-5): when that walk is on `main` already, this row is closed by naming its test** |

### The window

| | finding | where | what is wrong | what must hold |
|---|---|---|---|---|
| 21 | **R3-7**, plausible | `Sources/LanternLook/LanternWindow.swift:29, 284-315, 366-377`; `Sources/LanternLook/MainWindow.swift:29`; `Makefile`, `cost-app` | `windowWillClose` empties the four contents, but `window` and `model` stay for the life of the app (`isReleasedWhenClosed = false`, and `window` is never set to nil), and with them the hosting view and all that SwiftUI built. `make cost-app`, the one check of the 60 MB, runs with no window and measured 21 MB. **Measured on the operator's Mac on 2026-12-31, the installed app with its window open: 55 MB after 3 minutes, 59 MB after 13, 61 MB after half an hour: over the limit.** Nothing measures the memory with a window, and nothing gives it back | A closed window is let go, with its model and its views, and built anew at the next opening: at the same place, with the same view and the same choices, which `WindowMemory` and the sessions keep. `make cost-app WINDOW=1` measures the app with its window open, as `make trial` opens it (D16, D17) |
| 22 | **R3-11**, confirmed | `Sources/LanternLook/DayChartView.swift:15-19, 35, 51-56, 88-91`; `Sources/LanternLook/RowChart.swift:11-17` | Each bar and each line of the day's chart is a view of its own, some 200, each with a path that is built whenever it is asked for. `body` makes the whole `DayChartDrawing` anew at each pass. The pointer's place is a state of the chart, set at each move, so each move runs the whole body; and a new content each 5 s does the same, though the bars change once a minute. `RowChart` does it for 12 rows of 24 bars in Hogs | The bars are drawn in one pass (one `Canvas`, or one path for each colour). The drawing is kept until the chart or the width changes. Only a small view of its own reads where the pointer is. The pictures stay what they are, and so does what VoiceOver says of the chart |

**Not here.** R3-4, the two prepared statements that each minute on Hogs left in the cache for good, is the same fault
as R1-6 and was mended in iteration 11. R4-1, R4-2, R4-3 and R5-1 were iteration 10. R5-5 and after are iterations 15
to 17.

## Decisions

| | decision | by |
|---|---|---|
| D1 | every row is built test first, and a test that pinned the fault changes its meaning with its row: `afterARestartTheToolsAreNotAskedAgainThatDay` (row 3), `aPlaceWhoseWalkAnErrorCutsOffIsNotAllowedAndTheScanGoesOn` (row 17), the second half of `aViewAtWarnGivesTheMark` (row 18). Each is named in the report | agent |
| D2 | a finding that the second reader called *plausible* (rows 4, 8, 9, 21) is first shown by a failing test on the pretend Mac. One that cannot be shown is dropped, and the report says why in a line. What only the real Mac shows of it is a row of the Mac pass, below | agent |
| D3 | the battery and the drive: a day counts as asked when an answer came. While none has come, the tool is asked again with the next reading of the health, an hour later at the least, three times a day at the most; a restart may add one try. If it can be done without a new version of the record, it is. The value of the day before still goes when the day's first try gave nothing, as now: a value from another day is not shown as today's | agent |
| D4 | the wait for the record's lock is 2 seconds, a limit in `Limits`; a test gives a shorter one. It holds for the life of the connection, which costs nothing: the app holds its lock for good, so only another Lantern can make it wait | agent |
| D5 | the bound of the end is 5 seconds, a limit in `Limits`. It is kept in `LanternKit`, where a test proves it with a pretend notice centre that never answers; the app's own wait is bounded the same way | agent |
| D6 | the main thread's CPU time is read as the scan's is, behind the interface that gives the process's cost, so that a test gives both. `make cost` and `make cost-app` still show and judge the whole process: the brief's limit is the app's, and only what `Thrift` weighs changes | agent |
| D7 | the 10 s cadence of a busy Mac has no limit in time: at 6 times the cores it is a Mac in trouble, the very time the readings are for, and `Thrift` gives way by itself when they cost too much | agent |
| D8 | 15 seconds after a wake, a limit in `Limits`. A Hogs view that is open at a wake shows the services as they were for that long. On mains the processes stay due at once, since the row of the minute needs them | agent |
| D9 | the list of the controller's keys is still read once at each start and kept in memory: the Mac pass measured 55 ms for it. Apple's services with another label are still printed once at each start. Neither is kept in the data folder | agent |
| D10 | `.background` with no screen, today's option with one. A late reading cannot be seen in a test: the row of the Mac pass below decides. If it is red there, the Mac pass turns the option back to today's with no screen too, which is one line, and says so | agent |
| D11 | the set of linked files holds 250,000 entries at the most, some MB. Past that, a file with several links is counted each time it is seen: a size is then too high at the worst, and never too low. No new word on screen. What `fts` holds of one very large folder stays: `du` holds the same, and only for the length of the walk | agent |
| D12 | a place whose walk was cut off reads `not read`, in `text.secondary` and with no mark and no lock, as *not available* does. Below it: `Lantern could not read this folder to its end.` No button. Its size counts in everything else, as that of a place that is not allowed. Section 5.3 and section 11 of `SPEC.md` gain the row | operator, 2026-12-31 |
| D13 | with no data no view has a state (sections 4, 5 and 8), so no view holds a *warn*, and the icon shows no dot: the unlit lantern stands alone until the next reading of the load. Section 3 of `SPEC.md` says so in its line of the mark | operator, 2026-12-31 |
| D14 | the words of trouble, in the layout of no data. The engine does not run: the popover's line and the header of Load and Health read `Another Lantern is using the record.`, `The record is from a newer Lantern.` or `Lantern cannot open its record.` in place of `No reading yet.`, and each value reads `reading` as with no data. The last row was not written: the popover's line reads `The last minute was not recorded.` until a row is written again, and the views stay as they are. Section 11 of `SPEC.md` gains the four lines | operator, 2026-12-31 |
| D15 | a setting that could not be written: the switch or the choice goes back to what the file holds, and under its row stands `Could not be saved.`, in the style of `Turned off in System Settings`, until the next change that is kept. Sections 7 and 11 of `SPEC.md` gain the line | operator, 2026-12-31 |
| D16 | the brief's 60 MB are the app's as it spends the day, with no screen open: `make cost-app` judges that, as before. With the window open the memory is measured and named by `make cost-app WINDOW=1`, and is red only above a second limit, `Limits.memoryWithAWindowBytes`, set to 90 MB until the Mac pass has a figure. After the window is closed the app is back within 10 MB of what it had before the window was opened | operator, 2026-12-31 |
| D17 | `make cost-app WINDOW=1` opens the window as `make trial` does, by a second start, and nobody sees it: such a window may draw less than a real one. The figure that counts is the real app's, on the operator's Mac: a row below, *By the operator* | agent |
| D18 | nothing in the cadence, the limits or the looks changes but for what a row names. No new reading, no new view, no new setting | agent |

## Facts

- The brief: over a day the app averages under 1% of one core and under 60 MB, both "targets, a guess until
  measured". `Limits.cost` is 0.01 and `Limits.memoryBytes` 60 MB (`Sources/LanternKit/Limits.swift`).
- The Mac pass measured, with no window: the engine alone 0.44% of one core and 10.5 MB; the finished app 0.77%
  (0.32% its own, 0.45% of its tools) and 21 MB at its highest (`docs/mac-pass.md`).
- The operator's Mac has 10 cores and some 990 services (`docs/mac-pass.md`). After iteration 10, `busy` begins
  at 6 times the cores and `overloaded` above 13 times.
- The patience with a reader of the health is 30 seconds (`Limits.patienceWithHealth`), so a tool that may take 10
  holds nothing up. The tool runs on the asker's own queue.
- The record is one SQLite file, opened once at the start, with `locking_mode = EXCLUSIVE`: a second process gets
  `SQLITE_BUSY`. Rows are kept 30 days (`Limits.rowsAreKept`).
- `make trial` starts the app with a folder of its own and `LANTERN_UNSEEN`, starts it a second time so that the
  first opens its window, and ends it with SIGTERM within 30 seconds. GitHub runs `make app trial` on every branch
  that is built, so what a row adds to the trial is proven on a real macOS.
- The window tests of `make check` run on GitHub only, where `CI` is set.
- With no data, SPEC sections 4, 5 and 8 give no view a state; section 3 says of the dot "on any look while any
  view holds a *warn*". D13 settles the two.
- What the review found good here and must stay so: one wait drives the engine; a view asks the record only while
  it is the chosen one and seen; late tools are killed by their group and reaped; the pipe of a tool is read to its
  end before its exit is waited for; no `Mutex` is held across an await; a stale answer is dropped by its number in
  every session.

## Done when

**The tools, the record's door and the end**

- A tool that sends itself a signal which the test's own process ignores ends by it. The test takes a signal that
  nothing else in the run uses, and sets it back.
- The time given to `poll` is 0 for every time left from 0 down to minus 10 ms; a test asks the one place that
  works it out.
- The battery's tool gives nothing at the first try of a day and an answer at the second: the row has its value
  after the next reading of the health, an hour later. It gives nothing all day: it was asked three times, not more.
  It gave an answer: it is not asked again that day, also after a restart. A tool that answers after 5 seconds is
  heard; `ps` and `launchctl print` are still stopped after 2.
- A record whose lock is held for 300 ms and then let go is opened. One that stays held is `inUse` after the wait.
- `make trial` starts a copy on the first one's folder while that one is ending, ten times in a row, and each such
  copy shows the load. Green in GitHub's run.
- An engine whose notice centre never answers has ended 5 seconds after its end was asked for, and the app has
  answered macOS: a test with a pretend centre and a pretend clock proves it.

**What the engine costs by itself**

- The dot of the icon, the counts of the popover and the run count of one service are what they were, in the tests
  that are there. The reviewer reads that nothing on the path of a tick copies or sorts the services.
- A cost that is all drawing, hours of it with a screen open from the start, steps nothing down. A cost of the
  readings above the limit still does. After the screen is closed the way back is not held up by the drawing.
  `say` has a line when the schedule gives way and when it comes back.
- A pretend Mac that is busy for a day (row 8): the test names what gives way and in which order, the load is read
  throughout, and the way back is taken after the load has fallen.
- After a sleep, the power and the load are read at the next tick, and no tool of the services before 15 seconds
  have passed. A second sleep that begins within those 15 seconds: no tool of the services was started in between.
  On battery the same holds for `ps`.
- The free space changes by one block: no `.disk` is told. It changes by what the words show, or the state
  changes: `.disk` is told once. With the window open, a `.load` or a `.disk` asks the record for no row.
- At the first tick the health is not read; 10 seconds later it is. A crash report whose file is older than 30
  days is not opened: the pretend folder counts what is opened.
- With no screen open the pretend Mac is asked for the background activity; with the popover or the window open,
  for the user's; with both closed again, for the background one.

**The record, the scan and what a view asks**

- With 30 days of rows that all hold an overload, the peaks of the last day are read without a row of the days
  before: the test counts the rows read, or reads the query's plan. A peak that began two days before the stretch
  has the start and the length it had before this iteration.
- With Apple's group shown in full and 600 rows, only those the view named as seen are asked for their run count.
  A row that comes into sight is asked. One that gave no answer is not asked again at the next row, the next
  reading of the services, or the next minute, while the list stays open.
- A `.minute` and an `.asleep` that come after `leave()` put nothing back: the content stays forgotten.
- A tree with more linked files than the bound is measured, and the set never holds more than the bound; the test
  sets the bound low. A tree below it is measured to the byte as before. The CPU clock is asked once in some
  hundred entries, and a scan that is stopped still stops before the next entry.
- A place whose walk an error cut off reads as D12 has it, offers no `Open System Settings`, and the scan goes on.
  A place that macOS refuses reads as before.

**What a screen says**

- One function decides the state of a view; `Engine.status(of:)` is gone. With no data and a battery at *warn*,
  the icon is as D13 has it, and the popover and the sidebar agree with it.
- A record that is in use, one from a newer Lantern, and one that is no record: each shows its line of D14 in the
  popover and in the header of Load and Health, in a test of the whole app. A row that is not written shows its
  line, and the next row that is written takes it away.
- A settings file that cannot be written: the switch is back, the line of D15 stands under its row, and it goes
  with the next change that is kept. The keyboard's order in the sheet is what it was.
- A Swift file put into a subfolder of `Sources/LanternKit`, with a `.write(` in it, makes the check of the
  promise fail: the test proves it on a pretend tree, or the reviewer by moving one file. The check fails when it
  reads fewer files than its floor.
- `SPEC.md` has the words of D12 to D15 in sections 3, 5.3, 7 and 11.

**The window**

- After the window is closed, the window, its model and its hosting view are gone: a window test holds them
  weakly and finds nothing. Opened again, it stands where it stood, shows the view it showed, with the choices of
  each view as they were. The tests of the keys, of the Dock icon and of the window's smallest size are green as
  they are.
- `make cost-app WINDOW=1 MINUTES=2` runs, says the memory at its highest with the window open, and is red above
  the limit of D16. `make cost-app` without it is what it was.
- The pictures of Load and of Hogs are equal to those before this iteration, dark and light. The pointer over the
  chart shows the rule and the words as before, in the window tests that are there; what VoiceOver says of the
  chart is unchanged.

**All of it**

- No test waits for a fixed time: each waits for what it needs.
- `make check` is green on GitHub, with `make app trial` in the same run; and on the MacBook, where a session
  there builds it.

## For the Mac pass

A cloud session builds each command and adds its row to `docs/mac-pass.md`, as `AGENTS.md` says. What each must
show:

| | row of *What is made* | how | what it must show |
|---|---|---|---|
| M1 | 21, the memory with a window | on mains, the Mac used as usual: `make cost-app WINDOW=1 MINUTES=30` | `exit 0`. The line `memory` with its figure at its highest and at the end, not above the limit of D16. The result names both figures: they set that limit for good |
| M2 | 7, drawing steps nothing down | the same run, for an hour: `MINUTES=60`; then the lines that the app said, kept in the trial's folder | no line that the schedule gave way. The line `CPU`, with its own part and that of the tools, is named in the result |
| M3 | 12, the readings are on time under `.background` | on mains and then once on battery, with no window: `make cost-app MINUTES=30`, then the rows of the trial's record, read from `minute` after the app has ended | some 30 rows on mains, none longer than 66 seconds, and no time between two rows but for a sleep. On battery the rows are of 5 minutes, none longer than 330 seconds. Red: D10 says what the Mac pass does |
| M4 | 9, a wake starts no tool at once | as the row of the real sleep of plan 01, on battery, the lid closed for 10 minutes by the operator; the engine's lines and `pmset -g log` for that time | no reading of the services inside the sleep, and none in the first 15 seconds after the wake that a person made. The result says how many wakes in the background `pmset` shows, and whether the engine ran in any |
| M5 | 3, a slow `system_profiler` | `make health` and `make readings`, as their rows of plans 00 and 06 | the battery and the SSD have their values, and the time of each reading is named; none was stopped |
| M6 | 4 and 5, the hand-over and the end | `make trial; echo "exit $?"` | `exit 0`, the ten copies that took over each showed the load, and `The app has ended in order` |

## By the operator

- **The real app's memory.** After this iteration is installed: the window open for half an hour, each of the four
  views visited, then the window closed. The session reads, and changes nothing: `footprint` of the running
  Lantern with the window open, and again a minute after it is closed. It must show the first figure under the
  limit of D16, and the second within 10 MB of the app with no window (21 MB in the Mac pass).
- **D12 to D16** are the operator's word of 2026-12-31. The 90 MB of D16 is a guess until the Mac pass has a
  figure.

## Open

- **What holds the 35 MB between no window and a window, and why it grew by 6 MB in half an hour.** Row 21 gives
  the memory back at a close, and iteration 11 ended the one growth that was traced (the statements of Hogs). If
  M1 or the operator's reading still shows a figure that grows while the window stands open, that is a finding of
  the Mac pass, with `heap` or `vmmap` of the running app as its evidence.
- **How the 2.7% of a core, seen with the window in use, split** between drawing, the sorts of row 6, the chart of
  row 22 and the operator's own clicks. Only Time Profiler on the running app says; M2 gives the figure after this
  iteration.
- **Whether macOS lets the engine's tick run in a wake in the background on battery** (row 9). M4 says.
- **Whether `.background` keeps the ticks within their tolerance of 10%** (row 12). M3 says.
