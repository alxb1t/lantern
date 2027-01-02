# The first version: read-only · settled 2026-12-27

**A macOS menu bar app, always on and light on the battery, that reads the Mac and shows four things: the CPU
load, the resource hogs, the disk, and the health. It changes nothing on the machine.**

You light the lantern to see what goes on under the hood. Every iteration builds a part of this version: read this
page before the plan of an iteration, for what the part is for.

## The flow

```
the Mac ──read only──▶ Lantern.app (menu bar, starts at login)
 processes, services      ├ sampler     every minute ─┐
 folders, battery, SSD    ├ disk scan   once a day  ──┼▶ history, one file
 sensors, crash reports   └ health      once a day  ──┘        │
                                                               ▼
 icon ─▶ popover: 4 lines ─▶ window: Load │ Hogs │ Disk │ Health
 notifications: a sustained overload · a health warning
```

## What is made

| | what | why |
|---|---|---|
| **the icon** | the load now, as a lantern in the menu bar with three looks; a mark when something needs a look | a glance costs nothing |
| **the popover** | four lines, one per view, each a value and a state; a click on a line opens the window on that view | a glance costs one click |
| **Load** | the load now, the last 24 hours as a chart, and for each peak the processes that caused it | after a halted build the question is "what was eating the CPU then", not now |
| **Hogs** | processes ranked by CPU used over the day, not this instant; and every background service with its state: running, idle, failing, crash-looping | a service that crash-looped for years never topped a live list; only a service list with states shows it |
| **Disk** | the known places that fill up, biggest first, each with its size and its age; dependency folders grouped by project with the day each was last touched | about 64 GB sits in such places on the operator's Mac; age tells a dead project from a live one |
| **Health** | five values (battery, SSD, heat, memory, crashes), each with its state and its trend over time | an early signal is a trend, so each value is kept daily from the first run |
| **two notifications** | a sustained overload; a health warning. Nothing else interrupts | the overload that halted builds is worth an interruption; a full cache is not |

## Does not

A model, of Claude or any other · any action: no delete, no quit, no stop, no cleanup · findings to approve or
dismiss · an admin password · a network connection · malware checks · scheduled jobs · Linux · a map of the whole
disk · uninstalling apps.

A later version adds a judgement in plain words and an action to approve on some rows. The design keeps room for one
more line and one control in a row; this version fills neither.

## The iterations

```
00 Readings ▶ 01 Engine ▶ 02 Shell ▶ 03 Load ▶ 04 Hogs ▶ 05 Disk ▶ 06 Health ▶ 07 Quiet
 (the trial)                                                                      │
                    08 Test together, with the operator ◀ 09 Appearance and Dock ◀┘
                                                          │
 ┌────────────────────────────────────────────────────────┘
 ▼
10 Load and lists ▶ 11 Security ▶ 12 Cost ▶ 13 Tests and release ▶ 14 Accessibility
                                                                                  │
       18 Docs and README ◀ 17 Where things live ◀ 16 One place ◀ 15 Less to carry ◀┘
```

An arrow means "must be on `main` first". They are built one at a time. **The engine comes before any screen:**
first the critical part is proven to work, then the rest is built around it.

| | iteration | what is made | proves |
|---|---|---|---|
| 00 | **Readings** | every value the app will show, read in code through the system's own interfaces, and printed by `make readings`; `docs/readings.md` says where each is read | that the app can be built at all |
| 01 | **Engine** | the sampler, the reading schedule on mains and on battery, the history in one SQLite file, the rules behind *ok*, *watch* and *warn*; its cost measured. No screen | the critical part works, and stays under the cost targets |
| 02 | **Shell** | the lantern in the menu bar with the live load, the popover, the window's frame with its sidebar, the tokens and the shared parts, pictures beside the frames | the untested questions of the look, tests 5 to 8 of the design's section 14 |
| 03 | **Load** | the 24-hour chart, the peaks, a moment chosen, the processes then and now | what was eating the CPU then |
| 04 | **Hogs** | processes by CPU time over a day and over 7 days; every service with its state, in groups, one opened | a failing service is listed as failing |
| 05 | **Disk** | the known places, the dependency folders by project, the scan and *Rescan*, *not allowed*, the bar | sizes within 5% of `du` |
| 06 | **Health** | the five values, their daily history and their trends, the first day | the battery reads as System Information shows it |
| 07 | **Quiet** | the two notifications, the settings, start at login, on battery, the mark on the icon, no data | one notification for an overload, not a stream |
| 08 | **Test together** | the operator installs the app and uses it for a day; its cost over that day; that nothing is changed and no connection is opened | *Done when*, below. No session builds this one |
| 09 | **Appearance and Dock** | a choice in Settings between `Auto`, `Light` and `Dark`, and an icon in the Dock while the window is open; both asked for by the operator on 2026-12-30, and built before 08 | the app holds an appearance of its own, or follows macOS |
| 10 | **The load's limits, the window and the lists** | `busy` from 6 times the cores and `overloaded` above 13; the window keeps 680 × 440; no column moves when a scroll bar comes; the window test that hung says where it stands | `overloaded` is said when the Mac is in real trouble |
| 11 | **Security and the promise** | what a service, a file or another program hands to Lantern is not taken on trust; the hardened runtime; what the app leaves outside its folder is named and checked | the review's findings R1 and R2 are closed |
| 12 | **Cost, correctness and concurrency** | the engine costs less, a closed window gives its memory back, the engine's trouble is said on screen, the end is bounded | R3, R4, R5-2 to R5-4, R7 are closed |
| 13 | **Tests, build and release** | tests that fail for the right reason and never hang without a name; a Makefile that holds in any folder; the licence, the version `1.0.0`, `make dmg` | R8 and R11 are closed; a release can be made |
| 14 | **Accessibility** | VoiceOver says what the screen shows, and the keyboard reaches it | R10 is closed |
| 15 | **Less to carry** | what no screen reads goes, and what is written twice is written once | R9 is closed, with the same pictures |
| 16 | **One place for each thing** | a value of the health, a view, a setting, a notification: one place to add each | R5-5 to R5-8, R5-10, R5-13 are closed, with the same pictures |
| 17 | **Where things live** | files in folders by layer; the command line programs and what acts outside the app in targets of their own | R5-9, R5-11, R5-12 are closed, with the same pictures |
| 18 | **Docs and README** | the design moved to `design/`; ten documents for whoever extends the code; a README to install from | a stranger can install it, and a newcomer finds where a change goes |

