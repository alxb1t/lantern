# Testing

**A change is done when `make check` is green.** GitHub runs it on each push, on a Mac that is not the developer's.
What only a real Mac can prove is tried on one with the skill `/mac-pass`. A new kind of check becomes a part of
`make check`.

## What the tests show

| claim | shown by |
|---|---|
| each push is checked on a Mac at GitHub: the format, a build with warnings as errors, and the tests | `.github/workflows/check.yml`, `Makefile` |
| the tests give the app a pretend Mac, so that a failing battery or a crash loop can be tried | `Sources/LanternPretend/PretendMac.swift` |
| a reading that hangs holds up no other | `aBatteryThatHangsHoldsUpNoOther`, `aDiskThatHangsHoldsUpNoOther`, `aPrintThatHangsHoldsUpNoOther` |
| a load that cannot be read, or a row that cannot be written, is said on screen | `aLoadThatHangsIsNoData`, `aRowThatIsNotWrittenIsSaidUntilOneIsWritten` |
| a night asleep is a gap in the record, not a row of zeros | `aNightAsleepIsAGapInTheRecord` |
| a file that is no record, or one of a newer Lantern, is left as it is, and rows that cannot be true do not stop it | `theEngineStartsOnARecordWithRowsThatCannotBeTrue`, `aFileThatIsNoRecordIsRefusedAndLeftAsItIs`, `aRecordOfANewerVersionIsRefusedAndLeftAsItIs` |
| when Lantern itself costs too much, it reads less often | `aBusyDayWithDearToolsGivesWayInItsOrderAndComesBack` |

What shows that it only reads is in [security.md](security.md).

## make check

It runs four steps in this order, stops at the first red one, and changes no file in git.

| step | command | what is red |
|---|---|---|
| `toolchain` | `make toolchain` | nothing: it says when another Xcode is in use than that of `.xcode-version` |
| `format` | `make format` | `swift format lint --strict`; `swift format --in-place --recursive Package.swift Sources Tests` repairs |
| `build` | `make build` | a warning or an error, in the sources or the tests |
| `tests` | `make tests` | a failed test, a run that ends half way, a hang, or a test target that did not run |

The tests run in three runs: `LanternKitTests` and `LanternLookTests` without the window tests, and then the window
tests alone. Each of the two steps is ended after 600 s (`TESTS_LIMIT`), with the stack of each thread printed. A test
that asks for it has a `.timeLimit` of its own.

## The tests

| what | where | notes |
|---|---|---|
| tests of `LanternKit`, `LanternTools` and of the repo itself | `Tests/LanternKitTests/` | a file is named for what it tests |
| tests of `LanternLook` and `LanternOutside` | `Tests/LanternLookTests/` | among them those that show a window |
| the window tests | the suite `OnScreen`, `Tests/LanternLookTests/OnScreen.swift` | one after the other, and only where `CI` is set |
| tests of the real Mac | files and suites with `Live` in their name | they only read, and check the shape of a reading, never a figure |

- `make check` leaves the window tests out on a Mac where `CI` is not set. `make check-screen` runs them there: windows
  open and take the keyboard for some minutes.
- GitHub's Mac is virtual: it has no SSD that is listed and no sensors, so the `Live` tests of the drive and the
  degrees are skipped there, and say why (`Tests/LanternKitTests/LiveReadingsTests.swift`).

## The pretend Mac

A test gives the readings; it does not take them from the Mac it runs on.

| for | use | in |
|---|---|---|
| all the readers | `Mac.pretend(…)`, and `PretendReader` for one of them | `Sources/LanternPretend/PretendMac.swift` |
| time, sleeps and waits | `PretendTime` | `Sources/LanternPretend/PretendTime.swift` |
| the three tools | `PretendToolRunner` | `Sources/LanternPretend/PretendToolRunner.swift` |
| what acts outside | `Outside.pretend(…)` | `Sources/LanternPretend/PretendOutside.swift` |
| folders of a scan | `PretendFolderScanner` | `Sources/LanternPretend/PretendFolderScanner.swift` |
| a state of a screen with the figures of its frame | a scene: `LoadScene`, `HogsScene`, `DiskScene`, `HealthScene`, `PopoverScene`, `SettingsScene`, `NoticeScene` | `Sources/LanternPretend/` |

A test takes a folder of its own for the data (`Tests/LanternKitTests/TemporaryFolder.swift`). Names in it are made up,
such as `com.acme.loom`.

## Time in a test

**A test never counts on a fast machine.** It waits for what it needs, not for a fixed time.

| to | use | shown by |
|---|---|---|
| let the engine's time pass | `PretendTime`: the test gives the time | `Sources/LanternPretend/PretendTime.swift` |
| wait for what a session shows | `Shown`, and `wait(within:until:)` for anything else | `Tests/LanternKitTests/Shown.swift` |
| wait in a window test | `tryUntil` and `wait(for:)`: each has a limit and a name, and says what there was | `Tests/LanternLookTests/TrialPump.swift` |
| wait without an end | give the test a `.timeLimit` | `Tests/LanternKitTests/Yield.swift` |

- A test that holds its thread while it waits for work on `DispatchQueue.global()` or in a `Task.detached` can wait for
  good: the threads that all tests share may all be held. Give that work a thread of its own: `Thread.detachNewThread`,
  or `OwnThreads` in `Tests/LanternKitTests/HogsSessionTests.swift`.
