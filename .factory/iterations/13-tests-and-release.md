# Iteration 13 — Tests, build and release · settled 2026-12-31

**The tests stop passing for the wrong reason and stop hanging without a name; the Makefile holds on any Mac and in
any folder; and the repo has what a first release needs: a licence, the version `1.0.0` in one place, a changelog, a
list of the steps of a release, and `make dmg`. It closes the findings R8 and R11 of the review of 2026-12-31.**

- **Where:** a cloud session, with GitHub's Mac as the compiler. The points that name the operator's Mac wait for the
  Mac pass (`docs/mac-pass.md`). **Needs on `main`:** 0 to 7 and 9 to 12. **After it:** 14.
- **Design:** nothing on screen changes. Four frames and one line of `docs/design/SPEC.md` (section 14, the sample
  data) get another label for the failing service: row 13 below.
- **The lines and files named here are those of `main` at `7715bde`.** Iterations 10, 11 and 12 came after it: find
  each place by its name, and go by what `main` says.

## What is made

| | what | closes |
|---|---|---|
| 1 | four tests that could pass wrongly, or hang without a limit, now fail in time and for the right reason | R8-3, R8-6, R8-7, R8-11 |
| 2 | names that say what a test holds: the scene tests no longer claim the frames, and the design's folder has one name in each test target and one in the Makefile | R8-8, R8-9 |
| 3 | the window tests run in a process of their own; a key or a click that does nothing ends its test at once, with its name; a pump of the main loop that ran long is said in the log; a stopped loop that reaches its cap is red with a reason | R8-1, R8-2, R8-10 |
| 4 | `make check-screen` runs the window tests on a Mac, on purpose; the tests of the drive and of the sensors are switched by what the Mac is, not by `CI`; the Xcode that `make check` is held to stands in one file | R8-4, R11-10 |
| 5 | how a start stands (the user's own, apart, or refused) is one function of `LanternKit` with a test for each case; GitHub starts the app on `main` too | R8-5 |
| 6 | a trial leaves no bundle behind, a trial's bundle started by hand without a folder of its own refuses to start, `make engine` keeps its record in `.build/` unless told otherwise, and `make trial` waits for any load, whatever its word | R11-7, R11-9 |
| 7 | the data folder is named by the bundle identifier (D12) | R11-8 |
| 8 | `make` stops in a translated shell, with the words that say how to start it; `make app` proves that its program is for Apple silicon | R11-4 |
| 9 | every path in the Makefile is quoted, and GitHub's run does its whole check in a folder whose name has a space | R11-5 |
| 10 | `LICENSE` at the root: MIT | R11-1 |
| 11 | the version `1.0.0`, in one place that the bundle, the `.dmg` and the tag read; `CHANGELOG.md`; `docs/release.md`, the steps of a release | R11-2 |
| 12 | `make dmg`: `Lantern.app`, signed ad hoc, in a disk image for GitHub's releases, built by GitHub's run on every push so that it is known to build | R11-2, the operator's word of 2026-12-31 |
| 13 | the label of the operator's own failing service is out of every tracked file: `com.acme.notebook-autocommit` stands in its place; `.gitignore` covers two more local files | R11-11 |
| 14 | `AGENTS.md` says what changed (the new targets, the rule of `make engine`, the rule of the live tests), and `docs/mac-pass.md` has a row for each proof that needs the operator's Mac | |

Placed elsewhere, and not built here: **R11-3** (the hardened runtime) is mended in iteration 11, as R1-1.
**R11-6** (the README) and **R11-12** (`probe.yml` and `docs/probes`) are left to iteration 18, the docs.

## Decisions

| | decision | by |
|---|---|---|
| D1 | the licence is MIT. The holder is `the Lantern authors`, the year 2026 | operator |
| D2 | one licence for the whole repo, the design with its icons, tokens and frames included. Yes | operator, 2026-12-31 |
| D3 | the version is `1.0.0`. It stands once, in `Sources/app/Info.plist`, as `CFBundleShortVersionString`; `CFBundleVersion` carries the same three numbers. The Makefile reads it from there (`plutil -extract`), for the name of the `.dmg` and for `make version`, which prints it. The tag is `v` and that | operator (the number), agent (the place) |
| D4 | `make app` also writes the commit it was built from into the bundle's `Info.plist`, as `LanternCommit`: the short hash, with `+` after it when the tree had changes. Without git the key is left out. So an installed app can be held against a tag | agent |
| D5 | `make dmg` makes `.build/Lantern-<version>.dmg` from the bundle of `make app`: the image holds `Lantern.app` and a link to `/Applications`, and nothing else. Signed ad hoc, as the bundle is: no Apple Developer membership, no notarisation. The image itself is not signed. It writes only into `.build/`. Where it mounts the image to look into it, it mounts it read-only, out of sight (`-nobrowse`), at a point under `.build/`, and takes it off again however it ends | operator (ad hoc, no notarisation), agent (the rest) |
| D6 | GitHub's run builds the `.dmg` on every push, `main` too, and prints its size and its SHA-256. It keeps no file: the image of a release is built on the operator's MacBook, from the tagged commit | agent |
| D7 | the tag and the release are not made by this iteration, and by no cloud session: `docs/release.md` says how, and the operator's MacBook does it | operator |
| D8 | the window tests stay switched by `CI`: on a Mac in use they open in front of the user and take the keyboard. `make check-screen` sets `CI` for its one run, and is no part of `make check` | agent |
| D9 | the tests of the drive and of the sensors are skipped on a virtual Mac (`kern.hv_vmm_present` is 1), not while `CI` is set. Where that key does not tell on GitHub's Mac, they are skipped by what the reading itself answers. The rule in `AGENTS.md` is reworded to match | agent |
| D10 | the Xcode that `make check` is held to stands in `.xcode-version`, `27.3`. The workflow reads it, and `make check` says in one line, not in red, when the Xcode in use is another | agent |
| D11 | a pump of the main loop that took more than twice its time is said in the log, with the test's name. It is no Issue: a slow Mac is no failure | agent |
| D12 | the data folder becomes `~/Library/Application Support/io.github.alxb1t.lantern`. No code moves the old folder: the app writes inside its own data folder and nowhere else. The operator moves theirs once by hand, with Lantern quit. Now, while one Mac holds data; after a release it needs a migration in code | operator, 2026-12-31 |
| D13 | a bundle whose identifier ends in `.trial` and that has no `LANTERN_FOLDER` refuses to start, with a line on standard error and exit code 1. Iteration 11 made one function that says whether a start stands apart (its D8, for R1-10): this is a third answer of that function, not a second rule beside it | agent |
| D14 | `make engine` keeps its record in `.build/engine/`. `make engine LANTERN_FOLDER=…` names another, the app's own too, by its full path. The sentence of `AGENTS.md` that says it writes into the app's is changed | agent |
| D15 | `make trial` waits for a line that begins `Lantern, ` and is not `Lantern, no data yet`. Iteration 10 kept the three words of the label and left this to here (its D13) | agent |
| D16 | the pump of a pretend key or click ends early only if GitHub's Mac shows that steady: the window tests green in three runs in a row on one commit. Else the pump keeps its full time, the comment above it says what was tried, and R8-10 is closed as refused with that reason | agent |
| D17 | the scene tests of Disk and Health are renamed to what they hold: the pretend scene against the table in the test. For Disk a new test reads the rows of the frames, as `WindowContentTests` does, where no plan stands against the frame. For Health and Hogs the plans differ from the frames (the table *As decided* in `docs/mac-pass.md`), so no test holds their words to a frame | agent |
| D18 | the design's folder is not moved here. One name for it in each test target and one in the Makefile make the move of iteration 18 three lines | agent |
| D19 | in `docs/mac-pass.md` the commands and results that named the operator's service name `com.acme.notebook-autocommit` instead, and one line above the table says that the label on the Mac of the pass was another. The row of *As decided* that set the two labels against each other is brought up to date, or goes when no difference is left | agent |
| D20 | the history of git keeps the old label, and the `Claude-Session:` lines of its commit messages. It is left as it is; to rewrite it changes every commit of a public repo | operator, 2026-12-31 |
| D21 | the real `MacNoticeCenter`, `MacLoginItems`, `MacFolderChooser` and `MacFileActions` stay without a test of their own: each is a few lines that hand a question to macOS, and a test of them would ask the real Mac to act. The rows of the Mac pass prove them | agent |
| D22 | the list of a release lives in `docs/release.md`. Iteration 18 may fold it into the new docs; it loses no step | agent |

## The findings

Each as the review of 2026-12-31 has it, checked against `main` at `7715bde`. *Confirmed* and *plausible* are the
verdicts of the review's second reader. **A plausible finding is shown first: where it cannot be shown, its mend is
left out, and the report says why.**

### R8-1 · the window tests fill their minute, and a lost key is not named · plausible

- **Where:** `Tests/LanternLookTests/DiskWindowTests.swift`: `DiskTrial.send` (41 to 58) and
  `theKeyboardStaysOnRescanWhileAScanRuns` (192 to 224). `Tests/LanternLookTests/LanternWindowTests.swift`:
  `inOwnLoop` (909 to 917).
- **What:** `send` does a thing again and again until it has had its effect. At its limit of 8 seconds it records an
  Issue and returns, so the test goes on. `theKeyboardStaysOnRescanWhileAScanRuns` has six of them, a wait of up to
  5.1 s and three sleeps of 200 ms: about 56 s at worst, of a limit of 60. `inOwnLoop` runs the main loop from inside
  the test and ends by the wall clock; the time limit of a test cannot end a body that is inside it.
- **What is shown:** the run on `c6e35ae` of 2026-12-31, first try. The test failed after 73.7 s with one Issue, the
  time limit; no `does nothing` of `send` is in the log, so no key ran to its 8 seconds. The run of the look target
  took 178 s there and 88 s on the second try, where the test passed in 3.5 s. The two test targets ran apart, each
  in its own process: the window tests share a process with the other tests of `LanternLookTests`, about 118, and
  with none of `LanternKitTests`.
- **What is not shown:** where the 73 seconds went. Iteration 10 made this one test steady: read what it found, in
  its plan and its merge, before anything here. This iteration does not claim the cause. It builds what names the
  cause the next time.
- **After it:** a wait that runs out ends its test there, with the name of the key or the click that did nothing:
  for `send`, within its 8 seconds. A pump that took more than twice its time is said in the log (D11). Iteration 10
  was to build both for the Disk tests: they are checked on `main`, left as they are where they hold, and brought to
  every helper of the window tests that waits the same way. The window tests run in a process of their own (R8-2).

### R8-2 · after AppKit stops the main loop, the rest of the tests run inside an exit · confirmed

- **Where:** `Tests/LanternLookTests/LanternWindowTests.swift`, `keepTheTestsGoing` (15 to 30); `Makefile`, `tests`
  (26 to 30).
- **What:** when a window test makes AppKit stop the main loop, Swift's own `main` returns and calls `exit(0)`. An
  `atexit` handler then starts the loop again from inside the exit, up to 1,000 times, and every test of the look
  target that follows runs in a process that is half ended. It tells this exit from a real one by a word in a line
  of the stack. On GitHub it happens in every run: 30 and 41 times in the two runs on `c6e35ae`. It is a workaround on
  purpose, and the count of runs begun and ended in the Makefile catches a silent end.
- **After it:** `make check` runs the tests in two steps: all but the suite `OnScreen`, then `OnScreen` alone
  (`swift test --skip-build --skip …`, then `--filter …`), so that a stopped loop can touch window tests only. Both
  write to `.build/tests.txt`, and as many runs end as began, over both. No test is lost: the counts of the runs add
  up to what one step gave, and the report has the numbers. No other test may match the filter by its name. When the
  handler reaches its cap it prints a line that begins with `error:`, and `make check` is red on that line.

### R8-3 · `whileAScanRunsRescanDoesNothing` passes when its one click never arrives · confirmed

- **Where:** `Tests/LanternLookTests/DiskWindowTests.swift:128` to 141; `RescanButton` in
  `Sources/LanternLook/ViewContent.swift`.
- **What:** the test clicks `Rescan` once, at once after the window is made, then shows by a click on another
  control that clicks arrive, then expects no `.rescan`. The first clicks on a new window can be lost: the test
  beside it sends the same click again and again for that reason. A lost click and a refused click look the same.
- **After it:** `Rescan` is clicked again after the click on `Size` has had its effect, and only then no `.rescan`
  is expected. Shown once, and said in the report: with `.disabled(isScanning)` taken out of `RescanButton` the test
  fails; then the line is put back.

### R8-4 · no machine runs all the tests · confirmed

- **Where:** `Tests/LanternLookTests/OnScreen.swift:6` to 9; `Tests/LanternKitTests/LiveReadingsTests.swift:10`,
  113, 133, 153.
- **What:** the 81 window tests run only where `CI` is set. The live tests of the drive and of the sensors are
  skipped while `CI` is set. So `make check` on a Mac never sends a click or a key through a window, and GitHub never
  reads a real drive or sensor. It is by decision, and each pushed commit gets both halves, on two machines.
- **After it:** `make check-screen` builds and runs the suite `OnScreen` on the Mac it is typed on, with `CI` set for
  that run alone (D8). It says before it starts that windows will open and take the keyboard. `docs/release.md`
  names it as a step. The drive and the sensors follow D9: see R11-10.

### R8-5 · the start of the real app has no test · confirmed

- **Where:** `Sources/app/main.swift:26` to 32; `Sources/LanternLook/LanternApp.swift`,
  `applicationDidFinishLaunching`; `.github/workflows/check.yml:24` to 25.
- **What:** `let isApart = copy == nil || environment[LANTERN_FOLDER] != nil` chooses between the real notifications
  and login items and the ones that touch nothing. No test holds it: turned round, all tests pass. No test starts
  `applicationDidFinishLaunching`. `make trial` does start the app, but it is no part of `make check`, and the
  workflow leaves it out on `main`: the commit that is released is started by no check.
- **After it:** the choice is the function that iteration 11 made for R1-10 (its D8): given the bundle identifier
  and the environment, it answers one of three, the user's own, apart, or refused (D13). A test holds each case, and
  one holds that the user's own start gets the real notifications and login items and a start apart gets the ones
  that touch nothing. `main.swift` only asks it. The step `make app trial` of the workflow runs on every push,
  `main` too. The pictures in the log stay for branches only. The adaptors follow D21.

### R8-6 · four tests wait without a time limit · confirmed

- **Where:** `Tests/LanternKitTests/AppEngineTests.swift:45` (`anEngineThatIsRefusedLeavesTheAppWithoutData`) and
  75 (`whenTheAppEndsSoDoesTheEngine`); `EngineAnswerTests.swift:102` (`eachChangeIsToldToWhoListens`);
  `WindowMemoryTests.swift:86` (`aDragIsWrittenWhenItIsOverAndNotAtEachStep`).
- **What:** each polls or reads a stream until a state comes, with a bare `@Test`. When the state never comes the
  test does not fail: the run goes on until GitHub ends the job, and locally `make check` never returns.
- **After it:** each of the four has `.timeLimit(.minutes(1))`. A search finds no other test that waits in a loop or
  on a stream without one; what it finds gets the limit too.

### R8-7 · `aDiskThatHangsHoldsUpNoOther` checks half of what it says · confirmed

- **Where:** `Tests/LanternKitTests/EngineFreeSpaceTests.swift:88` to 112.
- **What:** its comment says that a question of the disk that never ends is not asked again and holds up no other
  reading. The body has no expectation and no count: it only waits for three rows. The free space is asked through
  `Asker`, whose rule is counted for other readers in `HangingReadingTests`; here nothing counts.
- **After it:** the hanging reader of the test counts its questions, and the test expects one, in the round that
  gave the three rows.

### R8-8 · scene tests named after the frames compare with figures typed into the test · confirmed

- **Where:** `Tests/LanternKitTests/DiskSceneTests.swift:6` (`thePretendScenesSayWhatTheirFramesSay`);
  `HealthSceneTests.swift:14` (`thePretendYearHasTheFiguresOfTheFrames`) and 47
  (`thePretendHealthScenesSayWhatTheirFramesSay`).
- **What:** they hold the pretend scenes against literals in the test and open no file of the design. A figure
  changed in a frame of Disk or Health fails no test. The names promise more than the tests hold.
- **After it:** D17. Every test of the two files whose name says `frame` either reads the frame or has a name that
  does not say so.

### R8-9 · the design's folder is written out in 17 places of 13 test files and twice in the Makefile · confirmed

- **Where:** `"docs/design/…"` after `packageFolder` in `Tests/LanternLookTests` (`TokenTests`, `TrendDrawingTests`
  twice, `RowChartDrawingTests`, `DayChartDrawingTests`, `DesignDrawing`, `DiskDrawingTests` twice,
  `SignDrawingTests`, `HourChartDrawingTests` twice, `LanternDrawingTests`) and in `Tests/LanternKitTests`
  (`PopoverContentTests`, `SettingsSceneTests`, `WindowContentTests`, `LoadContentTests` twice). `Makefile:37`
  (`APP_ICON`), 162 (`FRAME`) and the words of line 165.
- **What:** the design is to move to `design/` in iteration 18. As it is, the move touches 13 test files and the
  Makefile. The readers are sound: each throws on a missing file.
- **After it:** `designFolder` stands once beside each `packageFolder`, and the 17 places use it. The Makefile has
  one `DESIGN := docs/design`, used by the icon, the frame and its words. `git grep '"docs/design'` finds the two
  definitions and nothing else in `Tests`. The folder stays where it is (D18).

### R8-10 · each pretend key costs a fixed 0.2 s and each click on a control 0.5 s · confirmed

- **Where:** `Tests/LanternLookTests/LanternWindowTests.swift`: the click on a control (894), `inOwnLoop` (909),
  `press` (943); `SettingsWindowTests.swift:114` and 131.
- **What:** the pump always runs its full time, whether the event was handled in 2 ms or not at all. It is on
  purpose: what AppKit does late for a click or a key must fall into this loop. It costs time on GitHub only.
- **After it:** D16. The report has the seconds of the window tests before and after, from GitHub's logs.

### R8-11 · `Trial.end()` removes the folder of an engine that it has cancelled and not awaited · confirmed

- **Where:** `Tests/LanternLookTests/LanternWindowTests.swift:142` to 146. The same shape may stand in the `end()`
  of `DockTests`, `NoticeWindowTests` and `SettingsWindowTests`.
- **What:** `end()` cancels the engine's task, closes the window and removes the folder, without waiting for the
  task. The engine holds an open record there and lives until the trial is let go: the folder is removed under an
  open record.
- **After it:** `end()` waits for the task, and the record is closed, before the folder goes. Each `end()` of the
  window tests is looked at and holds the same.

### R11-1 · the public repo has no licence · confirmed

- **Where:** the root of the repo; `README.md`.
- **What:** no `LICENSE` is tracked and no file names one. Without it all rights stay with the author: a stranger
  may read and fork on GitHub, and nothing more, while the README tells them to run `make app`.
- **After it:** `LICENSE` at the root has the text of the MIT licence, with `Copyright (c) 2026 the Lantern authors`
  (D1). The README of today names it in one line; iteration 18 rewrites the README and keeps that line. After the
  merge, `gh api "repos/{owner}/{repo}/license" --jq .license.spdx_id` answers `MIT`.

### R11-2 · the version is set by hand in one plist and tied to nothing · confirmed

- **Where:** `Sources/app/Info.plist:21` to 24; `Makefile:45`; `Tests/LanternLookTests/AppBundleTests.swift`;
  `.factory/iterations/08-test-together.md:18`, 27 and 56; `.github/workflows/check.yml:24`.
- **What:** `CFBundleShortVersionString` is `1.0` and `CFBundleVersion` is `1`. `make app` replaces the identifier
  alone, and the test of the bundle does not look at the version. No changelog, and the only written way to a tag
  still says `v0.1.0`. Two releases would both say `1.0 (1)` in Finder, and a report could not name its version.
- **After it:** D3 and D4. A test holds that both keys of `Sources/app/Info.plist` are the same three numbers, and
  that the newest entry of `CHANGELOG.md` is that version. `make trial` holds the bundle it built against the plist.
  `CHANGELOG.md` at the root has the entry `1.0.0`: what the first version does, in a few lines taken from the
  brief; its day is written at the tag. `docs/release.md` has the steps in order: `main` green on GitHub at the
  commit; `make check` and `make check-screen` green on the MacBook; the day in the changelog; `make dmg`, and the
  image tried as a download; the tag `v<version>` on that commit, pushed; the run on the tag awaited, and started
  again when GitHub cancelled it; then the release with the image and its SHA-256, on the operator's word. Plan 08
  names the tag `v1.0.0` where it still says `v0.1.0`, and its D4 says that a `.dmg` is offered, signed ad hoc.

### R11-4 · `make` from a translated shell builds and runs everything translated · plausible

- **Where:** `Makefile:40` and 43, and every `swift run`; `Sources/LanternKit/SystemToolRunner.swift`.
- **What:** no recipe names an architecture. Below a shell for Intel, `system_profiler` runs translated and answers
  as an Intel Mac, so the battery reads `not available`: that was seen on the operator's Mac (`docs/sources.md`,
  *Tried in code*; `docs/mac-pass.md`, the row of the health). Likely, and not seen: `make app` from such a shell
  gives a Lantern for Intel alone, which then runs translated at every start.