10 to 18 come from the review of 2026-12-31: the whole code read along ten lines, 97 findings, each checked by a
second reader. Every one is closed before the tag `v1.0.0`. They are built in order, 10 first; after 18 come one Mac
pass and the second sitting of 08, on the operator's MacBook, and then the tag.

The plan of each is in `.factory/iterations/`. All are planned before the first is built. Where a plan rests on a
reading that 00 has still to prove in code, it says what is built when the Mac gives the value and what is built when
it does not.

## Decisions

**By the operator.**

| | decision | the reason that settled it |
|---|---|---|
| Q1 | a personal tool and a public repo; the Mac first | the operator |
| Q2 | the surface is a menu bar app that is always on and uses little CPU and battery; no web dashboard | open from the top bar, always there |
| Q3 | **this version is read-only**: it reads the system and shows the data; no model, no actions, nothing to approve, no admin password | first see the data; judgement and actions come after |
| Q4 | the four views: load, hogs, disk, health | the operator's priorities |
| Q5 | the icon shows the load; a popover gives four lines; a window holds the detail | the disk and service lists are too long for a popover |
| Q6 | Load: now, the last 24 hours, and who caused each peak | — |
| Q7 | Hogs: processes by CPU over the day, and every background service with its state | — |
| Q8 | Disk: the known places, biggest first, each with its age; no full disk map | a full map is a large build and a slow scan |
| Q9 | Health: battery, SSD, heat, memory, crashes; each a value, a state and a trend (Crashes without a state: Q20). Degrees if the sensors give them without a password, else the heat state alone | — |
| Q10 | it stays quiet: a mark on the icon, and a notification for a sustained overload and for a health warning only | — |
| Q11 | the engine is built before any screen | first the most critical parts, proven to work |
| Q12 | every iteration is planned first; then one run builds them all, one at a time, with 00 first | the operator starts one run and looks at the app at the end. The first iterations prove that the app can be built |
| Q13 | a session never installs the app; the operator does, and then tests it | the operator sits at the Mac the builds run on |
| Q14 | the app is named Lantern | "I light the lantern to see what goes on under the hood" |
| Q16 | where code is refused without a password, the app may run three of the system's own tools, read-only: `ps`, `launchctl print`, `system_profiler` | code alone reads 454 of 686 processes: none of root's, so no WindowServer and no system daemon |
| Q17 | degrees come from the sensor interface that Apple does not document; without it, *not available* | no documented interface gives degrees without a password |
| Q15 | the app icon is the design's second version, the lantern alone: `design/icons/app-icon-alone.svg` | it is the name, and the small drawing shows the same |
| Q18 | iterations 00 to 07 are built by cloud sessions, with GitHub's Mac runner as the compiler; a probe on the MacBook comes first, and one Mac pass follows the last iteration | the MacBook is busy with another build. The probe proved what only the real Mac can: `docs/readings.md` |
| Q19 | start at login is the one thing the app sets on the Mac; two buttons, `Show in Finder` and `Copy path`, and `Open System Settings` act outside the app and change no file | plans 04, 05 and 07 |
| Q20 | Crashes has no state: the count, the newest report and the trend are shown, and nothing more | this Mac has 44 crash reports in 30 days, 26 from Swift's test helper: by the design's limits the mark would never go |
| Q21 | a size on disk is counted in thousands, as Finder counts it; memory in 1024s, as macOS shows memory | the app agrees with what macOS shows: 494 GB, not the 460 of `df -h` |

