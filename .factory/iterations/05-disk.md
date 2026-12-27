# Iteration 5 — Disk · settled 2026-12-27

**The Disk view: the free space, the known places that fill up with their size and age, and the dependency folders
by project with the day each project was last touched. The scan that reads them runs by a click first, then once a
day.**

- **Where:** a cloud session, with GitHub's Mac as the compiler. The points that name the operator's Mac wait
  for the Mac pass (`docs/mac-pass.md`). **Needs on `main`:** 0 to 4. **After it:** 6.
- **Design:** `docs/design/SPEC.md` sections 5.3 (Disk), 2 (the states of the disk), 8 (the schedule), 10 (Row,
  Panel, Disk bar, Motion), 11, 12. Frames: `disk-scanned`, `disk-scanning`, `disk-first-scan`,
  `disk-not-scanned`, `disk-not-allowed`, `disk-no-code-folders`.

## What is made

| | what | why |
|---|---|---|
| 1 | the free space as the large number, the key, and the two bars on one panel | how full the disk is, and with what |
| 2 | *Known places*, biggest first, in every state of section 5.3: scanned, scanning, first scan, not scanned yet, not allowed, empty, not found | where the space went |
| 3 | *Dependency folders* by project, with the count, the switch `Size` or `Untouched`, and `Show 16 more` | a dead project is told from a live one |
| 4 | the scan, as a part of the engine: by a click first, then once a day on power; `Rescan`; its progress | the heaviest thing the app does stays polite |
| 5 | the code folders, found once at the first start (D2), kept in Lantern's own settings | the list is not empty on the first day |
| 6 | `Open System Settings`, and `Show in Finder` and `Copy path` on a row; the sentence in `AGENTS.md` from plan 04 names all three | they act outside the app and change no file |
| 7 | `make disk`: a real scan of the four places macOS does not guard, set against `du` (D3) | sizes and cost are proven on the operator's Mac |

## How the scan works

- It walks the seven known places, one at a time, and then each code folder.
- In a known place it visits every file below it. It adds up the space each takes on disk, and keeps the newest
  access or change date.
- In a code folder it walks down, at most 8 levels. A folder that is a dependency folder (D1) is measured like a
  known place, and the search does not go inside it. Of every other file it notes the change date only.
- It reads names, sizes and dates. It opens no file.
- The result goes into Lantern's own file. The view shows the last full scan; while a scan runs, a place that is
  not read again yet keeps its older size, in grey.
- The free space does not come from the scan: it is asked from macOS at each reading.

## Decisions

| | decision | by |
|---|---|---|
| D1 | a dependency folder is `node_modules`; `.venv` or `venv` that holds `pyvenv.cfg`; and a build folder that stands beside its marker: `.build` beside `Package.swift`, `target` beside `Cargo.toml`, `.next` beside `package.json`. `dist` and `build` are not counted: they may be the operator's own work | operator |
| D2 | at its first start Lantern looks once for the usual code folders, `~/Developer`, `~/Code`, `~/Projects` and `~/src`, and sets those that exist. Iteration 7 gives the list a screen | operator |
| D3 | the first scan waits for a click on `Rescan`, so that macOS asks for its permissions while the operator looks at Disk. Later scans start by themselves, once a day. No session answers such a prompt: the builder's real scan reads only `~/.cache`, `~/.npm`, `~/go/pkg/mod` and `~/.ollama/models`. The guarded places are tried in iteration 8 | operator |
| D4 | a project is the nearest folder above the dependency folder that holds `.git`; where there is none, the first folder under the code folder | agent |
| D5 | the search goes 8 levels down from a code folder | agent |
| D6 | `Project last touched` is the newest change date among the project's files, leaving out its dependency folders and `.git`: a fetch is no touch | agent |
| D7 | a size is the space taken on disk, as `du` counts it. A file with several hard links is counted once. Links are not followed, and the scan stays on the volume it started on | agent |
| D8 | the scan runs at the lowest priority the system offers for such work, and reads one place at a time | agent |
| D9 | a daily scan is due 24 hours after the start of the last full one, and starts only on power. On battery it waits; a scan that runs when the power goes is finished | agent |
| D10 | a scan that is cut off leaves the sizes of the last full scan. The next one starts from the first place | agent |
| D11 | the free space is the figure `df` gives, in bytes. Space that macOS could clear is not counted as free, so the figure can be lower than Finder's | agent |
| D12 | the state of Disk comes from the engine's limits: *watch* below 10% free, *warn* below 5% | agent |
| D13 | the known places, with their names, stand in one file | agent |
| D14 | when the app becomes active again after `Open System Settings`, it reads the refused folder once more | agent |
| D15 | until iteration 7, the `Settings` button of the empty list opens the window, as plan 02 says (D12) | agent |
| D16 | a test builds its tree of folders in a temporary folder. `disk` is a program of the package | agent |
| D17 | every size in the view is shown in thousands, as Finder shows it (plan 00, D14). `du -h` shows a smaller figure for the same folder: 11.0 GB here is `10G` there | operator |