- **Show first:** the half that was seen is reason enough for the stop. For the other half, try once on the branch
  whether GitHub's Mac has Rosetta (`arch -x86_64 /usr/bin/true`); where it has, a step shows what
  `arch -x86_64 make app` gives, and is taken out again. Where it has not, the row of the Mac pass shows it.
- **After it:** `make`, started where `sysctl -n sysctl.proc_translated` answers 1, stops before any recipe, with
  `start make from a native shell: arch -arm64 make …`. On Linux, where the key is unknown, it goes on: `make frame`
  works in a cloud session as before. `make app` is red when `lipo -archs` of the program in the bundle does not
  name `arm64`.

### R11-5 · the Makefile breaks in a folder whose path has a space · confirmed

- **Where:** `Makefile:27` and 28 (`$(TESTS_SAID)`), 166 (`$(FRAMES)`), 183, 184, 188 and 193 (`$(PICTURES)`), and
  `"file://$(CURDIR)/$(FRAME)"` on 170.
- **What:** these paths begin with `$(CURDIR)` and are used without quotes. In a clone at
  `/Users/x/My Projects/lantern`, `tee` writes the tests' output into a new file `/Users/x/My`, fails on the second
  name, and the step is red though every test passed. `make pictures` makes a folder of that name outside the repo.
  `app` and `trial` quote every path and are sound.