**By the agent.**

| | decision | why |
|---|---|---|
| A1 | one Swift app that samples the machine itself; no separate engine process, no daemon | read-only and Mac-only needs nothing more |
| A2 | not sandboxed and outside the App Store, built from source | the sandbox blocks reading other processes and other folders |
| A3 | the history is one SQLite file: minute samples kept 30 days, daily health values kept for good | trends need years of daily values, peaks need a day of minutes |
| A4 | the processes are read every minute, faster only while a view is open; the rates are set by measuring | the app must not become a hog itself |
| A5 | the disk scan runs once a day, on mains power, at low priority; *Rescan* starts one by hand | a walk over hundreds of dependency folders is the heaviest thing the app does |
| A6 | it starts at login and has a Dock icon only while its window is open (plan 09, D9, by the operator on 2026-12-30; before that: none at all) | always on, never in the way; the open window is found as the window of any app |
| A7 | a state (*ok*, *watch*, *warn*) comes from fixed rules and thresholds, with no judgement | there is no judge in this version |
| A8 | one Swift package, no third-party code, no Xcode project: a part with no looks, a part that is seen, and the app. SQLite is the system's | a test can open a window of the part that is seen |
| A9 | what wins: an iteration's plan, then `design/SPEC.md`, then `tokens.json`, then the HTML frames | the plans settle what the design left open |

## Done when

- After login the icon shows the load, and there is no Dock icon until the window is opened.
- The Load view names the top processes for a peak from earlier in the day.
- Hogs lists a service that fails on each run as failing.
- Disk sizes match `du` within 5%, and each project with dependency folders shows the day it was last touched.
- Battery reads the maximum capacity and the cycle count that System Information shows.
- A sustained overload raises one notification, not a stream of them.
- The app changes nothing on the Mac outside its own data folder, but for its own entry in the login items, and
  opens no network connection.
- Over a day the app averages under 1% of one CPU core and under 60 MB of memory. **Both figures are targets, a
  guess until measured.**

## Facts

Read on the operator's MacBook on 2026-12-26. How each is read: `docs/readings.md`.

The plans keep the paths they were written with: until iteration 18 the design lay in a folder of `docs/`, and the
readings in a file `sources` there, which `docs/readings.md` replaces.

| fact | source |
|---|---|
| Apple M1 Pro, 10 cores, 16 GB; macOS 27.0.1; Xcode 27.3, Swift 6.4.4 | `sw_vers`, `sysctl`, `xcodebuild -version` |
| the disk is 460 GB, 86 GB free, counted in 1024s; in thousands, as the app shows it, 494 and 91 | `df -h /System/Volumes/Data`, `statfs` |
| the known places hold about 64 GB: `~/.cache` 21 GB, `~/Library/Caches` 18 GB, Docker 12 GB, Ollama models 10 GB, `~/.npm` 2.2 GB, Go modules 0.8 GB; `~/Downloads` 5.8 GB | `du -sh` |
| 250 `node_modules` and `.venv` folders in 19 projects, five levels deep; the ten largest projects hold 28 GB of them | `find`, `du -sk` |
| 568 services in the user's domain, 29 of them not Apple's | `launchctl list` |
| a user's services and the system's are both readable without a password | `launchctl print gui/<uid>/…`, `launchctl print system/…` |
| a service of the operator's ends with exit code 1 on every run: the worked example of a failing service | `launchctl print` |
| the battery: 244 cycles of a design 1000; maximum capacity 80%; condition Normal | `system_profiler SPPowerDataType`, `ioreg` |
| the SSD reports S.M.A.R.T. status Verified; no wear figure without more work | `system_profiler SPNVMeDataType` |
| swap: 6.8 of 8 GB used; 8 crash reports on disk (44 crashes in 30 days when the folders below are counted, 2026-12-27); no thermal warning | `sysctl vm.swapusage`, the DiagnosticReports folders, `pmset -g therm` |
| the load average over 1, 5 and 15 minutes was 4.3, 13.6 and 18.7 during a Swift build | `uptime` |
| a process without Full Disk Access sees a guarded folder as empty, and is told nothing | seen with a scheduled job |

## Open

Every iteration has its plan, and each plan has its own *Open*. What is open for the version:

- **SSD wear** was not tried in code. The design reads `Wear: not available.` Iteration 00.
- **Folder access:** which folders make macOS ask. No session answers a prompt, so it is seen first in iteration 08.
- **The cost over a day.** The schedule alone was measured on 2026-12-27: 0.29% of one core once a minute, 1.71%
  with a screen open, by a trial program. The app's own
  figure over a day: iteration 08.
- **GitHub's runner** may let a run wait: on 2026-12-27 two of seven jobs were cancelled after 15 minutes without
  a runner.
- **The known places** stay the seven of the design. `uv`, `pip` and Homebrew keep their caches inside two of them.
