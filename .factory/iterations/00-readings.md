# Iteration 0 — Readings · settled 2026-12-27

**Every value the app will show, read by the app's own code and printed by `make readings`. It is the trial of the
harness, and the proof that the app can be built.**

- **Where:** a cloud session, with GitHub's Mac as the compiler. The points that name the operator's Mac wait
  for the Mac pass (`docs/mac-pass.md`). **Needs on `main`:** nothing. **After it:** 1.
- **Design:** no screen. `docs/design/SPEC.md` sections 2, 5 and 8 name the values; its section 14 lists the tests
  that this iteration answers, 1 to 3.

## What is made

| | what | why |
|---|---|---|
| 1 | a reader for each kind of value: the load and the cores, the processes, the services, the disk, the battery, the SSD, the heat, the memory, the crash reports | the engine and every view build on them |
| 2 | each reader as an interface, with its real form and a pretend form that a test fills | tests read a pretend Mac |
| 3 | one runner for the three system tools: `/bin/ps`, `/bin/launchctl print`, `/usr/sbin/system_profiler` | D1; the one place that starts a process |
| 4 | `make readings`: one screen with every value, how it was read, and how long the reading took | the proof, seen at a glance |
| 5 | the SSD's self-test and wear, tried through the drive's own interface | D8 |
| 6 | degrees, through the sensor interface | D2 |
| 7 | `docs/sources.md` written anew from what the code gave: each value as *read in code*, *read by a tool* or *not available*, with the interface | the plans of 1 to 7 rest on it |

## Decisions

| | decision | by |
|---|---|---|
| D1 | the app may run three of the system's own tools, read-only, where code is refused: `ps` for the processes, `launchctl print` for a service's run count and the file it is defined in, `system_profiler` where D3 or D8 needs it | operator |
| D2 | degrees come from the sensor interface that Apple does not document; when it gives nothing, the value is *not available* | operator |
| D3 | the battery's health is the system's own figure, as System Information shows it. The code looks for its source; when only `system_profiler` has it, the app asks that, at most once a day | operator |
| D4 | a reader is an interface. The engine and the views will take the interface only, never the real form | agent |
| D5 | `ps` is the one source for the processes, the operator's own too | agent |
| D6 | the services come from `SMCopyAllJobDictionaries`, which Apple has deprecated and which works; `launchctl print` adds the run count and the defining file, for one service at a time. The deprecation must not break the build: `docs/sources.md` names the two ways | agent |
| D7 | the tool runner starts a tool by its full path, with fixed arguments, without a shell, and stops it after 2 seconds. A test proves that nothing else in the package can start a process | agent |
| D8 | the SSD: the self-test and the wear through the drive's own interface in IOKit. When that asks for a password: the self-test from `system_profiler`, and the wear is *not available* | agent |
| D9 | degrees are read from the System Management Controller first, and from the other sensor interface when it gives nothing. `make readings` prints each family of keys once and names the hottest of the cores. Which the app shows is settled in iteration 6 | agent |
| D10 | a value the Mac does not give prints `not available`, and `make readings` still ends with success. A reading that hangs or crashes is a failure | agent |
| D11 | the disk's free space is the figure that `df` shows; a folder's size is its allocated size, as `du` counts it. Both are read and kept in bytes | agent |
| D12 | the sample output of a tool that a test reads is in `Tests/`, with invented names in place of the operator's | agent |
| D13 | `readings` is a program of the package. It is no part of the app | agent |
| D14 | a size on disk is shown in thousands, as Finder shows it: 1 GB is 1 000 000 000 bytes, and the operator's disk reads 494 GB with 91 free. `df -h` and `du -h` count in 1024s and say 460 and 85 of the same bytes. Settled after the probe | operator |
| D15 | memory and swap are shown in 1024s, as macOS shows memory: this Mac has 16 GB. One place in the code turns bytes into words, for each of the two | agent |

## Facts

Tried in a shell and in two Swift scripts on the operator's MacBook, 2026-12-27.

- **Processes.** `proc_listallpids` lists 686. `proc_pidinfo`, with `PROC_PIDTBSDINFO` or `PROC_PIDTASKINFO`, and
  `proc_pid_rusage` answer for the 454 of the user and for none of the 232 of root and other users. `/bin/ps` belongs
  to root with the setuid bit, and `ps -Ao pid=,uid=,time=,rss=,comm=` gives all 686 in 34 ms.
- **Services.** `SMCopyAllJobDictionaries(kSMDomainUserLaunchd)` gives 565 jobs, and 434 for the system's domain:
  `Label`, `PID`, `LastExitStatus`, `Program`, `ProgramArguments`, the two log paths, `OnDemand`. `LastExitStatus` is
  a wait status: 256 is exit code 1. It gives no run count.
- **`launchctl print gui/<uid>/<label>`** gives `path`, `state`, `program`, `runs` and `last exit code`. `runs` counts
  from the login, not from the day the service was installed. The whole domain prints in 5 ms.
- **Battery.** The registry entry `AppleSmartBattery` has `CycleCount` 244 and `DesignCycleCount9C` 1000 at the top,
  and in its `BatteryData` the capacities: `DesignCapacity` 8694, `NominalChargeCapacity` 6772, `AppleRawMaxCapacity`
  6528. Its `CurrentCapacity`, 80, is the charge, not the health. The power sources call gives a `DesignCycleCount`
  of 300, which is wrong for this Mac. `system_profiler SPPowerDataType -json` gives
  `sppower_battery_health_maximum_capacity` "80%", `sppower_battery_health` "Good" and the cycle count, in 0.2 s.
- **SSD.** `system_profiler SPNVMeDataType` gives "S.M.A.R.T. status: Verified" in 0.2 s. The registry has no key
  with that name. `smartctl` is not installed.
- **Degrees.** `IOHIDEventSystemClient`, matched on `PrimaryUsagePage` 0xff00 and `PrimaryUsage` 5, with events of
  type 15: 63 of 64 sensors answered without a password. Their names are such as `PMU tcal` and `PMU tdev6`.
- **The rest in code:** `getloadavg`; `ProcessInfo.thermalState`; `sysctlbyname("vm.swapusage")`; the two
  `DiagnosticReports` folders.
- **GitHub's Mac** takes the check: the run on the base was green in two minutes. It has no battery.
- **Tried again in compiled code the same day:** `docs/sources.md`, *Tried in code*, and the programs in
  `docs/probes/`. Three facts above are corrected there: the sensors of the second interface sit on the power
  unit, and the cores are read from the System Management Controller; crash reports lie in a folder below the two
  folders; the whole domain prints in 72 ms, 5 ms of it CPU.

## Done when

- `make readings` prints on the operator's Mac: the load and the cores; every process with its CPU time, one of
  root's among them; every service with its state, and the run count of one; the disk's size and its free space;
  the size of one folder within 5% of `du`; the battery's cycles and its health as System Information shows them;
  the SSD's self-test; the thermal state and degrees; the swap; the count of crash reports.
- Each line says how the value was read and how long it took. No reading takes longer than 2 seconds.
- A value the Mac does not give prints `not available`, and the command ends with success.
- A test proves that the package can start `ps`, `launchctl` and `system_profiler`, and nothing else.
- Each reader has a test on a pretend Mac, and a test named `Live…` that reads the real one and holds for any Mac.
- `docs/sources.md` has no row left "to be tried".
- `make check` is green on the operator's Mac and on GitHub's, which has no battery.

## Open

- Where the system's own figure for the battery's health comes from, if any interface gives it (D3).
- Whether the drive's own interface answers without a password (D8).
- Whether GitHub's Mac has sensors that answer, and services of a user to list.