- **After it:** every use is quoted, those of `$(DISK)` too, for evenness. GitHub's run checks the repo out into a
  folder whose name has a space and does all its steps there: that is the lasting proof, for `make check`,
  `make pictures-in-log`, `make app trial` and `make dmg`. `make frame` is shown once by the cloud session itself,
  in a copy of the repo in such a folder, and the report has its output. If the toolchain itself fails on the space,
  beyond the reach of the Makefile, the run goes back to a plain folder and the report says what failed.

### R11-7 · the trial's bundle stays, and started by hand it is a full Lantern on the real data · confirmed

- **Where:** `Makefile`, `trial` (63 to 91), `cost-app` (137 to 145) and `engine` (124 to 125);
  `Sources/app/main.swift:26`; `Sources/engine/main.swift:9`; `Sources/LanternKit/DataFolder.swift:21` to 23.
- **What:** a trial stands apart only through `LANTERN_FOLDER`, which `make trial` sets. Its own identifier gives it
  no folder of its own. `make trial` and `make cost-app` leave `.build/trial/Lantern.app`. Opened by hand, it takes
  the app's own record, which is locked for one engine; the real Lantern, started next, finds it in use and goes on
  without data. `make engine` without the variable does the same.
- **After it:** `trial` and `cost-app` remove `.build/trial/Lantern.app` when they end, however they end; the record
  of `cost-app` stays, as its comment says. The last line of `make trial` is red when the bundle is still there. A
  trial's bundle without a folder of its own refuses to start (D13), and a test holds it. `make engine` follows D14.

