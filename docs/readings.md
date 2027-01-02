# Readings

**For each value on screen: where it is read, what one reading costs, and what stands in its place when macOS does not
give it.** Nothing here asks for a password. `make readings` prints the values of this Mac, each with how it was read
and the time it took; one that macOS does not give reads `not available`. How to add a reading is in
[extending.md](extending.md#a-reading), and what is done with what is read in [security.md](security.md).

The values come through the system's own interfaces. Where those refuse, or have none for a value, the app runs one of
[three system tools](#the-runner). A reader lies behind an interface, and `Sources/LanternKit/Mac/Mac.swift` holds them
all: `Mac.real` is this Mac, and a test or a picture puts a pretend one in its place.

The times are those of one reading on the operator's MacBook (M1 Pro, 10 cores, 16 GB, macOS 27), of the app's code
or, where it has none, of a trial program. `not timed` means that no figure was taken down.

## How often

| what | on mains | on battery |
|---|---|---|
| the load and the processes | 60 s; 5 s with a screen open; 10 s while busy | 300 s; 10 s while busy |
| on mains or on battery | with the load, and each 5 s with a screen open | the same |
| a row of the record, with the load and the processes | 60 s | 300 s |
| the services | 60 s | 300 s |
| the health | 1 hour | 6 hours |

- A screen is the popover or the window. It does not change how often the services or the health are read.
- The first health reading comes 10 s after the engine's first tick. The battery and the SSD go through a slow tool and
  are asked once a calendar day for an answer: without one, again with the next health reading, three times a day at
  the most; a new start of the app may add one try.
- A reading of the health that gives nothing leaves what was read earlier the same day, with its time. On a later day
  the value reads `not available`.
- After a sleep, or a time in which the engine was held up, the load is read at once; the services 15 s later, and on
  battery the processes too; the health no sooner.
- A reading inside the app that hangs holds up no other: who asked goes on after a limit, and the reader is not asked
  again until it answers. Every limit is listed in [limits.md](limits.md).
- When the engine costs too much, the services and then the processes are read less often
  (`Sources/LanternKit/Engine/Thrift.swift`). The load never is.

## Load

| value | read with | reader | how often | one reading took | when macOS gives none |
|---|---|---|---|---|---|
| the load over 1, 5 and 15 minutes, and the cores | `getloadavg`, `ProcessInfo` | `Sources/LanternKit/Mac/Load.swift` | as the load | not timed | after three readings missed in a row there is no data: the popover's rows and the Load view read `reading`, the icon says `no data yet` |
| every process of every user: id, parent, user, resident memory, CPU time, path | `ps` | `Sources/LanternKit/Mac/Processes.swift` | as the processes | 100 ms | the list of the reading before stays |
| the app that a process belongs to | the path and the chain of parents, from `ps` | `Sources/LanternKit/Rules/AppFinder.swift` | with the processes | not timed | the column `App` is empty |
| whether the Mac slept, and how long | `ContinuousClock`, which goes on in a sleep, against `SuspendingClock` | `Sources/LanternKit/Engine/EngineTime.swift` | at each tick of the engine | not timed | |

The chart of the last 24 hours, its peaks and what ran then are read from Lantern's own record, not from the Mac.

- **Why `ps`:** code alone reads the processes of its own user and none of root's.
- **CPU use is the CPU time gained between two readings.** `ps` does not say when a process began, so a number that was
  not there at the last reading counts as born since, with all of its CPU time. A process that starts and ends between
  two readings is not seen.
- **Memory is the resident memory of `ps`.** The figure of Activity Monitor is refused for other users' processes.
- A process in no app bundle has the app of its nearest parent that has one; else `macOS` when it lies in a folder of
  the system, and none otherwise. A few processes give a bare name in place of a path.
- A sleep is seen at the first reading after it. The minute in which it began has no row, unless the load was read
  more often then; what the processes used in it is not counted.
- A peak is as long as the readings saw the load above 13 times the cores: one each 10 s once it is busy, from 6 times
  the cores. The minute before the first of these is not in it.

## Hogs

| value | read with | reader | how often | one reading took | when macOS gives none |
|---|---|---|---|---|---|
| processes by CPU time over a day and over 7 days | the rows of the record, made of the readings of `ps` | `Sources/LanternKit/Record/RecordHogs.swift` | a row | not timed | a stretch without a row has no bar |
| every service: label, process id, how the last run ended, program, arguments | `SMCopyAllJobDictionaries` | `Sources/LanternKit/Mac/Services.swift`, `Sources/LanternKit/Mac/LaunchdJobs.swift` | as the services | 5 ms for the user's | `not available`, when no list ever came; else the last one stays |
| one service: its file, state, program, count of runs, how the last one ended | `launchctl print` | `Sources/LanternKit/Mac/ServiceDetail.swift` | as the services, for each that is not Apple's | 71 ms | what an earlier print gave stays; else `Runs` and `Defined in` read `not available` |
| the state: running, idle, failing, crash-looping | the two above, compared from reading to reading | `Sources/LanternKit/Mac/Services.swift`, `Sources/LanternKit/Rules/KnownServices.swift` | as the services | not timed | |
| whether a developer has signed a program | `SecStaticCodeCreateWithPath`, `SecCodeCopySigningInformation` | `Sources/LanternKit/Mac/SecuritySignatureReader.swift` | once for a program | not timed | the service counts as *Other software*, and the program is read again |
| when a service starts | the file that defines it, as a property list | `Sources/LanternKit/Mac/ServiceDefinitionReader.swift` | when its row is opened | not timed | `Starts` reads `not available` |

A service's time in its state, its runs before the last login and how many of them failed are not kept by macOS.
Lantern counts the changes of state and the runs in its record from its first day on.

**The dictionaries**

- Apple has deprecated `SMCopyAllJobDictionaries` and offers nothing in its place. The reader looks it up at run time,
  with `dlopen` and `dlsym`: on a macOS without it the services are `not available`.
- They hold no count of runs and no defining file: only a print of the one service gives those.
- `LastExitStatus` is a wait status: 256 is exit code 1. It is 0 also when no run has ended; only a print says
  `(never exited)`.
- launchd lists a running app as `application.…`. It is no service, and the reader leaves it out.

**The print of one service**

- A user's services lie in two domains of `launchctl`: those with `LimitLoadToSessionType` `Background` print under
  `user/<uid>`, the others under `gui/<uid>`.
- `runs` counts from the login; for the system's, from the start of the Mac.
- For a job that a program has submitted, the line `path` names no file, and counts as no defining file.
- Without a `program` line the program is the first of `arguments`.
- **What stands in the blocks of a print is the service's own:** its arguments, its environment. So `path`, `state` and
  `program` are read from before the first block only, and a service with a line break in its label, its program or an
  argument is not printed at all.
- **A line that stands twice is nobody's.** With a second `path`, `state` or `program` before the blocks, the print
  proves nothing; a count of runs or a last exit that stands twice is none.

**Who installed a service**

- **Apple's is known by its print alone:** it names a defining file under `/System/Library/`. A label that begins with
  `com.apple.` is no proof, for anybody can give a service one: it only says that the service is expected to be
  Apple's. Such a one stands with Apple's and is printed once, 20 of them at a reading, the user's before the system's.
- After 3 failed prints it stands under *Other software*, and 4 of such are asked again at a reading, by turns, until a
  print succeeds.
- Some of Apple's are defined elsewhere, and stand with *Other software*.
- *Mine* are defined in `~/Library/LaunchAgents`, and what they run lies in the home folder and names no team in its
  signature. All others are *Other software*.
- For an interpreter, such as a shell, `python` or `node`, what it runs is its script, or the command handed to it
  when that names the home folder. Such a script, and one with a known ending that is run by itself, counts as not
  signed, and its file is not opened.
- A file that is not there counts as not signed, and is looked for again.
- **No file in a folder that macOS guards is opened**, neither a program nor a definition, for macOS would ask: such a
  program counts as not signed.

**The counts and the states**

- For each service that is not Apple's the record keeps all its runs, the runs that Lantern saw end, those of them
  that failed, and the last run. All its runs begin with macOS's own count at the first sight; those seen and those
  that failed begin at 0.
- A run is seen when the reading before is at most 10 minutes of waking time old. What ran otherwise is in the count
  of runs alone. Of the runs between two readings all count as failed when the last one did: macOS gives only that one.
- A lower count than before is that of a new login, and is added whole. A login that leaves the count as high is not
  seen.
- **Apple's run counts are not read each minute:** the Hogs view asks for them, one service at a time, for the rows on
  screen.
- **A failed start has no time.** When the count has grown and the last run ended with an error, all that ended since
  count as failed starts of that reading. Of Apple's, which are not printed each time, a new process id after a failed
  exit is one failed start.
- 5 failed starts within 10 minutes are a crash loop. Read each 5 minutes, one of Apple's cannot be told to loop.
- **Signals 9 and 15 are no failure:** with 9 macOS ends a service that has nothing to do, and with 15 launchd asks
  one to stop.

## Disk

| value | read with | reader | how often | one reading took | when macOS gives none |
|---|---|---|---|---|---|
| the size of the disk and its free space | `statfs` on `/System/Volumes/Data` | `Sources/LanternKit/Mac/Disk.swift` | as the load | not timed | what was read earlier the same day stays; else `not available` |
| the size of a known place or a folder | `fts`, with `FTS_PHYSICAL` and `FTS_XDEV` | `Sources/LanternKit/Mac/FolderScan.swift`, `Sources/LanternKit/Mac/FolderWalk.swift` | a scan | 113 ms for a build folder; 2.8 s for 3 GB | `not found`, `not allowed`, `not on this Mac` or `not read` |
| when a place was last used | the newest access or change date of its files, in the same walk | `Sources/LanternKit/Mac/FolderScan.swift` | a scan | with the size | `empty` for a place without files |
| the dependency folders and their projects | one `fts` walk of each code folder, 8 levels down | `Sources/LanternKit/Mac/ProjectSearch.swift` | a scan | not timed | a line names the code folder that could not be read |
| when a project was last touched | the newest change date of its files, without its dependency folders and `.git` | `Sources/LanternKit/Mac/ProjectSearch.swift` | a scan | with the walk | `not available` |

**A scan** starts with *Rescan*. After the first one it also starts by itself, a day after the last began, on mains
only. It runs on a thread of its own at the lowest priority (`Sources/LanternKit/Mac/ScanThread.swift`). The four
places that macOS does not guard, 37 GB in all, took 50 s, with 23 s of CPU.

- **The free space is the figure of `df`.** What macOS could clear when it needs room is not counted.
- A size on disk is counted in thousands, as Finder does (`Sources/LanternKit/Screens/BytesInWords.swift`).
- It counts as `du` does: the space on the disk, a link itself and not what it leads to, nothing beyond the volume that
  it started on, and a file with several hard links once. A scan keeps up to 250 000 such files in mind for a place or
  a project; past that one is counted each time it is seen, so that a size is then too high, never too low.
- **The size of a place that was read in part is a lower bound:** what was refused below it is not in it, and no words
  say so. A place of which no file could be read, while something was refused, is `not allowed`. One whose walk an
  error cuts off is `not read`.
- A walk changes no access date.
- A dependency folder is `node_modules`, by its name alone, or `.venv`, `venv`, `.build`, `target` or `.next` with a
  marker in it or beside it; its project is the nearest folder above with `.git`, or else the first below the code
  folder.
- The code folders of the first start are those of `~/Developer`, `~/Code`, `~/Projects` and `~/src` that are there.
  Settings changes the list.
- The memory of a walk grows with one very full folder, for `fts` keeps all its entries.
- **Guarded folders.** macOS guards folders such as `~/Desktop`, `~/Documents`, `~/Downloads`, iCloud's folders and
  the containers of other apps. A program without Full Disk Access may see one as an empty folder, and is told nothing.
- **A folder that is not on this Mac is not read.** Before anything opens it, `lstat` and `statfs` are asked
  (`Sources/LanternKit/Mac/Whereabouts.swift`): one with the flag `SF_DATALESS`, which a cloud provider has not
  downloaded, or on a volume without `MNT_LOCAL`, such as a share, reads `not on this Mac`. The thread of a scan has
  macOS fetch nothing (`setiopolicy_np`), so a folder below that is not downloaded counts as refused.

## Health

| value | read with | reader | how often | one reading took | when macOS gives none |
|---|---|---|---|---|---|
| on mains or on battery; the charge, which no screen shows | `IOPSCopyPowerSourcesInfo` | `Sources/LanternKit/Mac/Power.swift`, `Sources/LanternKit/Mac/IOKitPowerSources.swift` | see *How often* | not timed | what was known stays; at the start, on mains |
| the battery: cycles, maximum capacity, condition | `system_profiler SPPowerDataType` | `Sources/LanternKit/Mac/Battery.swift` | once a day | 210 ms | `not available`, also when one of the three is missing, and on a Mac without a battery |
| the cycles that the battery is made for | the registry, `AppleSmartBattery`, `DesignCycleCount9C` | `Sources/LanternKit/Mac/IOKitBatteryRegistry.swift` | with the battery | not timed | the line names no design |
| the SSD's self-test | `system_profiler SPNVMeDataType` | `Sources/LanternKit/Mac/Drive.swift` | once a day | 147 ms, with the wear | `not available`; the wear may still be there |
| the SSD's wear and the data written | the drive's page on health, through `IONVMeSMARTInterface` | `Sources/LanternKit/Mac/DrivePlugIn.swift`, `Sources/LanternKit/Mac/DrivePage.swift` | with the self-test | with the self-test | `Wear: not available.` |
| the thermal state | `ProcessInfo.thermalState` | `Sources/LanternKit/Mac/Heat.swift` | as the health | not timed | `not available` |
| the degrees of the hottest core | `AppleSMC`, the System Management Controller | `Sources/LanternKit/Mac/Temperatures.swift`, `Sources/LanternKit/Mac/ControllerSensors.swift`, `Sources/LanternKit/Mac/AppleSMC.swift` | as the health | 55 ms the first time | `Degrees: not available.` |
| the memory, the swap and what is used of it | `sysctlbyname`: `hw.memsize`, `vm.swapusage` | `Sources/LanternKit/Mac/Memory.swift` | as the health | not timed | `Swap: not available.` |
| the memory pressure | `sysctlbyname`: `kern.memorystatus_vm_pressure_level` | `Sources/LanternKit/Mac/Memory.swift` | as the health | not timed | `not available`; without the swap too, the row reads so |
| the crashes of 30 days, and the newest | the first line of each `.ips` file in the `DiagnosticReports` folders | `Sources/LanternKit/Mac/CrashReports.swift` | as the health | not timed | `not available` when both folders are refused |

- **Battery.** The percentage is the system's own figure, as System Information shows it; the capacities in the
  registry make another one. The tool says `Good` where System Information says `Normal`: both read as `Normal`, and
  are *ok*. Any other condition is *warn*.
- The cycles that the battery is made for are not those of the power sources, whose figure is wrong.
- **SSD.** The self-test and the wear are two sources, and each may be missing alone. The page on health is that of the
  Mac's own drive, not of an external one; the percentage used can go past 100. macOS may list more than one entry that
  says it has the page: the first that gives one that can be right counts.
- Without a wear, `make readings` names the step at which each entry gave up, with IOKit's code:

  | the code | what it means |
  |---|---|
  | `0xe00002c1`, `0xe00002e2` | a refusal: not privileged, not permitted |
  | `no plug-in, 0xe00002c7`, `no interface`, `an empty …`, `a page that cannot be right` | a fault of the reader |
  | `no drive to ask` | a fault, when `ioreg` does list a drive |
  | `no plug-in, 0xe00002be` and any other | either: a plug-in that cannot start always gives this one, whatever kept it |

- **The hours above nominal, and of memory pressure above normal,** are the engine's own: a reading stands for the time
  since the one before, at most one interval, without the time asleep. The first one after a start stands for nothing.
- **Degrees.** Apple does not document the controller. The app takes its keys that begin with `Tp` and `Te` for the
  cores, and leaves out what is not between 0 and 150. The figure is the hottest of them.
- **That `Te` sit on the cores is not certain on the operator's Mac.** There a `Te` was once the hottest of all, 56.4
  against 53.5 of the `Tp`, and in three later readings a `Tp` was the hotter. A `Te` that is no core makes the figure
  too high.
- The first reading of the degrees is the slow one: it lists all the keys of the controller. The reader keeps the list,
  and asks again about a key for which the controller did not answer.
- **Crashes.** macOS moves a report into `Retired`, a folder below, which is read too. A crash is `"bug_type":"309"`;
  a report of a hang is left out. A folder or a report that may not be read is left out of the count, and nothing says
  so.

## Notifications and settings

| value | read with | reader | how often | one reading took | when macOS gives none |
|---|---|---|---|---|---|
| whether the user lets Lantern notify | `UNUserNotificationCenter`, `getNotificationSettings` | `Sources/LanternOutside/MacNoticeCenter.swift` | when Settings is opened, when the app becomes active with it open, and before a notification | not timed | refused: both switches are disabled, with the line `Turned off in System Settings` |
| whether Lantern is in the login items | `SMAppService.mainApp.status` | `Sources/LanternOutside/MacLoginItems.swift` | at each start, and while Settings is shown | not timed | turned off there: the switch is off, and says so |

- The same centre asks and sends: `requestAuthorization` at the first moment that a notification would be sent, then
  `add`, without a sound.
- Only an app in a bundle has notifications. A trial and a program without a bundle say what they would send.

## What Lantern costs

No screen shows it. The engine reads it with each row, for when to give way, and `make cost` holds it to its limits.

| value | read with | reader | one reading took | when macOS gives none |
|---|---|---|---|---|
| the CPU time of the process, and of the tools it has started | `getrusage`, for itself and its children | `Sources/LanternKit/Mac/OwnCost.swift` | not timed | nothing is weighed |
| the CPU time of its main thread, on which it draws | `thread_info`, `THREAD_BASIC_INFO` | `Sources/LanternKit/Mac/OwnCost.swift` | not timed | counts as none |
| its memory as Activity Monitor shows it, now and at its highest | `task_info`, `phys_footprint` | `Sources/LanternKit/Mac/OwnCost.swift` | not timed | nothing is weighed |

- A tool counts once it has ended and the runner has asked for its end, also `ps`, which runs as root.
- What macOS does for the app elsewhere is in no figure: launchd, which answers each `launchctl print`, for one.
- The app tells macOS what it does (`Sources/LanternOutside/MacAppActivities.swift`): `.background` with no screen
  open, `.userInitiatedAllowingIdleSystemSleep` with one.

## The runner

`Sources/LanternKit/Mac/SystemToolRunner.swift` is the one place that starts a process in the app. It starts a tool by
its full path, without a shell, with `LC_ALL=en_US.UTF-8` as its whole environment. It stops it, with all that it
started, after 2 s, `system_profiler` after 10 s, or once it has written more than 4 MB. A tool that is late or fails
gives no value. These are the commands, and no others:

```
/bin/ps -axww -o pid=,ppid=,uid=,rss=,time=,comm=
/bin/launchctl print <domain>        the domain: system, gui/<uid> or user/<uid>
/bin/launchctl print <domain>/<label>
/usr/sbin/system_profiler SPPowerDataType -json
/usr/sbin/system_profiler SPNVMeDataType -json
```

**A tool answers by the kind of the process that started it.** Below a program that runs translated, such as a shell
built for Intel, `system_profiler` answers as on an Intel Mac, without the maximum capacity: the battery then reads
`not available`. An app started from Finder or at login is not below such a program, and `make` stops in one.

## What macOS keeps of its own accord

- The system's folder panel (`Add folder`) keeps the folder that it was in last in the app's preferences, outside
  Lantern's data folder. macOS keeps the place of the icon in the menu bar there too. The app writes neither, and reads
  neither.

## What GitHub's Mac lacks

It is a virtual Mac: no battery, no sensors, and no drive that System Information lists. The `Live…` tests that need
the drive or the sensors are skipped there.
