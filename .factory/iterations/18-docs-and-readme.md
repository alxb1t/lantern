# Iteration 18 — Docs and README · settled 2026-12-31

**The documents turn from "how it was built" to "how it is": ten new ones in `docs/` for a person or a coding agent
who will extend the code, the design moved to `design/`, the old ones out, and a README that a stranger can install
from and trust.** The last iteration before the tag `v1.0.0`.

- **Where:** a cloud session, with GitHub's run on each push as the check. **Needs on `main`:** 0 to 7, 9, and 10
  to 17. **After it:** the Mac pass and the second sitting of 8, on the MacBook; then the tag.
- **Design:** none changes. The design moves whole, and no token, frame or section of `SPEC.md` is touched.
- **Describe the code as it stands on `main` when you build this.** 10 to 17 mend, regroup files and split the
  engine after this plan was written. Every file name below is from 2026-12-31, and says where a fact *was*: find
  where it is now. A document says nothing that its builder has not read in the code that day.

## What is made

| | what | why |
|---|---|---|
| 1 | `docs/design/` moves to `design/` at the root, whole, and everything that names it follows | the operator keeps the design: the tests hold the look to it. It is no document about the code, so it leaves `docs/` |
| 2 | ten new documents in `docs/` (see **The documents**) | the present ones tell how the app was built, not how it is |
| 3 | tests that keep the documents true where that is cheap: paths, limits, names of tests, `make` targets | a document nobody checks is wrong within a month |
| 4 | out: `docs/sources.md`, `docs/probes/`, `.github/workflows/probe.yml`, and every line that names them | `readings.md` replaces the first; the probes were evidence for iteration 00; the workflow dangles without them (the review of 2026-12-31, R11-12) |
| 5 | the repo's `README.md`, new: what the app is, pictures, how it works, why it is reliable, why it is secure, how to install, update and remove it | the first page a stranger reads; the present one is stale and denies what the app does (R11-6) |
| 6 | `make readme-pictures`, and the pictures in `docs/pictures/` | the README shows the app as released, from the real views |
| 7 | `CHANGELOG.md`, which iteration 13 made, says under `1.0.0` what `main` holds after 10 to 17 | a version says what it holds (R11-2) |
| 8 | `AGENTS.md`, the skills, `.factory/brief.md` and plan 08 brought along: the new paths, `v1.0.0` in place of `v0.1.0` | a new session must find its way with `AGENTS.md` and `docs/README.md` alone |

**Does not:** change what the app does, shows or reads; change the design; delete `docs/mac-pass.md` or
`docs/look.md` (see D4); push a tag or make a release.

## The order

```
1 the move of the design ─▶ 2 the old out, readings.md in ─▶ 3 the documents ─▶ 4 the README, the pictures,
  alone, first                                                side by side        the changelog, AGENTS.md
```

- **The move comes first and alone:** it touches the `Makefile`, both test targets and some 60 sources.
- **The documents of row 2 touch one file each** and need no build to be written. Where the conductor may run
  builders side by side, these are the ones: `architecture`, `how-it-works`, `code-map` · `limits`, `decisions` ·
  `extending`, `testing`, `security`.
- **Last:** `docs/README.md` and the repo's `README.md`, which link all the others.

## The documents

For each: what it answers, what it must hold, and where its facts are read. **Read from** names the code, not
another document: a builder opens those files.