### R11-8 · the data folder is named `Lantern`, not by the bundle identifier · plausible

- **Where:** `Sources/LanternKit/DataFolder.swift:22`; `Tests/LanternKitTests/OwnFolderTests.swift:16`, 71, 113, 148.
- **What:** the folder is `~/Library/Application Support/Lantern`, after the name on screen. The identifier is the
  app's alone; the word is not. Another Mac app is called Lantern. Where it keeps its files was given from memory,
  and not checked.
- **Show first:** from that app's own public source or its notes on removal, whether it writes into
  `~/Library/Application Support/Lantern`. The report says what was found, and where.
- **After it:** D12, which the operator settled as yes, whatever the search shows: the folder is named by the identifier, in one place that the app
  and the tests read; the tests of `OwnFolderTests` hold the new path; `AGENTS.md` and the comments name it.

### R11-9 · `make trial` waits for three words of the icon's label · confirmed

- **Where:** `Makefile:69`; `Sources/LanternKit/MenuBarIcon.swift`, `label`.
- **What:** `shows()` greps the trial's standard error for `load calm`, `load busy` or `overloaded`. The words live
  in two places, and nothing holds them together: a label with another word makes the trial wait a minute and fail,
  though the app is sound.
- **After it:** D15.

### R11-10 · `make check` is held to one Xcode in one workflow line, and live tests are switched by `CI` · confirmed