## Facts

- Section 5.3 gives the seven known places with their names, the columns, every state with its text, what a row
  shows while a scan runs, and the link that `Open System Settings` opens.
- Probed on the operator's Mac, 2026-12-27: all seven known places exist. Of the usual code folders only
  `~/Developer` exists. Under it, six levels deep: 223 `node_modules`, 34 `.venv`, 2 `.build` (1.0 GB), 7 `.next`
  (0.4 GB), 2 `target`, 125 `dist`, 8 `build`. The search itself took 0.3 seconds.
- Tried in compiled code the same day (`docs/probes/Sources/scan`): a walk with `fts` gave the sizes of `~/.npm`,
  `~/go/pkg/mod` and `~/.ollama/models` equal to `du -sk` to the kilobyte. At the lowest priority it read 146 000
  entries in 13 seconds. A walk changes no access date.
- macOS guards `~/Downloads` and the containers of other apps (`docs/sources.md`). It asks the user once for each.
- The brief's sizes were read with `du -sh` and `df -h`, in 1024s: the view's figures for the same bytes are
  about 7% larger (D17). A pretend state keeps the figures of its frame.
- The brief: the known places hold about 64 GB; the scan runs once a day, on power, at low priority (A5); sizes
  match `du` within 5%.
- The app is signed ad hoc (plan 02, D5): macOS may ask for a folder again after a new build.

## Done when

- `make disk`, run once on the operator's Mac with nothing else heavy beside it, gives each of the four places of
  D3 within 5% of `du -sk`, both taken in bytes, and prints the time and the CPU time the scan took. The output is in the report.
- On a pretend tree: `.build` beside `Package.swift` is counted and one without is not; `dist` is not counted; a
  `node_modules` inside another is counted once, in the outer one; a `venv` without `pyvenv.cfg` is not counted.
- A folder of 10 765 572 kilobytes by `du -sk` reads `11.0 GB`; a pretend disk of 494 400 000 000 bytes reads `494 GB`.
- A change inside `.git` or inside a dependency folder does not change `Project last touched`.
- A dependency folder 9 levels down is not found; one 8 levels down is.
- A folder that cannot be read gives `not allowed`, at the end of the list, with the line of section 5.3.
- A scan cut off in its third place leaves the sizes of the last full scan.
- With a pretend battery no daily scan starts, and `Rescan` starts one.
- With no code folder set, the view shows `No code folders are set.`; with one set and nothing found,
  `No dependency folders found.`
- A test proves that the scan writes nothing outside Lantern's own folder.
- Each of the six frames, dark and light, has a picture the reviewer finds equal on size, tokens, text and
  positions.
- `make check` is green here and on GitHub.

## Open

- How long a full scan takes, and what it costs. `make disk` gives the first figure; it goes into `docs/`.
- Whether `~/Library/Caches` raises a prompt of its own. Iteration 8.