| `docs/…` | answers | must hold | read from |
|---|---|---|---|
| `README.md` | what is here, and what do I read first? | one line a document; two reading orders, for a person who is new and for an agent with a task ("I want to … ▶ read …"); where the design, the plans and the harness are | the nine below |
| `architecture.md` | what are the parts, what may depend on what, and which rules hold it together? | a diagram of the targets with their arrows; a table: target, what belongs in it, what must not; the seams: a reader behind its interface, the pretend Mac, the engine and what a screen asks it, the one runner of system tools, the record; who runs where (the engine's actor, the main actor, the scan's thread); the rules of `AGENTS.md` as invariants, each with the test that holds it; **Known costs**: what the review found of the structure and 15 to 17 left, by its id | `Package.swift`, the `import` lines of each target, `Mac.swift`, `Engine*.swift`, `*Session.swift`, `SystemToolRunner.swift`, `Record*.swift`, `Sources/LanternPretend/` |
| `how-it-works.md` | what happens from the start of the app to its end? | one run in order: the start, one copy, the data folder, the engine, a tick, the readers, the record, the rules, a screen that asks, the notices, sleep and wake, the daily scan, the end. A diagram for each of: a tick, a screen opened, a sleep, a notice. The schedule as a table: on mains, on battery, busy, with a screen open. The record's tables: what is kept, and for how long | `Sources/app/main.swift`, `LanternApp.swift`, `AppEngine.swift`, `Engine*.swift`, `Schedule.swift`, `Thrift.swift`, `EngineTime.swift`, `Record*.swift`, `Database.swift`, `NoticeRule.swift`, `Notifier.swift`, `ScanRun.swift` |
| `code-map.md` | where do I find it, and what do the names mean? | every folder under `Sources/` and `Tests/`, every target and every `make` target, each with a line; the patterns of the names (`…Content`, `…Session`, `…Scene`, `Record…`, `Engine…`, `Pretend…`, `…Look`, `…Drawing`); a table "I look for … ▶ file" for the thirty things most asked | `ls`, `Package.swift`, `Makefile` |
| `readings.md` | for each value on screen: where is it read, what does it cost, what is shown when it is refused? | a table a view: the value, read with which interface or tool, its reader, how often, the time one reading took on the operator's Mac, what stands in its place when macOS gives none; the runner: the three tools, their full paths and fixed arguments; what macOS keeps of its own accord; what GitHub's Mac lacks | `docs/sources.md` as it stands, each row held against its reader's code and against the results in `docs/mac-pass.md`; `Mac.swift` and the readers; `SystemTool*.swift` |
| `extending.md` | how do I add something, test first? | a recipe for each of: a reading, a value in a view that is there, a view, a setting, a notice, a limit, a frame of the design. Numbered steps: the test to write first, the files touched in order, the documents to bring along, how to see it (`make pictures`, the frame) | how the last of each kind came in: the commits of iterations 06 (a view, readings), 07 (a notice, a setting) and 09 (a setting), `git log --stat` |
| `testing.md` | how do I know it is done? | `make check` and its three parts; the two test targets; the pretend Mac and its scenes; `Live` tests; what is skipped while `CI` is set and what runs only there (the window tests); time in a test: a pretend clock, never a fixed wait; pictures against frames (`make frame`, `make pictures`, the pictures in a run's log); GitHub's run and how to read its log; a cancelled run; the proofs that need the real Mac and the skill that runs them; every `make` target that reads the real Mac, with what it prints | `Makefile`, `.github/workflows/check.yml`, `Tests/`, `Sources/LanternPretend/`, `AGENTS.md`, `.claude/skills/` |
| `limits.md` | which numbers decide what, and what do the words mean? | every limit in one table, by group (the load, the schedule, patience, cost, sleep, the record, the scan, health, notices): its name in code, its value as the code writes it, the same in plain words, what it decides. Then the words the code uses, a line each: row, stretch, peak, hog, moment, busy, overloaded, watch, warn, known place, code folder, asker, scene, session, content | `Limits.swift` and wherever `main` then keeps a limit; the types the words name |
| `decisions.md` | what was decided that still binds, and why? | one line a decision with its reason and its source (`plan 07, D1`), by subject, not by iteration. A decision that a later one replaced stands in its last form only. No decision about how the build was run | `.factory/brief.md`, plans 00 to 17; each held against the code: one that the code no longer follows is named in the builder's report, not written down as binding |
| `security.md` | what does it read, write and start, and why is there no network? | tables: what is read and how; what is written, where, and how long it is kept, with what macOS writes on the app's behalf; what is started (three tools, full path, fixed arguments, no shell); what acts outside the app (the login item, the notifications, three buttons); the permissions macOS asks for; the signature; what is parsed from the Mac and what guards each input; what it does not defend against; how to report a fault (O3). **Every claim has a column *shown by*: a test or a file** | `AGENTS.md`, *The app only reads*; `SystemTool*.swift`, `DataFolder.swift`, `Record*.swift`, `Settings.swift`, `StartAtLogin.swift`, `FileActions.swift`, `Notifier.swift`, the `Makefile`'s `codesign` line, the tests that 11 added |

## Decisions

| | decision | by |
|---|---|---|
| D1 | the design is kept and moved to `design/`; it is not rewritten into the tests | operator |
| D2 | the ten documents and their names, as the table has them. Terse prose, tables, bullet lists and ASCII diagrams | operator |
| D3 | out in this iteration: `docs/sources.md`, `docs/probes/`, `probe.yml`. `.factory/` and `.claude/skills/` stay: they are how the next version is built | operator |
| D4 | `docs/mac-pass.md` and `docs/look.md` are **not** deleted here: the Mac pass and the second sitting after this iteration still read them. They go on the MacBook, before the tag. Their paths to the design and to `sources.md` are brought along | operator |
| D5 | the README is on `main` before the tag, and says: from source with `make app`, or the `.dmg` of GitHub's release, which is signed ad hoc and not notarised, with the steps to allow it | operator |
| D6 | the README's pictures are drawn from the real views with the pretend data, not taken from the operator's screen | operator. A real screen names the software and the folders of its owner |
| D7 | one path for the design in each place that reads it: `designFolder` beside `packageFolder` in each test target, `DESIGN := design` in the `Makefile`. Iteration 13 gave the folder that one name (R8-9): look on `main`, and change the one name in each place. Where 13 left a literal path, it gets the name here. The move is `git mv`, so the history follows | agent |
| D8 | a comment in the sources that names `docs/design/…` names `design/…` after it. A comment that names `docs/sources.md` names `docs/readings.md`, or holds the fact itself | agent |
| D9 | plans 00 to 17 are a record and keep the paths they were written with. `.factory/brief.md` gains one line that says where the design and the readings stood until this iteration. In the brief itself the paths are the new ones | agent |
| D10 | `AGENTS.md` keeps its rules and its section on the cloud. Its table *Where things are* shrinks to what a session needs before it reads `docs/README.md`: the brief, the plans, the design, `docs/`, the harness. The list of folders and targets lives in `docs/code-map.md` alone | agent. Two lists of the same folders drift apart |
| D11 | the tests of row 3 are ordinary tests of `make check`, in one file of `LanternKitTests`. They read the documents as text; they build nothing new into the app | agent |
| D12 | `limits.md` writes a value as the code writes it (`Duration.seconds(300)`) in one column and in plain words (`5 minutes`) in the next. The test holds the first column to the source, text against text: no limit is typed a second time in a test | agent |
| D13 | a document cites a test by its name in backticks in a column headed *shown by*. The test of row 3 finds each such name as a `func` under `Tests/` | agent |
| D14 | no figure that goes stale without a test to hold it: no count of lines, files or tests in a document. No history: "was", "used to" and "since iteration" belong to the plans and the changelog | agent |
| D15 | a document is at most 120 columns wide, a diagram at most 80. A section starts with its answer. Anything with three attributes or more is a table | agent |
| D16 | the pictures of the README are eight of those that `make pictures` draws, under the same names, in `docs/pictures/`: `popover-normal.dark`, `load-peak-selected.dark`, `hogs-processes.dark`, `hogs-services.dark`, `disk-scanned.dark`, `health-now.dark`, `settings.dark`, `load-now.light`. The list is `README_PICTURES` in the `Makefile`; `make readme-pictures` draws all pictures and copies these. A name that 10 to 17 changed is taken as `main` has it | agent. Dark is the design's home appearance; one light picture shows that both are whole |
| D17 | the pictures are in the repo at the merge: the conductor takes them from the log of GitHub's run on the branch with `make pictures-from-log`, as a cloud session reads any picture. The Mac pass draws them again on the MacBook and commits them where they differ | agent. A README with broken pictures is not merged, and the test of the paths holds from the first day |
| D18 | `readings.md` keeps of `sources.md` what a row says of a value: source, reader, cost, what stands in its place. Out: the states `no code yet` and `Mac pass`, the story of the probes, the figures of GitHub's Mac. What the probes and the window tests found that still binds goes where it belongs: the look into `decisions.md`, the runner and GitHub into `testing.md` | agent |
| D19 | the cloud trial keeps its rows without the probes: row 3 adds its comment line to `Sources/pictures/main.swift`; row 4 waits for the one workflow, `check`; row 6 finds a line that begins with `PICTURE` in the log of `check`; row 7, the picture kept by a run, goes | agent. The skill stays (D3), and must not tell a session to edit a file that is gone |
| D20 | the build skill checks a plan's facts against `docs/readings.md`, and the Mac pass corrects that file, where both name `docs/sources.md` today | agent |
| D21 | the changelog has one entry, `1.0.0`, that says what the app does, in the words of a user: no list of iterations or findings. Its date is set at the tag | agent |
| D22 | the new documents and the README name the Mac pass by its skill and never link `docs/mac-pass.md` or `docs/look.md`, so that D4 breaks no link at the tag | agent |
| D23 | where a claim of `security.md` or of the README has no test yet and a search of the sources can hold it (no file names `URLSession`, `Network` or a socket; one file starts a process), that test is written here, test first, and fails once against a line added for the purpose | agent |
| D24 | the steps to allow the `.dmg` are written from Apple's own help page for the macOS that the app needs, and the Mac pass holds them against the real screen. A page the network refuses: say so in the report, write the steps as far as they are sure, and mark the row | agent |

## Facts

Read on `main` at `7715bde`, 2026-12-31. 10 to 17 move some: check each.

**What leans on `docs/design/`**

- `git ls-files docs/design` has 104 files: `README.md`, `SPEC.md`, `tokens.json`, `html/` (the frames), `icons/`.
- Tests read it at 17 places in 13 files, each a literal `"docs/design/…"` appended to `packageFolder`
  (`Tests/*/PackageFolder.swift`, once in each target). `LanternLookTests`: `TokenTests`, `TrendDrawingTests`
  (two), `RowChartDrawingTests`, `DayChartDrawingTests`, `DesignDrawing`, `DiskDrawingTests` (two),
  `SignDrawingTests`, `HourChartDrawingTests` (two), `LanternDrawingTests`. `LanternKitTests`:
  `PopoverContentTests`, `SettingsSceneTests`, `WindowContentTests`, `LoadContentTests` (two). Each throws on a
  missing file, so a move that misses one fails loudly.
- `Makefile`: `APP_ICON := docs/design/icons/app-icon-alone-1024.png`, `FRAME := docs/design/html/$(NAME).html`,
  and the message of `make frame`. `make app`, `make trial`, `make cost-app` and `make frame` fail without them.
- Comments: 43 files under `Sources/` and 2 test files name it, most as `docs/design/SPEC.md, section N`.
- `AGENTS.md`: the table's row, and *What wins*. `.factory/brief.md`: A9, the same line.
  `.claude/skills/build/SKILL.md`: the builder's brief. `docs/look.md` and `docs/mac-pass.md` name it too.
- The design's own files name no path under `docs/`.

**What leans on `docs/sources.md` and `docs/probes/`**

- `docs/sources.md`, 354 lines: *Load and processes*, *Background services*, *Disk*, *Health*, *Notifications*,
  *What macOS keeps of its own accord*, *What the engine costs*, *The runner*, *Tried in code*, *The look*,
  *GitHub's runner*.
- Three sources cite it: `CostReport.swift`, `IOKitBatteryRegistry.swift`, `Drive.swift`. So do `AGENTS.md`,
  the brief (four lines), the build skill (step 5 of *Start*), the Mac pass skill, and `docs/look.md`.
- `docs/probes/` is 7 tracked files, a package of its own that `make check` never builds. `probe.yml` runs it on a
  push under `docs/probes/**` and by hand. `AGENTS.md` has its row; rows 3, 4, 6 and 7 of
  `.claude/skills/cloud-trial/SKILL.md` rest on it.

**The README as it stands, and what the app does (R11-6)**

- It says `It changes nothing on the Mac`, `Work in progress … the window, whose views are still empty`, and
  `nothing is installed`, and ends there.
- The app adds itself to the login items at its first start from an Applications folder (plan 07, D1), asks for
  notifications, and macOS asks for folders at the first scan.
- A second copy that is started ends at once: the old one keeps running the old code. So an update is: quit,
  replace, open. The signature is ad hoc, so macOS may ask for the folders again.
- What it leaves: `~/Library/Application Support/Lantern/` (`lantern.db` with its `-wal` and `-shm`,
  `settings.json`, `window.json`), its login item, which only a Lantern that runs from Applications can take out,
  and its entries under Notifications and under Files and Folders in System Settings.
- Needs: macOS 27 on Apple silicon; to build, Xcode 27.3.

**The rest**

- `make pictures` draws every screen from the pretend data into `.build/pictures/`, two pixels a point, with no
  window shown. On a branch GitHub's run prints them into its log, and `make pictures-from-log LOG=…` makes files
  of them again: that works in a cloud session.
- In such a picture a system control is drawn as in a window that is not in front: a switch that is on is grey.
- `v0.1.0` stands in plan 08 at three places: row 5, D4 and a point of *Done when*. D4 also says that no app is
  offered for download. The brief does not name the version; it names `docs/sources.md` and, in A9, the design.
- `Limits.swift` has 42 `static let`, each with a comment above it.
- Expected from 13, to check on `main`: a `LICENSE` at the root, `make dmg`, the version `1.0.0` in the
  bundle, `CHANGELOG.md`, and `docs/release.md` with the steps of a release, which stays as it is and is linked
  from `docs/README.md`. What is not there is not promised by the README, and the report says so.

## Done when

**The move**

- `design/` holds what `docs/design/` held, file for file, and `docs/design/` is gone. `git log --follow` on
  `design/SPEC.md` reaches the commits from before the move.
- Each test target has one `designFolder`; no test and no line of the `Makefile` spells the path a second time.
- `make frame NAME=load-now.dark` draws the frame, in the cloud session. `make app trial` is green on GitHub: the
  bundle has its icon.
- A test walks `Sources`, `Tests`, `docs`, `design`, `.claude`, `.github`, `Makefile`, `Package.swift`,
  `AGENTS.md`, `README.md` and `.factory/brief.md`, and finds no `docs/design`, no `docs/sources.md`, no
  `docs/probes` and no `probe.yml`. It was red before the move.

**The old out**

- `docs/sources.md`, `docs/probes/` and `.github/workflows/probe.yml` are gone, in the commit that takes their
  rows out of `AGENTS.md` and brings the cloud trial along (D19).
- `docs/mac-pass.md` and `docs/look.md` are there, with their rows and results untouched and their paths right.
- No comment says of a view that is built that it comes later, and none names a file that is gone.

**The documents**

- `docs/` holds the ten documents of the table, `release.md` of iteration 13, `pictures/`, `mac-pass.md` and
  `look.md`, and nothing else.
- Each document holds what its row of the table asks. The reviewer opens the files of *read from* for each and
  names every sentence that the code does not bear out; none is left.
- Every relative link, and every path in backticks that begins with `Sources/`, `Tests/`, `docs/`, `design/`,
  `.factory/`, `.claude/` or `.github/`, in the ten documents, in `README.md` and in `AGENTS.md`, is a file or a
  folder that is there. A test holds it; a path that is misspelt on purpose turned it red once.
- Every `make …` that these files name is a target of the `Makefile`, and every target of its `.PHONY` line
  stands in `code-map.md`. Every folder under `Sources/` and `Tests/` and every target of `Package.swift` stands
  there too. A test holds each.
- Every limit that the code keeps has exactly one row in `limits.md`, with the value as the code writes it, and
  `limits.md` has no row for a limit that is gone. A limit changed, added or removed without the document turns
  `make check` red; the builder saw each of the three.
- Every name of a test in a column *shown by* is a `func` under `Tests/`. Every claim of `security.md` has such a
  name or a file in that column.
- `decisions.md` names plan and number for each line, and no decision that a later one replaced.
- No document names a count of lines, files or tests, and none tells what the code used to be.
- A session that reads only `AGENTS.md` and `docs/README.md` can say where a new reading goes, which test to write
  first and how to see its screen: the second reviewer is given that task and those two files to start from.

**The README, the pictures and the changelog**

- `README.md` has, in this order: what the app is with one picture; the four views with their pictures; how it
  works, short, with a link into `docs/`; why it is reliable; why it is secure; what it needs; install from the
  `.dmg`, with the steps to allow it; install from source; update; remove, with all that it leaves; how it is
  built; the licence.
- Each claim under *reliable* and *secure* names the test or the document that shows it. None of the three stale
  sentences is left, and the README says that the app adds itself to the login items.
- `make readme-pictures` writes the eight pictures of D16 into `docs/pictures/`. The eight are in the repo, the
  README shows each, and the test of the paths holds them.
- `CHANGELOG.md` has the entry `1.0.0`, and it names nothing that `main` does not hold.

**Brought along**

- `AGENTS.md`: *Where things are* as D10 has it; *What wins* names `design/SPEC.md`; no row for a file that is
  gone. The brief: A9, the paths, the line of D9, and the iterations up to this one in its table and its flow.
- Plan 08 says `v1.0.0` at its three places, and D4 says what D5 here says of the `.dmg`.
- The build skill and the Mac pass skill name `design/SPEC.md` and `docs/readings.md`.
- `docs/mac-pass.md` has the rows of this plan (below), each with its command and what it must show.
- GitHub's run is green on the last commit, with `make pictures-in-log` and `make app trial`.

## For the Mac pass

Rows that the conductor adds to `docs/mac-pass.md`; none is run in the cloud.

| point | command | what it must show |
|---|---|---|
| 18, `make check` is green on the operator's Mac after the move | `make check; echo "exit $?"` | both lines `Test run with … passed`, and `exit 0` |
| 18, the README's pictures | `make readme-pictures; git status --short docs/pictures` | eight files written. Each opens and shows the view its name says. Where one differs from the repo's, it is committed |
| 18, a frame is drawn from `design/` | `make frame NAME=load-now.dark` | the path of the picture, and the picture shows the Load view |

## By the operator, on the MacBook, before the tag

- **The steps to allow the `.dmg`**, held against the real screen: the `.dmg` of a draft release, downloaded with
  the browser, opened as a stranger would. The words of the README are the words macOS shows.
- **`docs/look.md` is deleted and `docs/mac-pass.md` moves to `.factory/mac-pass.md`** (D4, and O1), once the Mac
  pass and the second sitting have their results; a result that a row of `readings.md` rests on is carried over
  first. `AGENTS.md` and the skills that name the file take the new path in the same commit.
- **The date of the entry `1.0.0`** in `CHANGELOG.md`, on the day of the tag.

## Open

- **O1, settled by the operator, 2026-12-31.** After the tag `docs/` holds only what whoever extends the code
  reads. `docs/look.md` is deleted. `docs/mac-pass.md` moves to `.factory/mac-pass.md`, with its head and its rows:
  the harness goes on writing into it, and `AGENTS.md` and the skills name the new path. Both are done on the
  MacBook before the tag, not by this iteration.
- **O2, settled by the operator, 2026-12-31.** The design (icons, tokens, frames, `SPEC.md`) is under the same
  licence as the code: one licence for the whole repo, and the README says so in one line.
- **O3, settled by the operator, 2026-12-31.** A stranger reports a security fault through GitHub's private
  vulnerability reporting, which the operator switches on in the repo's settings; `security.md` and the README
  name it.
- Whether the pictures from GitHub's Mac and from the MacBook differ at all. Both draw two pixels a point from the
  same code; the Mac pass shows it.
- How the system's controls look in the README's pictures: `settings.dark` has switches, which a picture draws
  grey. Should the reviewer find that it misleads, the picture is left out and D16 has seven.