- **Where:** `.github/workflows/check.yml:17`; `Makefile:14` and 17;
  `Tests/LanternKitTests/LiveReadingsTests.swift:10`, 113, 133, 153.
- **What:** Xcode 27.3 is named only in the workflow. `make check` lints with `--strict` and builds with warnings as
  errors, and both change with the toolchain: on a later Xcode an untouched tree may be red. The tests of the drive
  and of the sensors are skipped by `CI`: a virtual Mac without `CI` fails `drive()`, which requires an SSD.
- **After it:** D10 and D9. On GitHub the three tests are still skipped, each with a reason that names the Mac and
  not GitHub. A line for the README of iteration 18: `make check` is held to the Xcode of `.xcode-version`, and
  `make app` needs Xcode 27 only.

### R11-11 · tracked files name a service of the operator's · confirmed

- **Where:** the 14 lines in 9 files that `git grep -n 'alxb1t[.]notebook'` finds: `docs/design/html/hogs-services`
  and `component-row`, each dark and light; `docs/design/SPEC.md:859`; `docs/sources.md:123`; `docs/mac-pass.md`,
  five lines; `.factory/brief.md:137`. And `.gitignore`.
- **What:** `AGENTS.md`: write nothing about the operator beyond what it needs. The code and the pictures already
  say `com.acme.notebook-autocommit` (`Sources/LanternPretend/PretendHogsServicesScene.swift`). `.gitignore` covers
  the record and its two side files, but not `.claude/settings.local.json` nor `*.db-journal`, the mode the record
  uses while it is brought to a new version.
