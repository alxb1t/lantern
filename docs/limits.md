# Limits and words

**The limits that Lantern goes by, and the words the code uses.** A limit is changed in
`Sources/LanternKit/Rules/Limits.swift`, or [beside its code](#kept-elsewhere) where only one reader, screen or file
needs it. A test holds each row of these tables to the code: the column *value* is the code's own text. A number that
is written in place where it is used has no row, such as the 40 characters of a short name or the 10 s that a second
start waits for the running copy. Nor has a token of the design in `Sources/LanternLook/Tokens/`, such as the smallest
size of the window. What was decided and binds is in [decisions.md](decisions.md), and how the engine uses the times in
[how-it-works.md](how-it-works.md). How to add a limit is in [extending.md](extending.md#a-limit).

## The load

| name | value | in plain words | what it decides |
|---|---|---|---|
| `busyLoad` | `6.0` | 6 times the cores | from here on the load is *busy* |
| `overloadedLoad` | `13.0` | 13 times the cores | above it the load is *overloaded* |
| `peakIsOver` | `Duration.seconds(300)` | 5 minutes | a peak ends when the load was not seen above the limit of the overload for so long |
| `shortestPeak` | `Duration.seconds(120)` | 2 minutes | a shorter peak is not marked |
| `shortestHistory` | `Duration.seconds(600)` | 10 minutes | before so much is recorded, the chart of the last hour says that there is no history yet |

## The schedule

| name | value | in plain words | what it decides |
|---|---|---|---|
| `minuteOnMains` | `Duration.seconds(60)` | 1 minute | a row of the record, and the load and processes read at its end, on mains |
| `minuteOnBattery` | `Duration.seconds(300)` | 5 minutes | the same on battery |
| `screenOpen` | `Duration.seconds(5)` | 5 seconds | load and processes with the popover or window open, on mains; what the Mac runs on, on either |
| `busy` | `Duration.seconds(10)` | 10 seconds | load and processes while the load is busy |
| `servicesOnMains` | `Duration.seconds(60)` | 1 minute | the services, on mains |
| `servicesOnBattery` | `Duration.seconds(300)` | 5 minutes | the services, on battery |
| `healthOnMains` | `Duration.seconds(3_600)` | 1 hour | the health, on mains |
| `healthOnBattery` | `Duration.seconds(6 * 3_600)` | 6 hours | the health, on battery |
| `healthAfterStart` | `Duration.seconds(10)` | 10 seconds | so long after the first tick the health is first read |
| `triesOfADay` | `3` | 3 times | how often in a day the battery and the SSD are asked while their tool gives no answer |
| `lateness` | `0.1` | a tenth of the time between two readings of the load or the power | how much later than its time a reading may come, so that macOS wakes the processor once for many |

## Patience

| name | value | in plain words | what it decides |
|---|---|---|---|
| `tool` | `Duration.seconds(2)` | 2 seconds | `ps` or `launchctl print` is then stopped |
| `profiler` | `Duration.seconds(10)` | 10 seconds | `system_profiler` is then stopped |
| `patience` | `Duration.seconds(3)` | 3 seconds | a reading that has not come by then is missed |
| `patienceWithServices` | `Duration.seconds(120)` | 2 minutes | the same for the services, some thirty tools one after the other |
| `patienceWithHealth` | `Duration.seconds(30)` | 30 seconds | the same for each value of the health |
| `missedReadings` | `3` | 3 readings | so many missed in a row and what was read last is too old to show, or for a row to go on from |
| `mostToolOutput` | `4 * 1_024 * 1_024` | 4 MB | a tool that writes more is stopped, as a late one |
| `mostDefinition` | `1_024 * 1_024` | 1 MB | the largest file that is read as the definition of a service |
| `longestEnd` | `Duration.seconds(5)` | 5 seconds | so long after its end was asked for the app ends, whatever has not returned |

## Cost

| name | value | in plain words | what it decides |
|---|---|---|---|
| `cost` | `0.01` | 1% of one core | the CPU the app may use, on average over a day, without its drawing and its scans; above it the schedule gives way |
| `memoryBytes` | `60 * 1_024 * 1_024` | 60 MB | the memory with no window open, which `make cost-app` judges |
| `memoryWithAWindowBytes` | `90 * 1_024 * 1_024` | 90 MB | the memory with the window open, which `make cost-app WINDOW=1` judges |
| `costDay` | `Duration.seconds(86_400)` | 1 day of waking time | the time of the average |
| `costIsKnown` | `Duration.seconds(600)` | 10 minutes | so much time without a screen makes the cost known; also the least time between two steps |
| `costIsKnownWithScreen` | `Duration.seconds(3_600)` | 1 hour | so much time in all, when there was next to none without a screen |
| `givingWay` | `[ GivingWay(services: .seconds(120)), GivingWay(services: .seconds(300)), GivingWay(services: .seconds(300), processes: .seconds(20)), GivingWay(services: .seconds(300), processes: .seconds(60)), ]` | services at 2 and then 5 minutes, then processes at 20 and 60 seconds | the steps, one after the other, by which the schedule gives way |
| `costWithRoom` | `0.5` | half the limit | below it there is room to go one step back |
| `wayBack` | `Duration.seconds(3_600)` | 1 hour | so long after the last step before one is taken back |

## Sleep

| name | value | in plain words | what it decides |
|---|---|---|---|
| `noSleep` | `Duration.seconds(1)` | 1 second | a smaller difference between the two clocks is no sleep |
| `shortWake` | `Duration.seconds(60)` | 1 minute | two sleeps with less awake and no row between them are one |
| `afterAWake` | `Duration.seconds(15)` | 15 seconds | after a sleep the services, and on battery the processes, wait so long; the health no sooner |

## The services

| name | value | in plain words | what it decides |
|---|---|---|---|
| `crashLoop` | `5` | 5 failed starts | so many within the time below are a crash loop |
| `crashLoopTime` | `Duration.seconds(600)` | 10 minutes | the time of a crash loop, and how fresh the last count of runs has to be |
| `checksAtAReading` | `20` | 20 services | how many of Apple's by their label are printed at one reading to see which file defines them |
| `failedChecks` | `3` | 3 failed prints | such a service then stands with the others, not with Apple's |
| `failedPrintsAtAReading` | `4` | 4 services | how many of those are asked again at a reading, within the 20 above |

## The record

| name | value | in plain words | what it decides |
|---|---|---|---|
| `processesOfAMinute` | `15` | 15 processes | the processes that a row keeps, those with the most CPU time |
| `rowsAreKept` | `Duration.seconds(30 * 86_400)` | 30 days | how long a row, its processes and a sleep are kept |
| `cleaning` | `Duration.seconds(86_400)` | 1 day | how often old rows are deleted; the most a date is believed to have moved since |
| `waitForTheRecord` | `Duration.seconds(2)` | 2 seconds | how long the record waits for a lock that another holds |
| `clockIsPutRight` | `Duration.seconds(5)` | 5 seconds | a clock put back by no more than this makes no row give way to a newer one |
| `mostCores` | `100_000` | 100,000 cores | a row that says more cores, or none, is damaged and left out |
| `mostScalarsOfAShortName` | `160` | 160 scalars | the most of a name in a notification or in the line of Health, before its `…` |

## The scan and the disk

| name | value | in plain words | what it decides |
|---|---|---|---|
| `betweenDailyScans` | `Duration.seconds(86_400)` | 1 day | a scan starts by itself so long after the start of the last full one |
| `mostLinkedFiles` | `250_000` | 250,000 files | the most files with several links that a scan keeps in mind as counted, for a place or a project |
| `entriesToAClockReading` | `256` | 256 entries | how often a scan reads what it has used of the processor |
| `watchFreeDisk` | `0.1` | 10% free | below it Disk is at *watch* |
| `warnFreeDisk` | `0.05` | 5% free | below it Disk is at *warn* |

## Health

| name | value | in plain words | what it decides |
|---|---|---|---|
| `watchWearPercent` | `80` | 80% worn | from here on the SSD is at *watch* |
| `warnWearPercent` | `100` | 100% worn | from here on the SSD is at *warn*, and it is told |
| `batteryTrendLine` | `80` | 80% of design | where the dotted line stands in the battery's trend; it is no state |

## Notifications

| name | value | in plain words | what it decides |
|---|---|---|---|
| `overloadIsTold` | `Duration.seconds(300)` | 5 minutes | the load was above the limit of the overload without a break for so long |
| `betweenOverloadNotices` | `Duration.seconds(3_600)` | 1 hour | no second overload notice sooner |

## Kept elsewhere

What one reader, screen or file alone goes by stands beside its code.

| name | value | in plain words | what it decides | file |
|---|---|---|---|---|
| `days` | `30` | 30 days | how far back crash reports are counted | `Sources/LanternKit/Mac/CrashReports.swift` |
| `deepest` | `8` | 8 levels | how deep a code folder is searched for dependency folders | `Sources/LanternKit/Mac/ProjectSearch.swift` |
| `counts` | `0...1_000_000_000` | 0 to a thousand million | what a count of runs in a print can be | `Sources/LanternKit/Mac/ServiceDetail.swift` |
| `hold` | `CGSize(width: 100, height: 24)` | 100 by 24 points | how much of the window's top must be on a screen to leave its place as it was | `Sources/LanternKit/Record/WindowPlace.swift` |
| `oldDays` | `90` | 90 days | unused or untouched for so long is *old* | `Sources/LanternKit/Screens/ClockStyle.swift` |
| `largeBytes` | `5_000_000_000` | 5 GB | a known place of this size, and old, stands out | `Sources/LanternKit/Screens/DiskContentPlaces.swift` |
| `longestPath` | `32` | 32 characters | a longer path loses the folders in its middle | `Sources/LanternKit/Screens/DiskContentPlaces.swift` |
| `shortest` | `3` | 3 projects | how many the short list of dependency folders has | `Sources/LanternKit/Screens/DiskContentProjects.swift` |
| `largeBytes` | `1_000_000_000` | 1 GB | dependency folders of this size, in an old project, stand out | `Sources/LanternKit/Screens/DiskContentProjects.swift` |
| `weeks` | `52` | a year | the time scale of a trend of the health | `Sources/LanternKit/Screens/HealthTrend.swift` |
| `firstWeeksDays` | `8 * 7` | 8 weeks | while the record is younger, the line of the battery has a point a day | `Sources/LanternKit/Screens/HealthTrend.swift` |
| `mostProcesses` | `12` | 12 processes | the most that Hogs lists | `Sources/LanternKit/Screens/HogsDay.swift` |
| `shortest` | `5` | 5 services | how many a group shows before `Show … more` | `Sources/LanternKit/Screens/HogsServices.swift` |
| `leastCores` | `0.01` | 1% of one core | a process that uses less is left out of `Using the CPU now` | `Sources/LanternKit/Screens/LoadContent.swift` |
| `mostRows` | `15` | 15 rows | the most of `Using the CPU now` | `Sources/LanternKit/Screens/LoadContent.swift` |
| `barCount` | `144` | 144 bars | the bars of the chart of 24 hours | `Sources/LanternKit/Screens/LoadDay.swift` |
| `barLength` | `600.0` | 10 minutes | the time of one of them | `Sources/LanternKit/Screens/LoadDay.swift` |

## Words

| word | what it is |
|---|---|
| row | `Minute`, one line of the record: a minute on mains, five on battery. Also a line of a list on a screen |
| stretch | a time from one moment to another. Also `Stretch`, what the engine gathers for the next row |
| peak | `Peak`, a time with the load above the limit of the overload, which goes on over a short dip |
| hog | `HogsDay.Hog`, the processes of one name with the CPU time they used over a day or a week |
| moment | `Moment`, one time by three clocks. On the chart, ten minutes that were chosen |
| busy | the level of a load from 6 times the cores up to the limit of the overload |
| overloaded | a load above 13 times the cores |
| watch | the middle of the three states: *ok*, *watch*, *warn* (`Status`) |
| warn | the worst state: it puts the dot on the icon, and a value of the health at it is told |
| known place | `KnownPlace`, a folder of the home folder that is known to fill up |
| code folder | a folder in which projects with dependency folders are looked for (`CodeFolder`) |
| asker | `Asker`, which asks one reader on a queue of its own and waits for a limited time |
| scene | a pretend state for the pictures and tests, such as `LoadScene` |
| session | what keeps a view or the settings while it is used, such as `LoadSession` |
| content | what a screen says, with none of how it looks, such as `LoadContent` |

Some words mean more than one thing:

| word | meanings |
|---|---|
| busy | the level of the load; in the schedule, a load of 6 times the cores or more, the overload too |
| stretch | `Stretch` of the engine; `Thrift`'s own `Stretch`, between two looks at the cost; any time span; a bar of a row chart in Hogs |
| errand | `Errand`, one kind of work of the schedule; `Errands`, what a session has asked for and waits for |
| `Mac` | the struct that holds the readers; the computer itself |
| `Look` | a type that says how a thing is drawn (`RowLook`, `IconLook`, `SignLook`); the library `LanternLook` |
| `Topic` | what the code calls a view (`load`, `hogs`, `disk`, `health`); "view" is also a SwiftUI view |
| `Minute` | a row of the record, which is five minutes long on battery |
