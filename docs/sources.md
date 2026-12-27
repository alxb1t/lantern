# Where each value is read from

**What the app can read on macOS without a password, and how.** The app reads through the system's own
interfaces, never by running a command. The commands below are what was run in a shell on the operator's MacBook
(M1 Pro, macOS 27.0.1) on 2026-12-26: they show that a value can be had, not how the app gets it.

| state | means |
|---|---|
| **verified** | the command returned the value that day |
| **to be tried** | nobody has run it yet: a lead, not a fact |
| **read in code** | the app's own code returns the value; the row names the interface |

Iteration 00 turns each row into *read in code* or *not available*.

## Load and processes

| value | read with | state |
|---|---|---|
| the load average over 1, 5 and 15 minutes | `sysctl -n vm.loadavg`, `uptime` | verified |
| the number of cores, to read the load against | `sysctl -n hw.ncpu` → 10 | verified |
| each process: CPU now, memory, how long it has run | `ps -Ao pid,pcpu,pmem,etime,comm -r` | verified |
| CPU time a process has used in total, so two samples give its use in between | `ps -Ao pid,time,comm`; in code, the process information calls of `libproc` | to be tried in code |

A process that exits between two samples takes its CPU time with it: a short, heavy process is seen only if a
sample catches it.

## Background services

| value | read with | state |
|---|---|---|
| the user's services: label, process id, last exit status | `launchctl list` | verified |
| one service in detail: state, number of runs, last exit code, the program, its log paths | `launchctl print gui/<uid>/<label>` | verified |
| a system daemon in detail, without a password | `launchctl print system/<label>` | verified |
| where services are defined | `~/Library/LaunchAgents`, `/Library/LaunchAgents`, `/Library/LaunchDaemons` | verified |
| services started by Homebrew | `brew services list` | to be tried: it printed nothing, though a `homebrew.mxcl.redis` agent is installed |

- Many of Apple's own services show status `-9`: killed when idle, which is normal. **A rule must not call
  them failing.**
- The worked example of a failing service: `com.alxb1t.notebook-autocommit`, `runs = 5`, `last exit code = 1`.
- A crash loop shows as a run count that grows between samples with a non-zero exit code.

## Disk

| value | read with | state |
|---|---|---|
| the size of the disk, used and free | `df -h /System/Volumes/Data` | verified |
| the size of a folder | `du -sh <folder>` | verified |
| dependency folders inside projects | `find ~/Developer -maxdepth 5 \( -name node_modules -o -name .venv \) -type d -prune` → 250 | verified |
| when a project was last touched | the newest modification time among its own files, leaving out the dependency folder | to be tried |

- **Folder permissions.** macOS guards `~/Desktop`, `~/Documents`, `~/Downloads`, iCloud folders and other apps'
  containers. A shell started from an app that has Full Disk Access reads them; a fresh app does not, and may be
  refused silently: a scheduled job without that access saw an unreadable folder as an empty one. The app must tell
  "empty" from "not allowed".
- A walk of the whole home folder is slow and heavy on the disk: scan the known places, not everything.

## Health

| value | read with | state |
|---|---|---|
| battery: cycle count, maximum capacity in percent, condition | `system_profiler SPPowerDataType` → 244, 80%, Normal | verified |
| battery: design and present capacity in mAh, the design cycle count | `ioreg -rn AppleSmartBattery` → `DesignCapacity` 8694, `NominalChargeCapacity` 6822, `DesignCycleCount9C` 1000 | verified |
| battery: charge now, on mains or not | `pmset -g batt` | verified |
| SSD: the S.M.A.R.T. status | `system_profiler SPNVMeDataType` → Verified | verified |
| SSD: wear in percent, data written | `smartctl` shows it, but is not installed; reading it in code is | to be tried |
| heat: the thermal state, and any speed limit the system has set | `pmset -g therm`; in code, the process's thermal state | verified |
| heat: degrees | the sensors that apps such as Stats read without a password; `powermetrics` gives them but needs root | to be tried |
| memory: swap used, memory pressure | `sysctl vm.swapusage` → 6.8 of 8 GB; `memory_pressure` | verified |
| crashes: reports on disk | `~/Library/Logs/DiagnosticReports`, `/Library/Logs/DiagnosticReports` → 8 | verified |
| time since the last restart | `uptime` → 4 days | verified |

The battery's 80% comes from System Information; the raw figures give 78%. Show the system's own figure.

## Tried in code, 2026-12-27

`docs/probes/` holds four small programs that read as the app will: compiled Swift, and one runner that starts a
system tool by its full path, without a shell. They ran on the operator's MacBook, beside another build, so the
times are those of a busy Mac. Where a row above disagrees, this section is the newer.