- **After it:** the grep above finds nothing in the tree. Each place says `com.acme.notebook-autocommit`, the name of
  its file in the frames too; the brief and `docs/sources.md` say that the operator's Mac has such a failing service
  without its label. `docs/mac-pass.md` follows D19. The pictures of `hogs-services` and `component-row` are drawn
  again and set beside their frames: the label is the same in both. `.gitignore` has the two lines. The history
  follows D20.

## Facts

- Swift runs each of the two test targets in a process of its own: GitHub's log of a run has two runs, 199 tests in
  7 suites and 834 in 5 (`c6e35ae`, 2026-12-31).
- `make check` on a Mac skips the suite `OnScreen`; GitHub runs it. Of its 81 tests none ran on the operator's Mac.
- A cloud session cannot push a tag, and cannot fetch a file that a run keeps: `AGENTS.md`, *In a cloud session*.
- The bundle is signed ad hoc. macOS refuses the first start of a downloaded copy, and the user allows it in System
  Settings, Privacy & Security. The operator has chosen that over a paid membership.
- The hardened runtime is in the signature since iteration 11: the bundle in the `.dmg` carries it.
- The workflows give `contents: read` only, pin their actions by commit, and start on a push: nothing of that
  changes.
- `make frame` and `make pictures-from-log` run on Linux, in a cloud session: what the Makefile reads from the Mac
  (`plutil`, `sysctl`) must leave them working there.
