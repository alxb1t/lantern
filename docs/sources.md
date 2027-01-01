# Where each value is read from

**Each value that the app shows, how the code reads it, and on which Mac it has been seen.** Nothing here asks for a
password. `make readings` prints all that is read by now, each value with its source and the time it took.

| state | means |
|---|---|
| **read in code** | the app's own code asks an interface of the system |
| **read by a tool** | the app runs one of [three system tools](#the-runner): the interfaces refuse the value, or have none for it |
| **not available** | macOS does not give the value. The row says what is shown in its place |
| **no code yet** | a later iteration makes the reader. The row says which, and what is known |

A reader can also find nothing on one Mac and a value on another: then `make readings` prints `not available` there.

**Seen where.** This code has run on GitHub's Mac only: 3 cores, 7 GB, no battery, no sensors, and no drive that
System Information lists. On the operator's MacBook (M1 Pro, 10 cores, 16 GB, macOS 27.0.1) the
[probes](#tried-in-code) have run, on 2026-12-27, and this code has not: every row waits for `docs/mac-pass.md`. **Mac
pass** in a row means that neither has shown the value yet.

The times are those of busy machines: GitHub's ran the tests at a load near 40 on its 3 cores, the MacBook another
build. The files are in `Sources/LanternKit/`.

## Load and processes

| value | state | read with | reader | GitHub's Mac, this code | the operator's Mac, the probe |
|---|---|---|---|---|---|
| the load over 1, 5 and 15 minutes, and the cores | read in code | `getloadavg`, `ProcessInfo` | `SystemLoadReader`, `Load.swift` | yes, under 1 ms | yes, at once |
| every process, of every user: id, parent, user, resident memory, CPU time since its start, path | read by a tool | `ps` | `PsProcessReader`, `Processes.swift` | about 527, 231 of other users, in 29 to 75 ms | 644, 207 of other users, in 100 ms, 33 of them CPU |
| the app that a process belongs to | read by a tool | the path, then the chain of parents, both from `ps` | `AppFinder`, `AppFinder.swift` | | 252 an app, 94 of them through a parent; 376 `macOS`; 16 nothing |
| whether the Mac slept, and for how long | read in code | the difference of two clocks: `ContinuousClock` goes on in a sleep, `SuspendingClock` stands still | `SystemTime`, `EngineTime.swift` | it never sleeps | Mac pass |
| a process's memory as Activity Monitor shows it | not available for other users' processes | | | | refused. The resident memory of `ps` is shown (plan 03, D3) |

- Code alone reads the processes of its own user and none of root's: `proc_pidinfo` answered for 454 of 686.
- CPU use is the CPU time gained between two readings. A process that starts and ends between them is not seen.
- `ps` does not say when a process began. A number that was not there at the last reading counts as a process born since,
  with all of its CPU time.
- The record keeps the 15 heaviest names of each minute. What a process used over a day or over 7 days is added up from
  these rows, so a small, steady process reads low.
- After a sleep the services are read 15 seconds after the wake, and on battery the processes too; the health is read
  no sooner: a wake that is over before then starts no tool (`Limits.afterAWake`).
- A sleep is seen at the first reading after it. The minute in which it began has no row, unless the load was read more
  often then; what the processes used in it is not counted.
- A peak is as long as the readings saw the load above 13 times the cores: each 10 seconds once it is busy, from 6
  times the cores. The minute before the first of these is not in it.
- A few processes give a bare name in place of a path.

## Background services

| value | state | read with | reader | GitHub's Mac, this code | the operator's Mac, the probe |
|---|---|---|---|---|---|
| every service of the user: label, process id, how the last run ended, program, arguments | read in code | `SMCopyAllJobDictionaries` | `JobServiceReader`, `Services.swift`; `LaunchdJobs.swift` | 524 to 526 in 9 to 14 ms | 571 jobs in 5 ms |
| the same for the system | read in code | the same | the same | 424 in 7 to 15 ms | 434 rows, by `launchctl print system` |
| one service: the file that defines it, its state, its program, its runs, how the last one ended | read by a tool | `launchctl print` | `LaunchctlServiceReader`, `ServiceDetail.swift` | yes, 10 to 29 ms | 71 ms, 6 of them CPU |
| the state of a service: running, idle, failing, crash-looping | read in code, and by a tool | the two above, compared from one reading to the next | `KnownServices`, `KnownServices.swift`; the rule in `Status.swift` | | |
| whether a program is signed by a developer | read in code | `SecStaticCodeCreateWithPath`, `SecCodeCopySigningInformation`: the team that the signature names | `SecuritySignatureReader`, `SecuritySignatureReader.swift`; the rule in `ServiceOwner.swift` | Mac pass | a team for a developer's app, none for Apple's, "not signed" for a script |
| when a service starts | read in code | the file that defines it, as a property list | `PlistDefinitionReader`, `ServiceDefinitionReader.swift`; the words in `ServiceStarts.swift` | Mac pass | not looked at |
| since when a service is in its state; its runs before the last login, and how many failed | not available | | | | macOS keeps neither. Lantern's own record has the changes of state and the counts from its first day on (plan 04, D1) |

**The dictionaries**

- Apple has deprecated `SMCopyAllJobDictionaries` and offers nothing in its place. With warnings as errors there are
  **two ways** to build it. The code looks it up at run time, with `dlopen` and `dlsym`: no warning, and on a macOS
  without it the services are `not available`. The other way calls it by name and builds with
  `-Wwarning DeprecatedDeclaration`.
- They hold **no run count and no defining file**: only a print of the one service gives those.
- `LastExitStatus` is a wait status: 256 is exit code 1. It is 0 also when no run has ended; only the print tells
  `(never exited)`, so of Apple's services, which are printed once only, nobody can tell the two apart.
- **Signal 9 is no failure:** macOS so ends a service that has nothing to do. `launchctl list` showed it for 215 of
  Apple's services on the operator's Mac. In the dictionaries it was not seen yet, GitHub's Mac had none: Mac pass.
- launchd lists a running app as `application.…`. It is no service, and the reader leaves it out.

**The print of one service**

- The user's services lie in **two domains** of `launchctl`. Those with `LimitLoadToSessionType` `Background` print
  under `user/<uid>` alone, the others under `gui/<uid>`; the wrong one ends with code 113. On GitHub's Mac it was 74
  and 451. `Service.domain` says which.
- A print of the whole of `gui/<uid>` lists that one domain: 482 rows on the operator's Mac, 17 of them running apps and
  15 services whose label is not Apple's. `launchctl list` showed 29 of these: the rest are most likely in `user/<uid>`.
- `runs` counts from the login; for the system's, from the start of the Mac.
- For a job that a program has submitted, the line `path` names no file, such as `(submitted by smd.392)`. By
  launchd's wording; not yet seen by this code.
- About a third have no `program` line: the program is then the first of `arguments`.
- **What stands in the blocks is the service's own:** its arguments, its environment, the names of its Mach services.
  So `path`, `state` and `program` are read from before the first block only, where `launchctl` writes them, and a
  service with a line break in its label, its program or an argument is not printed at all. Whether `launchctl` writes
  such a line break as it is was not tried (plan 11, D5).
- **A line that stands twice is nobody's:** the path of the definition stands among those lines, and a line break in it
  writes more of them. With a second `path`, `state` or `program` there the print proves nothing; a count of runs or a
  last exit that stands twice at the margin is none. How the last run ended launchd's own list says all the same; a
  count that stands twice is left, and no run of that service is counted by it.

**Who installed a service** (plan 04, D5)

- *Apple's* are those above. *Mine* are defined in `~/Library/LaunchAgents`, and what they run lies in the home folder
  and names no team in its signature; what Swift or Go builds on the Mac has a signature without one. All others are
  *other software*.
- For an interpreter (the shells, `env`, `python`, `node`, `ruby`, `perl`, `osascript` and the like) what it runs is the
  script, its first argument that is a path, or the command handed to it before that, when the command names a path in
  the home folder; `java` takes none. With neither, as with `-m`, the interpreter itself is what it runs. A script is
  not signed, and its file is not opened. One run by itself is known by the ending of its name.
- A signature is read once for each program, and only when it decides. A file that is there and gave no answer is
  read again at the next reading, and until then the service is *other software*. A file that is not there has no
  signature and counts as not signed; it is looked for again, for an updater may only be replacing it. A file without
  a signature is read all the same, and names no team.
- **No file in a folder that macOS guards is
  opened**, neither a program nor a definition, for macOS would ask: such a program counts as not signed.

**The counts** (plan 04, D3)

- The record keeps, for each service that is not Apple's: all its runs, the runs that Lantern saw end and those of them
  that failed, and the last run. They begin with macOS's own count at the first sight.
- A run is seen when the reading before is at most ten minutes of waking time old; after a new start of the engine, the
  time since the last row of the record counts. What ran otherwise is in the count of runs alone, and the last run is
  then not known. Of the runs between two readings all count as failed when the last one did: macOS gives only that one.
- A lower count than before is that of a new login, and is added whole. A login that leaves the count as high as it was
  is not seen.
- **Apple's run counts are not read each minute.** A screen asks for one service at a time, and the Hogs view only for
  those whose rows are on screen.

**How a state is told**

- **A failed start has no time.** macOS gives a count of runs, and the engine compares it with that of a minute before.
  When it has grown and the last run ended with an error, all that ended since count as failed starts of that minute.
  Apple's services are not printed each minute: there a new process number after a failed exit is one failed start.
- **One of Apple's cannot be told to crash-loop while the services are read each 5 minutes**, on battery or when the
  schedule gives way so far: two readings in ten minutes see two failed starts at the most. A count of runs shows them
  all.
- What a count shows after a sleep, after a start of the engine or after more than ten minutes without a print is not put
  into ten minutes. The ten minutes go on only while the Mac is awake.
- **Signal 15 is no failure either:** with it launchd asks a service to stop.
- **A service is known as Apple's by its print alone:** it names a defining file under `/System/Library/`, such as that
  of `com.openssh.ssh-agent`. A label that begins with `com.apple.` is no proof, for anybody can give a service one.
  It only says that the service is expected to be Apple's: such a one is printed once, 20 of them at a reading, the
  user's domains before the system's, and stands with Apple's until then. On mains all of a Mac's are checked within
  an hour of a start (about 960 of them: 540 and 420). A print that fails is no check, and is tried again once the
  others have had their turn. After 3 failed prints it stands under *Other software* and is asked again by turns, 4 of
  such at a reading, of the 20 and after those not checked yet, until a print succeeds: that one says whether it is
  Apple's or a service as any other. Each of the others is printed at each reading, one after the other (plan 11, D3,
  D4).
- Some of Apple's are defined elsewhere, under `/Library/Apple/` or by a program that submits them with no file: they
  stand with *other software*. How many they are: Mac pass.

The worked example of a failing service: the operator's Mac has one of their own, whose every run ends with exit code 1.

## Disk

| value | state | read with | reader | GitHub's Mac, this code | the operator's Mac, the probe |
|---|---|---|---|---|---|
| the size of the disk and its free space | read in code | `statfs` on `/System/Volumes/Data` | `StatfsDiskReader`, `Disk.swift` | 203 GB, 45 free, under 1 ms | 494.4 GB, 91.4 free |
| the size of one folder | read in code | `fts`, with `FTS_PHYSICAL` and `FTS_XDEV` | `FtsFolderSizeReader`, `FolderSize.swift`, by the walk of the scan, `FolderWalk.swift` | `.build`, 92 MB in 32 ms | three places equal to `du -sk`, to the kilobyte |
| when a place was last used | read in code | the newest access or change date of its files, not of its folders, in the walk that adds up the size; a date in the future is left out, and a place whose files all have one was used now | `FtsFolderScanner`, `FolderScan.swift` | | read; a walk changes no access date |
| the dependency folders and their projects | read in code | one `fts` walk of each code folder, 8 levels down: a folder is known by its name, and by a marker that `lstat` finds in it or beside it; its project is the nearest folder above with `.git`, or the first below the code folder | `FtsFolderScanner`, `ProjectSearch.swift` | | by `find` only: 250 in 19 projects, in 0.3 s |
| when a project was last touched | read in code | the newest change date of its files, without its dependency folders and `.git`, in the same walk; a date in the future is left out in the same way | `FtsFolderScanner`, `ProjectSearch.swift` | | not looked at |

- **The free space is the figure of `df`.** Foundation's counts 12 GB more, which macOS could clear.
- A size is counted in thousands, as Finder does: `df -h` and `du -h` count in 1024s, and say 460 GB and 85 free of the
  same bytes. `BytesInWords.swift` is the one place that turns bytes into words.
- A big folder takes longer than 2 seconds: at the lowest priority the probe read 146 000 entries in 13 s, with 6 s of
  CPU. `make disk` on the operator's Mac (2026-12-30) read the four places that macOS does not guard, 37 GB in
  all, in 50.0 s with 22.7 s of CPU: the largest, of 22 GB, in 36.2 s with 17.6 s. Each size was that of `du -sk`, to
  the byte, and nothing was refused.
- **The size of a place that was read in part is a lower bound:** what was refused below it is not in it, and the view
  has no words for that. `make disk` prints for each place how much was refused. A place of which no file could be read,
  while something was refused, is `not allowed`. One whose walk an error cuts off in its middle (short memory, a path
  past its length) is `not read` (plan 12): no code has seen that on a real Mac.
- The memory of a scan grows with one very full folder, for `fts` keeps all its entries: tried on Linux, 300 000 files
  in one folder added about 80 MB at the peak, given back after. The limit for the app is 60 MB.
- A file with several links is counted once: the scan keeps up to 250 000 of them in mind for a place or a project, and
  past that counts such a file each time it is seen, so that a size is then too high at the worst (plan 12).
- **Guarded folders.** macOS guards `~/Desktop`, `~/Documents`, `~/Downloads`, iCloud's folders and the containers of
  other apps. A program without Full Disk Access may see such a folder as an empty one, and is told nothing. No code has
  read one yet: iteration 8.
- **A folder that is not on this Mac is not read** (plan 11). Before anything opens a folder, `lstat` and `statfs` are
  asked of it (`Whereabouts.swift`): one with the flag `SF_DATALESS`, which a cloud provider has not downloaded, or on a
  volume without `MNT_LOCAL`, a share, reads `not on this Mac`. Below a folder that is here, the thread of a scan has
  macOS fetch nothing (`setiopolicy_np`, `ScanThread.swift`): a folder that is not downloaded is refused, and counted as
  refused. No code has met either yet.
- `FolderSizeReader` gives an empty folder a size, and counts what it was refused further down. It gives nothing for
  a folder that is not there, for one it cannot open, and for one of which no file could be read while something was
  refused. The scan has its own interface, `FolderScanner`, which
  tells these two apart, and says when a folder was last used.

## Health

| value | state | read with | reader | GitHub's Mac, this code | the operator's Mac, the probe |
|---|---|---|---|---|---|
| on mains or on battery | read in code | `IOPSCopyPowerSourcesInfo` | `PowerReader`, `Power.swift`; `IOKitPowerSources.swift` | on mains, under 1 ms | yes, by another call of the same interface |
| the charge | read in code | the same | the same | no battery | Mac pass |
| the battery: cycles, maximum capacity, condition | read by a tool | `system_profiler SPPowerDataType` | `ProfilerBatteryReader`, `Battery.swift` | no battery; the tool took 0.2 s | 244, 80%, `Good`, in 0.3 s |
| the cycles that the battery is made for | read in code | the registry, `AppleSmartBattery`, `DesignCycleCount9C` | `IOKitBatteryRegistry.swift`, asked by `ProfilerBatteryReader` | no battery | 1000, by `ioreg`; this code: Mac pass. The power sources say 300, which is wrong |
| the SSD's self-test | read by a tool | `system_profiler SPNVMeDataType` | `DriveReader`, `Drive.swift` | an empty list, in 0.2 s | `Verified`, in 0.2 s |
| the SSD's wear and the data written | read in code | the drive's page on health, through `IONVMeSMARTInterface` | `DriveReader`; `DrivePlugIn.swift`, `DrivePage.swift` | no such drive | Mac pass |
| the thermal state | read in code | `ProcessInfo.thermalState` | `ThermalStateReader`, `Heat.swift` | nominal | nominal |
| the degrees of the cores | read in code | the System Management Controller, `AppleSMC` | `TemperatureReader`, `Temperatures.swift`; `ControllerSensors.swift`, `AppleSMC.swift` | no controller | 53.5 and 56.4 at the hottest |
| degrees, when the controller gives none | read in code | `IOHIDEventSystemClient` | the same; `PowerUnitSensors.swift` | no sensor | 63 answer, none of them on a core |
| the memory; the swap and what is used of it | read in code | `sysctlbyname`: `hw.memsize`, `vm.swapusage` | `SysctlMemoryReader`, `Memory.swift` | 7 GB, no swap, under 1 ms | 8.6 of 9 GB of swap |
| the memory pressure | read in code | `sysctlbyname`: `kern.memorystatus_vm_pressure_level` | `SysctlPressureReader`, `Memory.swift` | | 1, normal; an hour before 2, warning. 4 is critical |
| the crashes of 30 days, and the newest | read in code | the first line of each `.ips` file that was changed in those days, in the `DiagnosticReports` folders of the user and of the system, and in the folders below them | `CrashReportReader`, `CrashReports.swift` | 6, 3 of them the system's, in 2 to 29 ms | 44, 7 of them the system's, all readable |

- **How often.** First 10 seconds after the first tick, then each hour on mains and each 6 hours on battery. The battery
  and the SSD go through the slow tool, and are asked once a calendar day for an answer: while none has come, again with
  the next of these readings, three times a day at the most; a restart may add one try. A reading that gives nothing
  leaves what was read earlier the same day, with its time.
- **On mains or on battery** is read with each reading of the load, and each five seconds while a screen is open: on
  battery the load rests for five minutes, and the plug may go in meanwhile.
- **The hours above nominal** are the engine's own: a reading above nominal stands for the time since the one before, at
  most one interval, without the time asleep. After a start the first reading stands for nothing.
- **The hours of the pressure above normal** are counted the same way, and kept with the memory of the day (plan 06,
  D4). A reading without a pressure counts nothing; a day on which nobody counted has no figure.
- **Battery.** The percentage is the system's own figure, as System Information shows it. No interface was found that
  gives it: the registry has the capacities only, and they make 78%. The JSON says `Good` where System Information says
  `Normal`. When one of the three figures is missing, the whole reading is `not available`. The cycles that it is made
  for may be missing alone: the line then names no design. Both words for normal are *ok*, any other is *warn*
  (`Status.swift`, plan 06, D1).
- **SSD.** Two sources, and each may be missing alone. The page on health is that of the Mac's own drive, not of an
  external one: the percentage used, which can go past 100, the bytes written, and the bits of a warning. No Mac has
  answered yet. macOS may list more than one entry that says it has the page: the first that gives one counts. When
  none does, the wear reads `not available`, and the source says at which step each gave up, with IOKit's code:
  `IONVMeSMARTInterface (no page, 0xe00002e2)`. What that means:
  - **A refusal:** `0xe00002c1`, not privileged, and `0xe00002e2`, not permitted.
  - **A fault of the reader:** `no plug-in, 0xe00002c7`, for macOS knows no plug-in by that id; `no interface`; `an empty
    plug-in` or `interface`; `a page that cannot be right`; `no drive to ask`, when `ioreg` does list one.
  - **Either:** any other. Above all `no plug-in, 0xe00002be`: when the plug-in cannot start,
    `IOCreatePlugInInterfaceForService` always gives this code and hides the true one (Apple's `IOCFPlugIn.c`, read on
    2026-12-28). It was a refusal when the wear is there for `sudo .build/release/readings`.
- **A Mac with two built-in SSDs** could show the self-test of one beside the wear of the other: nothing ties the two
  readings. The operator's Mac has one.
- **Degrees.** Apple documents neither interface. The app takes the controller's keys that begin with `Tp` and `Te` for
  the cores (plan 06, D5). The reader asks the second interface only when the controller gives nothing; it leaves out
  what is not between 0 and 150.
- **That `Te` are cores is not certain on the operator's Mac.** The table of the app Stats
  (`Modules/Sensors/values.swift`, read on 2026-12-28) has all ten core sensors of the M1 chips under `Tp`, the two
  thrifty cores too, and names `Te` from the M3 on. The probe found three `Te` keys on this M1 Pro, and the hottest of
  all was one of them: if they are no cores, *hottest of the cores* reads too high. The Mac pass of 2026-12-30 did
  not settle it: `Te` did not rise with the two thrifty cores busy, on a Mac that was not at rest, and rose with the
  fast ones, less than `Tp`. `Tp` was the hotter in all three readings, so the figure was the same with `Te` and without.
- **The first reading of the degrees is the slow one:** it lists some thousands of keys, one after the other. On the
  operator's Mac it took 55 ms (Mac pass, 2026-12-30). The reader keeps the list, so keep one `Mac`: each `Mac.real` lists them anew. A
  key about which the controller did not answer is asked for again at the next reading.
- **Crashes.** macOS moves a report into `Retired`, a folder below. A crash is `"bug_type":"309"`; a report of a hang is
  left out.

## Notifications

| value | state | read with | reader | GitHub's Mac, this code | the operator's Mac, the probe |
|---|---|---|---|---|---|
| whether the user lets Lantern notify | read in code | `UNUserNotificationCenter`, `getNotificationSettings` | `MacNoticeCenter`, `MacNoticeCenter.swift` | never asked | iteration 8 |

- **The same interface asks and sends:** `requestAuthorization` asks the user, at the first moment that a notification
  would be sent (`Notifier.swift`); `add` sends one, without a sound; its delegate tells of a click, and gets back the
  entries of `NoticeTarget`.
- **Only an app in a bundle has them.** A test sends to a pretend centre, and a trial and a program without a bundle say
  what they would send. The real centre is first reached in iteration 8 (plan 07, D4).
- When each was sent is in the record, so that a new start sends none again.

## What macOS keeps of its own accord

- The system's folder chooser (`Add folder` in the settings) keeps the folder that it was in last in the app's
  preferences, outside Lantern's data folder. The app does not write it, and does not read it.

## What the engine costs

| value | state | read with | reader | GitHub's Mac, this code | the operator's Mac, the probe |
|---|---|---|---|---|---|
| the CPU time of the process, and that of the tools it has started | read in code | `getrusage`, for itself and for its children | `OwnCostReader`, `OwnCost.swift` | | yes: `ps` with 33 ms, `launchctl` with 6 |
| the CPU time of its main thread alone, on which the app draws | read in code | `thread_info`, `THREAD_BASIC_INFO`, by the port that `pthread_mach_thread_np` gives on the main thread | the same | `LiveCostTests` | not yet |
| its memory as Activity Monitor shows it, now and at its highest | read in code | `task_info`, `phys_footprint` | the same | | 6 to 9 MB |

- **A tool counts once it has ended and the runner has asked for its end**, also `ps`, which runs as root. The helper that
  `system_profiler` starts counts when the tool has waited for it.
- **What others do for the engine is in no figure:** launchd, for one, which answers each `launchctl print`.
- **What the app tells macOS that it does** (`ProcessInfo.beginActivity`): with no screen open the activity `.background`,
  with the popover or the window open `.userInitiatedAllowingIdleSystemSleep`. Whether the readings are on time under the
  first is for the Mac pass (`docs/mac-pass.md`).
- The engine looks at its cost with each row. Left out of it is what giving way cannot make cheaper: the scans of the
  disk, and what the main thread used, which is what is drawn. The app says when the schedule gives way and when it
  comes back. When the average over a day is above 1% of one core, the services are read
  each 2 minutes, then each 5, then the processes each 20 seconds at most, then once a minute: one step, and ten minutes
  to see what it did. Below half the limit it goes a step back, an hour after the last. The steps are in `Limits.swift`.
  They are not kept over a restart.
- The average is taken over the time awake. Before there is a day of it, the rest of the day is taken to go on as the
  time without a screen: a short look at the window right after the start changes nothing.

**How large the record gets.** Measured on 2026-12-28 on Linux, in a release build: the engine itself ran through 30
pretend days on mains, with SQLite's pages of 4 KB as on a Mac.

| in 30 days | the file |
|---|---|
| 43 200 rows of 15 processes, out of 400 names that stay and 60 new ones a day; 971 services that never change; 30 days of health | 16.8 MB, of which the processes 15.2 and the rows 1.3 |
| the same, with 10 changes of services a minute | 6.2 MB more |

- **A change of a service takes about 15 bytes.** How often Apple's services go from idle to running and back on a real
  Mac was not known: `make cost` counts it, and says what it comes to in 30 days. On the operator's Mac, in use, it
  counted 180 changes in 20 minutes (2026-12-30): 386 834 in 30 days, about 5.8 MB.
- After 30 days the file grows no more. On battery there is a fifth of the rows.
- The old rows go once a day, by the date. When that is far from the date of the last time, the Mac was off for long or
  somebody has set the clock, and nobody can say which: what is too old then goes a day later.
- With the month in it, the CPU time of all processes over 7 days takes 0.15 s, and over a day 0.03 s.

**With the window.** A window that is closed is let go, with its model and its views, and built anew at the next opening.
`make cost-app` measures the finished app without a window, against 60 MB; `make cost-app WINDOW=1` with its window
open, which nobody sees, against 90 MB. What it comes to on a Mac is for the Mac pass (`docs/mac-pass.md`).

## The runner

`SystemToolRunner` starts a tool by its full path, without a shell, and stops it after 2 seconds, `system_profiler`
after 10, with all that it started. A tool that is late or fails gives no value. **These limits hold for the tools
only:** nothing limits a reading inside the app's own process, and a call into IOKit that hangs holds its thread for
good. The engine therefore reads away from the main thread, and one reading that hangs must not hold up the others.

**A tool answers by the kind of the process that started it.** Below a program that runs translated, such as a shell
built for Intel, `system_profiler` runs translated too, and answers as on an Intel Mac: `SPPowerDataType` then has no
`sppower_battery_health_maximum_capacity`, and the battery reads `not available` for the day. Seen in the Mac pass of
2026-12-30, with an engine started from such a shell. An app started from Finder or at login is not below one.

The runner runs these and nothing else:

```
/bin/ps -axww -o pid=,ppid=,uid=,rss=,time=,comm=
/bin/launchctl print <domain>            the domain: system, gui/<uid> or user/<uid>
/bin/launchctl print <domain>/<label>
/usr/sbin/system_profiler SPPowerDataType -json
/usr/sbin/system_profiler SPNVMeDataType -json
```

`OnlyThreeToolsTests` holds this list closed: a new question does not compile until its command is written there too. It
also reads the text of all of `Sources/` for the names of the usual ways to start a process or to have another app opened,
`NSWorkspace`, `Link(`, `openURL` and `SMAppService` among them. That is **a net against a slip, and no proof** against
a call that is hidden on purpose, such as a name put together at run time. A plan that needs one of these ways adds its
file and the whole call to `exceptions` in that test; any other call in the file is still found.

## Tried in code

`docs/probes/` holds four small programs. They ran on the operator's MacBook on 2026-12-27, before the readers were
written, and read much as those do now.

**The sensors.** The controller answered without a password: 186 keys that begin with `T` and hold a `flt `. `Tp…` are
30 of them, the hottest at 53.5; `Te…` are 3, the hottest at 56.4. The sensors of `IOHIDEventSystemClient` sit on the
power unit: `PMU tdie` read 38. `PMU tcal` is a fixed 51.9 and no temperature, so the reader leaves it out.

**What the schedule costs**, measured over ten minutes with the record written to SQLite. This is the probe's figure; the
engine's own comes from `make cost`:

| schedule | of one core | memory |
|---|---|---|
| everything once a minute: the load, `ps`, a print of the domain `gui/<uid>`, a print for each of the 15 services in it that are not Apple's | 0.29% | 6 MB |
| the load and `ps` every 5 seconds, the services once a minute | 1.71% | 9 MB |

- A print of the whole domain took 72 ms, 5 of them CPU. The dictionaries took 5 ms, inside the process, and list the
  services of both of the user's domains.
- The services of `user/<uid>` were not printed in these rounds. Each more is 6 ms of CPU a minute, 0.01% of one core.
- The run counts of all of Apple's services, 450 prints, would take about 38 seconds.

## The look

From the probe `look`:

- A view in a window that is never shown is drawn into a picture, on the operator's Mac and on GitHub's runner.
  The grounds, the type and the layout are right. The runner's picture has one pixel a point, the MacBook's two.
- In such a picture the system's controls are drawn as in a window that is not in front: a switch that is on and
  the prominent button are grey. Their tint can be judged on a real screen only.
- The window's three buttons stand 9 pt from the top with a hidden title bar, and 19 pt with an empty unified
  toolbar. Moved by hand to 18 pt, they are back at 9 after a resize: the place must be set again at each layout.

From the tests of the popover, which open it on the screen of GitHub's runner (2026-12-28):

- The popover of the system can hold the ground of the design. With `hasFullSizeContent` the view fills its window from
  edge to edge, also under the arrow, and none of the system's material shows through in the picture that the view draws
  of itself. How it looks on a real screen, with its edge and its shadow, is not seen yet.
- The room for the arrow is 13 pt, and it lies on all four sides, not on that of the arrow alone. So the size to ask for
  is 26 pt more each way than what the design draws; without it the content had 294 × 221 pt in place of 320 × 247.
- Its window can take the keys, and they reach the view when they are sent to it. In a test no click makes the app the
  active one, and then the window is not in front: that a click does it is still to be seen.

From the tests of the window and its pictures (2026-12-28):

- **The three buttons** stay 18 pt from the top and from the left, on the sidebar, after a resize, a move and a new layout. They are
  placed again after each layout of the window: macOS tells of most of the times that it moves them, but not of all.
  They are 14 pt wide and 23 pt apart, where the frames have 12 and 20. The room that macOS has for them ends just
  below them, 32 pt from the top. A control of ours that stands in that room, as in the header, still takes its clicks.
- **The list of the system** as a sidebar takes the ground of the design. But the chosen item gets a colour of macOS,
  which came out black in the picture, and the items stand 32 pt apart. So the sidebar is drawn by the app, as section 10 says.
- **Whether a window can be seen**, macOS tells in `occlusionState`. On the runner it says of each window that it is not
  seen, also of one in front. So there it proves nothing.
- macOS moves a window that opens partly under the Dock above it.
- **One copy at a time:** the running app holds a lock (`flock`) on the file `lock` in its data folder, and that alone
  says that a copy runs (plan 11, D7). A second start finds it held, and asks the first to open its window through a port
  with the app's bundle identifier as its name. With the lock free, a start is the first, also when somebody else has
  that name. `make trial` proves the two starts with two processes.

## GitHub's runner

A run may find no Mac: on 2026-12-27 two of seven jobs were cancelled after 15 minutes without one, and later that day
one commit was cancelled four times before it ran. A job on the label `macos-26` never started.