- In a window test give each step a limit and a name, as `send` of the trials does
  (`Tests/LanternLookTests/LanternWindowTests.swift`).
- Try a new test of time, of a window or of the real Mac once with its answers half a second late.

## Tests of the sources and the documents

These read the repo as text. When one is red, its message names the file and what it found.

| test | red when | what to do |
|---|---|---|
| `nothingButTheRecordWrites` | a file of the app names a way to write that it is not known for | do not write; else name the file and the way in `writers`, `Tests/LanternKitTests/OwnFolderTests.swift` |
| `nothingButTheRunnerStartsAProcess`, `nothingEndsAnotherProgram` | a way to start or to end a program | the app does neither but as the lists of `Tests/LanternKitTests/OnlyThreeToolsTests.swift` say |
| `whatActsOutsideIsNamedInItsLibraryAlone` | Finder, the clipboard or the like is named outside `Sources/LanternOutside/` | move it there, behind an interface of `Outside` |
| `nothingOpensAConnection` | a way to a network connection | there is no exception |
| `whatHasNoLooksImportsNoAppKitAndNoSwiftUI` | AppKit or SwiftUI in `LanternKit`, `Tokens/` or `Drawings/` | move what draws to `LanternLook` |
| `theAppAndThePicturesLinkWhatIsTheirsAlone` | a target links what it may not | change `Package.swift` |
| `theAppIsSignedWithTheHardenedRuntimeAndNoEntitlement` | how the `Makefile` signs | sign as before |
| `everyPathInADocumentIsThere`, `noFileNamesAPlaceThatIsGone`, `noCommentNamesAFileThatIsGone` | a path, a link, a heading or a file name that is not there | correct the text |
| `everyMakeTargetInADocumentIsOne` | a document names a `make` target that is none | correct the document |
| `everyFolderIsInTheCodeMap`, `everyTargetOfThePackageIsInTheCodeMap`, `everyPhonyTargetOfTheMakefileIsInTheCodeMap` | something new has no line in the code map | add the line to [code-map.md](code-map.md) |
| `everyLimitHasOneRow` | a limit without its row, or with another value | correct [limits.md](limits.md) |
| `everyDecisionHasItsSource` | a decision whose plan has no such row | correct [decisions.md](decisions.md) |
| `everyTestThatADocumentNamesIsThere` | a column *shown by* or *test* names no test and no file, or nothing | correct the name |
| `noLineOfADocumentIsTooWide` | a line over 120 columns, or 80 in a block of code | wrap it |

## Pictures and frames

A screen is held against the frame of its name, by eye.

| command | what it gives |
|---|---|
| `make frame` | the frame of the design as a picture in `.build/frames/`: `NAME=load-now.dark`; it needs Chrome |
| `make pictures` | each screen drawn from the pretend Mac into `.build/pictures/`, under the name of its frame; no window |
| `make pictures-in-log` | the same as text in the output, which GitHub's run does on a branch |
| `make pictures-from-log` | the pictures of such a log, back in `.build/pictures/`: `LOG=job.log` |
| `make readme-pictures` | the screenshots of the README, taken anew into `docs/pictures/`: each screen in the app's window on the screen, with the sample data; windows open, and macOS asks once for the right to record the screen; red when one is not taken |

A picture is of a window that is never shown: a system control is drawn as in a window that is not in front, so that a
switch that is on is grey. Its tint is judged on a screen.

## GitHub's run

`.github/workflows/check.yml` runs on each push: `make check`, on a branch `make pictures-in-log`, then `make app trial`
and `make dmg`. The job has 30 minutes. Its log:

```
gh api "repos/{owner}/{repo}/commits/<sha>/check-runs"
gh api "repos/{owner}/{repo}/actions/jobs/<job>/logs"
```

- A run may wait for a Mac. GitHub cancels a job that found none in 15 minutes: that says nothing about the code. Start
  it again.
- Without a Mac, as on Linux, `make check` cannot run. Push the branch and read the run; `make frame` works there.

## What needs a real Mac

GitHub's Mac has no battery, no sensors and no listed drive. The skill `/mac-pass`
(`.claude/skills/mac-pass/SKILL.md`) runs the proofs that wait for one, and writes down each result.

| command | reads | prints | writes |
|---|---|---|---|
| `make readings` | every value the app shows | each with how it was read and the time it took; `not available` for what is not given. `FOLDER=<path>` sizes another folder | nothing outside `.build/` |
| `make disk` | the known places that macOS does not guard, and `du -sk` of each | each size, last use and cost, then the two sizes side by side; red above 5%, and when a place was not allowed | `.build/disk/` |
| `make engine` | the Mac, as the app does | a line for each row, sleep, reading of the health and service that begins to fail | `.build/engine/` |
| `make cost` | what the engine costs in 20 minutes | CPU, memory, what gave way, readings, growth of the record and the verdict | a record of its own, gone at the end |
| `make cost-app` | the same for the finished app; `WINDOW=1` with its window open | the same figures of the app; red above a limit | `.build/trial/` |
| `make peak` | a real peak from busy loops, about 10 minutes, on mains | the peak with its processes; red when no peak or a second one comes | a folder that is gone at the end |
| `make trial` | the app in a bundle, for a few seconds | what the app says; red when a start, the second start or the end goes wrong | a folder in `.build/trial/`, gone at the end |
| `make check-screen` | nothing of the Mac: the window tests | the results of the tests; windows open | `.build/` |