| value | how the probe read it | what came back |
|---|---|---|
| the load, the cores | `getloadavg`, `ProcessInfo` | at once |
| every process, of every user: process id, parent, user, memory, CPU time so far, path | `/bin/ps -axo pid=,ppid=,uid=,rss=,time=,comm=` | 644 processes, 207 of other users, in 100 ms; 33 ms of CPU |
| the app of a process, by plan 03 | the path, then the chain of parents | 252 an app, 94 of them through a parent; 376 `macOS`; 16 nothing |
| every service of the user's session, with its process id | `/bin/launchctl print gui/<uid>`: the rows of `services = {` are `pid status label`, split by spaces and a tab | 482 rows in 72 ms; 5 ms of CPU |
| every service of the system, without a password | `/bin/launchctl print system` | 434 rows; one service prints too |
| one service: `path`, `state`, `program`, `runs`, `last exit code` | `/bin/launchctl print gui/<uid>/<label>` | 71 ms each, 6 ms of CPU. A third have no `program` line: the program is then the first of `arguments` |
| the job dictionaries | `SMCopyAllJobDictionaries(kSMDomainUserLaunchd)` | 571 jobs in 5 ms, inside the process. Deprecated: with warnings as errors it builds only with `-Wwarning DeprecatedDeclaration`, or when the symbol is found at run time |
| whether a program is signed by a developer | `SecStaticCodeCreateWithPath`, `SecCodeCopySigningInformation` | a team for a developer's app; none for Apple's; "not signed" for a script |
| battery | `system_profiler SPPowerDataType -json` | 80%, "Good", 244 cycles, in 0.3 s. The registry has the cycles, and no health key at its top |
| SSD | `system_profiler SPNVMeDataType -json` | `smart_status` Verified, in 0.2 s. Wear was not tried in code |
| heat: the state | `ProcessInfo.thermalState` | 0 |
| heat: degrees of the chip | the System Management Controller, `AppleSMC`, the keys that begin with `T` and hold a `flt ` | 186 keys answer, without a password. `Tp…`, the cores: 30 keys, hottest 53.5. `Te…`: 3 keys, hottest 56.4 |
| heat: the other sensors | `IOHIDEventSystemClient` | 63 answer, but on this Mac they sit on the power unit, not on the cores: `PMU tdie` read 38. `PMU tcal` is a fixed 51.9 and no temperature |
| memory | `sysctlbyname`, `vm.swapusage` and `kern.memorystatus_vm_pressure_level` | 8.6 of 9 GB swap; level 1, which is normal. An hour before it was 2, warning |
| crash reports | the two `DiagnosticReports` folders **and the folders below them**: macOS moves a report into `Retired`. The kind is in the first line, `"bug_type":"309"` for a crash | 44 crashes in 30 days: 37 the user's, 7 the system's. All readable. 26 come from one test helper |
| disk: free space | `statfs` on `/System/Volumes/Data` | 91.4 of 494.4 GB, counted in thousands; `df -h` counts in 1024s and says 85 of 460. Foundation adds 12 GB that macOS could clear |
| a folder's size, as `du -sk` | `fts`, with `FTS_PHYSICAL` and `FTS_XDEV`: the blocks of each entry, a file with several links once | equal to `du` to the kilobyte, on three places. At the lowest priority: 146 000 entries in 13 s, with 6 s of CPU |

**What the schedule costs**, measured over ten minutes with the record written to SQLite:

| schedule | of one core | memory |
|---|---|---|
| everything once a minute: the load, `ps`, the domain, a print for each of the 15 services that are not Apple's | 0.29% | 6 MB |
| the load and `ps` every 5 seconds, the services once a minute | 1.71% | 9 MB |

- The run counts of all of Apple's services, 450 prints, would take about 38 seconds.
- Of the 482 rows of the user's domain, 15 are services that are not Apple's, and 17 are running apps, which
  launchd lists as `application.…`.
- The second column of a domain's rows is not always an exit status: it reads `-`, `0`, a number, or `(pe)`.

**The look**, from `look`:

- A view in a window that is never shown is drawn into a picture, on the operator's Mac and on GitHub's runner.
  The grounds, the type and the layout are right. The runner's picture has one pixel a point, the MacBook's two.
- In such a picture the system's controls are drawn as in a window that is not in front: a switch that is on and
  the prominent button are grey. Their tint can be judged on a real screen only.
- The window's three buttons stand 9 pt from the top with a hidden title bar, and 19 pt with an empty unified
  toolbar. Moved by hand to 18 pt, they are back at 9 after a resize: the place must be set again at each layout.

**GitHub's runner**, the same afternoon: of seven jobs, three started within 10 seconds, one waited 10 minutes,
and two were cancelled by GitHub after 15 minutes without a runner. A job on the label `macos-26` never started.