- The app shows its version nowhere on screen: Finder's Get Info and the bundle's `Info.plist` say it.
- The operator's Mac holds a data folder under the old name, with the record of the days since 2026-12-31.

## In this order

The conductor turns this into its phases; the order below ends green at each step.

| | phase | rows |
|---|---|---|
| 1 | the tests that passed wrongly or hung, and the names | 1, 2 |
| 2 | the window tests by themselves, `make check-screen`, the live tests by what the Mac is, `.xcode-version` | 3, 4 |
| 3 | how a start stands, the trial that leaves nothing, `make engine`, the data folder's name | 5, 6, 7 |
| 4 | the Makefile on any Mac and in any folder: the translated shell, the quotes, GitHub's run in a folder with a space | 8, 9 |
| 5 | the release: the licence, the version, the changelog, the steps, `make dmg`, the label, `.gitignore`, `AGENTS.md` | 10 to 14 |

## Done when

- `whileAScanRunsRescanDoesNothing` fails when the button no longer refuses, and the report says that it was seen
  to fail.
- The four tests of R8-6 have a time limit, and no test waits in a loop or on a stream without one.
- `aDiskThatHangsHoldsUpNoOther` expects one question to the disk that hangs.
- Each `end()` of the window tests waits for its engine and closes the record before the folder goes.
- No test of `DiskSceneTests` or `HealthSceneTests` names a frame that it does not read. A test of Disk reads the
  rows of the frames.
- `git grep '"docs/design'` finds one definition in each test target and none besides in `Tests`; the Makefile
  names the folder once.
- GitHub's log shows the window tests as a run of their own, after the others, and as many runs ended as began. The
  count of tests over all runs is no smaller than before the split, and the report has both numbers.
- A `send` that has no effect ends its test within its 8 seconds, with the name of the step: a test of the helper
  proves it, or a step shown once and named in the report.
- `make check-screen` exists and runs only the suite `OnScreen`, with `CI` set by itself. GitHub's run is green with
  the three live tests of the drive and the sensors skipped for the Mac's sake, not for `CI`.
- `.xcode-version` says `27.3`, and the workflow takes its Xcode from it.
- A test for each of the three ways a start stands. `Sources/app/main.swift` holds no rule of its own.
- GitHub's run on `main` starts the app: `The app has ended in order` is in its log.
- After `make trial`, `.build/trial/Lantern.app` is gone, and the target is red when it is not.
- A bundle with the trial's identifier and no `LANTERN_FOLDER` ends with exit code 1 and a line that says why: a
  test of the rule proves it.
- `make trial` passes with the icon's words of today, and a test or the report shows that it waits for no single
  word of them.
- The data folder is named by the identifier, and `OwnFolderTests` holds it.
- GitHub's run is green in a folder whose name has a space.
- `make`, where the shell is translated, stops with the words that say how to start it; on Linux `make frame` still
  draws a frame. `make app` is red for a program that is not for `arm64`.
