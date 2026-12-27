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
