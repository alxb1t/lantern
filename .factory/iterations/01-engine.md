# Iteration 1 — Engine · settled 2026-12-27

**The part with no screen: it reads the Mac on a schedule, keeps the history in one file, turns readings into *ok*,
*watch* and *warn*, and answers what a screen will ask. Its cost is measured.**

- **Where:** a cloud session, with GitHub's Mac as the compiler. The points that name the operator's Mac wait
  for the Mac pass (`docs/mac-pass.md`). **Needs on `main`:** 0. **After it:** 2.
- **Design:** no screen. `docs/design/SPEC.md` sections 2 (the states and their rules), 5.1 (peaks, and what is
  recorded) and 8 (the schedule, and "no data").

## What is made

| | what | why |
|---|---|---|
| 1 | the schedule of section 8, on mains and on battery, with D1 added | the app must not become a hog itself |
| 2 | the record, one SQLite file: each minute the load and the 15 heaviest processes; each change of a service's state; each health value once a day | the chart, the peaks and the trends are read from it |
| 3 | minute rows kept 30 days, health rows for good | trends need years, peaks need a day of minutes |
| 4 | the rules of section 2, with D2 | a state comes from fixed rules, with no judgement |
| 5 | peaks; "no data" after three missed readings; a gap for the time the Mac slept | the design's rules, each in one place |
| 6 | one interface that answers a screen's questions: now, the last hour, the last 24 hours, the processes of a moment or a peak, a process's CPU time over a day and over 7 days, the services with their states, a health value with its trend | no screen opens the file itself |
| 7 | a reader for the memory pressure | D2 needs it, and iteration 0 did not make it |
| 8 | `make engine`, which runs the engine by itself; `make cost`, which measures it against the limit | D3 |

## Decisions

| | decision | by |
|---|---|---|
| D1 | while the load is 0.6 × the cores or more, the processes are read every 10 seconds, not every minute; the record stays one row a minute, with a process's CPU summed over it | operator |
| D2 | Memory's state comes from the pressure that macOS reports: *ok* when normal, *watch* at warning, *warn* at critical. The swap is shown and has no state. This replaces the design's limit of 6 GB of swap | operator |
| D3 | the cost limit is the brief's target: under 1% of one core and under 60 MB. When the engine is over it, the schedule yields in this order: the services are read less often, then the processes; the load is the last to give way. The run does not stop for it, and the report says what gave way | operator |
| D4 | the record is by process name, not by process number: all processes of one name in a minute are one row, with the app they belong to | agent |
| D5 | a process's CPU in a minute is the CPU time it gained between readings. One that is born and gone between two readings is lost, which D1 makes rare | agent |
| D6 | a service's history is its changes of state, each with the time it began: no minute rows for services | agent |
| D7 | run counts are read for the services that are not Apple's, each minute, through `launchctl print`. Apple's are judged by a new process number after a failed exit | agent |
| D8 | a health value is read each hour, and each 6 hours on battery; the record keeps one row a day, the day's last reading. Heat also keeps the hours above nominal of that day; crashes the reports of that day. The disk's free space is read and kept with them | agent |
| D9 | the data folder is `LANTERN_FOLDER`, else `~/Library/Application Support/Lantern`. The file carries a version; a file from a newer version is refused and left as it is | agent |
| D10 | the engine takes its time from an interface, so that a test moves the clock | agent |
| D11 | the time the Mac slept leaves no rows. It is told from what macOS says of sleep and wake, and from a jump of the clock | agent |
| D12 | the interface has a switch for "a screen is open", which makes the load read every 5 seconds. Iteration 2 turns it | agent |
| D13 | the disk scan is not made here. Iteration 5 adds it to the schedule | agent |
| D14 | `engine` and `cost` are programs of the package; the engine will run inside the app's own process | agent |
| D15 | every limit of section 2 and section 8 has one name in one file | agent |
| D16 | the app a process belongs to is found at the reading, by decision D2 of plan 03: the app whose bundle holds its program, the outermost for a helper; outside any bundle, the app of the nearest parent that has one; `macOS` for one of Apple's system programs with no such parent; else nothing. Settled with plan 03 | operator |
| D17 | Crashes carries no state. The engine keeps the count of the last 30 days and the newest report, and gives no *watch* and no *warn* for them. This replaces the design's limits of 10 and 25. Settled after the probe, with plan 06 (D12) | operator |

## Facts

- Section 2 gives the limits: the load is busy from 0.6 × the cores and overloaded above 1.0 × the cores; a service
  is failing when its last run ended with an error, and crash-looping at 5 or more failed starts in 10 minutes; the
  disk is *watch* below 10% free and *warn* below 5%; the battery, the SSD and the heat as its table says. Its limits for the crashes are
  not built (D17): the operator's Mac has 44 crash reports in 30 days, 26 of them from Swift's test helper.
- Section 5.1: a peak begins when the load goes above the cores and ends when it stays below for 5 minutes; a peak
  shorter than 2 minutes is not marked. Each minute, the load and the 15 processes with the most CPU.
- Section 8: on battery the minute record becomes a 5-minute record; "no data" is three missed readings of the load
  on the schedule in force.
- Section 14 leaves the limits of sections 2 and 8 open to change: build with them, each in one place (D15).
- On the operator's Mac, 2026-12-27: `ps` for all 686 processes takes 34 ms; `launchctl print` for a whole domain
  5 ms; 29 services are not Apple's. The swap was 8.2 of 9 GB, and the pressure
  level read 2, which is *warning*: by D2, Memory is *watch* on this Mac at that moment.
- Measured in compiled code the same day (`docs/sources.md`, *Tried in code*): the schedule with everything once
  a minute costs 0.29% of one core and 6 MB; with the load and the processes every 5 seconds, 1.71% and 9 MB. The
  limit of D3 is met as the brief words it, as an average over a day; while a screen is open the engine is above it.
- Many of Apple's services show exit status -9 when idle: killed, which is normal. It is no failed run.
- `sysctl kern.memorystatus_vm_pressure_level` is the lead for the pressure: to be tried in code. Its values are
  those of `dispatch/source.h`: 1 normal, 2 warning, 4 critical.

## Done when

- On a pretend Mac, a build of 16 minutes at load 19, made of compilers that each live a few seconds, gives one peak
  that names them, heaviest first.
- A pretend service that fails on each run is *failing*; five failed starts in ten minutes make it *crash-looping*;
  one of Apple's with exit status -9 is *idle*.
- A swap of 8 GB with normal pressure is *ok*.
- A pretend Mac with 44 crash reports in 30 days has no state for Crashes, and Health is *ok*.
- Three missed readings give "no data", and the next reading ends it; on battery the engine is never without data
  between two readings.
- A pretend night asleep leaves a gap in the record, not zeros.
- After a pretend 31 days the minute rows of day 1 are gone and its health rows are not.
- Stopped at any moment and started again, the engine goes on with the same file. A file of a newer version is
  refused and unchanged.
- A test proves that the engine writes nowhere outside its own folder.
- `make cost` is green on the operator's Mac after 20 minutes, and its output says what gave way, if anything did.

## Open

- The cost of the first measurement, and so whether the schedule yields (D3).
- How large the file is after 30 days: measured on a pretend month, and written into `docs/`.