- `LICENSE` is at the root, and GitHub names the licence `MIT`.
- A test holds the two version keys of `Sources/app/Info.plist` to `1.0.0` and the newest entry of `CHANGELOG.md` to
  the same. `make version` prints `1.0.0`.
- GitHub's run builds `Lantern-1.0.0.dmg`, and its log has the size and the SHA-256. The app inside passes
  `codesign --verify --strict`, says `1.0.0`, and nothing stays mounted.
- `docs/release.md` has the steps of a release, and names what only the operator's MacBook does.
- `git grep -n 'alxb1t[.]notebook'` finds nothing. The pictures of `hogs-services` and `component-row`, dark and
  light, show the same label as their frames.
- `.gitignore` covers `.claude/settings.local.json` and `*.db-journal`.
- `AGENTS.md` names `make dmg`, `make check-screen`, `make version`, the folder of `make engine`, and the rule of the
  live tests as they now are.
- `docs/mac-pass.md` has the rows below.
- GitHub's run is green on the branch and on the merge. `make check` cannot run in the cloud session.

## For the Mac pass

Rows for `docs/mac-pass.md`, each with its command and what it must show. The cloud session writes them; it runs
none.

| point | command, in short | what it must show |
|---|---|---|
| `make check` is green on the operator's Mac, with the drive and the sensors read | `make check`, then the lines of `drive()`, `temperatures()` and `theDegreesOfTheCores()` in `.build/tests.txt` | `exit 0`; the three are run and passed, none skipped |
| the window tests on a real screen. **By the operator:** the windows open in front and take the keyboard for some minutes | `make check-screen` | every test of `OnScreen` passed; none skipped |
| the bundle says its version and its commit, and is for Apple silicon | `make app`, then `plutil -extract` of the two version keys and of `LanternCommit`, and `lipo -archs` of the program | `1.0.0` twice, the short hash of `HEAD`, `arm64` |
| a translated shell is refused | `arch -x86_64 make app; echo "exit $?"` | the words `start make from a native shell`, and no build |
| a trial leaves no bundle | `make trial; ls .build/trial` | `The app has ended in order`, and no `Lantern.app` |
| `make engine` keeps to `.build/` | `make engine` for two minutes, ended with Ctrl-C; then the times of the files in the app's own data folder | a record in `.build/engine/`; no file of the app's folder is newer than the start |
| the `.dmg` builds here | `make dmg`, then `hdiutil verify` and `shasum -a 256` of the image | `.build/Lantern-1.0.0.dmg`, verified; nothing left mounted (`hdiutil info`) |
| the downloaded `.dmg`. **By the operator:** it installs, and answers a prompt of macOS | the image fetched with a browser from a draft of the release, opened, `Lantern` moved to Applications and started | macOS refuses the first start; after `Open Anyway` in System Settings, Privacy & Security, the lantern is in the menu bar with the load |
| the signature of the installed app | `codesign -dv --verbose=2 /Applications/Lantern.app`, and the two keys of its `Info.plist` | ad hoc, with the hardened runtime; the version `1.0.0` and the commit of the tag |
| with D12: the data folder under its new name. **By the operator:** Lantern is quit, the folder is moved, Lantern is started | `mv` of the old folder to the new name, then `ls` of both | the record, the settings and the place of the window are in the new folder, and the history of the days before is in Load |

## Left to other iterations

- **Iteration 11:** R11-3, the hardened runtime, as R1-1.
- **Iteration 18:** R11-6, the README: what a Mac needs, to install from source and from the `.dmg` with the way to
  allow it, to update, to remove with all that Lantern leaves, the licence in a line, the Xcode of `.xcode-version`.
  R11-12: `probe.yml` goes with `docs/probes`, the row of `AGENTS.md` and the three rows of the cloud-trial skill.
  The move of the design's folder. `docs/release.md` folded into the new docs, or linked.

## Open

- Whether GitHub's Mac has Rosetta: without it the second half of R11-4 is seen on the operator's Mac only.
- Whether the run still ends inside its 20 minutes with the window tests apart, the app started on `main` and the
  `.dmg` built. A run that comes near gets 30, and the report says so.
- Whether `kern.hv_vmm_present` is 1 on GitHub's Mac: D9 names the way on where it is not.
- Whether macOS keeps the login item and the allowed folders when a new build, signed ad hoc, replaces the old one
  in Applications. The Mac pass shows it, and the README of iteration 18 says what was seen.
- A line in Settings that says the version is not made here: it is a new thing on screen, and waits for the
  operator's word.
