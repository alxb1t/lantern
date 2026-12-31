# Iteration 11 — Security and the promise · settled 2026-12-31

**Every finding of the review of 2026-12-31 on security (R1, eleven) and on the promise "the app only reads" (R2,
seven) is closed: mended with a test that failed first, or dropped with a written reason where it cannot be shown.
No new screen. What a service, a file or another program of the same user hands to Lantern is no longer taken on
trust, and what the app leaves outside its own folder is named and checked.**

- **Where:** a cloud session; GitHub's run on each pushed commit is the check (`AGENTS.md`, *In a cloud session*).
  **Needs on `main`:** 0 to 7, 9 and 10. **After it:** 12.
- **Design:** no new frame. `docs/design/SPEC.md` section 5.2 already says what this plan makes true: *Apple* is
  "defined under `/System/Library`". Section 5.3 gains one row, by D12.
- **Also closed here:** R11-3 (the hardened runtime) is R1-1, and R3-4 (the statements of the Hogs query) is R1-6.
  The plans that hold R11 and R3 leave them out.
- **Lines and files** are those of `main` at `7715bde`. Iteration 10 may have moved some: go by the names.
- **The words here say what is wrong and what must hold.** The findings stand in a public plan before they are
  mended, by the operator's word. Every one of them needs a program that already runs as the user of the Mac.

## What is made

| | what | closes | why |
|---|---|---|---|
| 1 | the app's bundle signed with the hardened runtime, and `make app` checks that it is | R1-1, R11-3 | no other program's code is loaded into Lantern, and with it the folders the user allowed Lantern to read |
| 2 | a service is Apple's by the file that defines it, never by its label | R1-2 | the label is written by whoever writes the service |
| 3 | the print of a service read so that the service's own strings cannot stand in for launchd's lines; a count of runs that cannot trap | R1-3 | what a service writes about itself is no fact about it |
| 4 | a file that a service names is opened only when it is a plain file, and a definition only when it is small | R1-4 | one file that never answers must not end the reading of all services |
| 5 | names from other programs cleaned where they are read, and clipped where Lantern speaks in its own name | R1-5 | a notification of Lantern says only what Lantern means |
| 6 | the two times of the Hogs query bound, not written into its text | R1-6, R3-4 | two statements, not two more each minute |
| 7 | a row of the record that cannot be true is left out, not trusted to the point of a trap | R1-7 | one damaged row must not end the app at every start |
| 8 | a limit on what one tool may write, beside the limit on its time | R1-8 | a service's own definition decides how long its print is |
| 9 | "a copy runs already" proven by a lock in the data folder; the port only asks for the window | R1-9 | whoever holds a name in the session does not decide whether Lantern starts |
| 10 | the released app ignores `LANTERN_FOLDER` and `LANTERN_UNSEEN` | R1-10 | they are for sessions and trials |
| 11 | the walk does not go into a folder that was swapped under it, if a test shows that it would | R1-11 | a place's size is that place's |
| 12 | the settings sheet takes no part in macOS's saved state; what macOS keeps for the app by itself is named, and checked on the real Mac | R2-1 | "writes inside its own data folder" is said as far as it is true |
| 13 | a scan fetches nothing: a folder that is not on the Mac, in a cloud folder or on a share, is not read | R2-2 | a scan must not cause a download or network traffic |
| 14 | the name of a crashed program goes from the record after the 30 days of every other name; deleted rows are overwritten | R2-3 | the record forgets what ran |
| 15 | a folder from the environment that holds somebody else's files is refused | R2-4 | a slip in a variable must not rewrite a project's `settings.json` |
| 16 | the nets of `make check` gain a third, for the network; the net for writes reads subfolders and knows more ways to write | R2-5 | a later iteration that slips is caught |
| 17 | the rule in `AGENTS.md` names all that acts or listens outside the app | R2-6 | the promise is read by people who then read the code |
| 18 | `make frame` gives Chrome a profile folder of its own in `.build/`, if a check shows that it writes elsewhere | R2-7 | a session keeps to its own |
| 19 | the rows for `docs/mac-pass.md`: what only the operator's Mac shows | all | a cloud session has no Mac |

## The findings

Each as the review has it, checked against `main` at `7715bde`. *Weight* and *verdict* are the second reader's.
**Plausible** means that reading the code could not prove it: D1 says what is done then.

### R1-1 · The app is signed without the hardened runtime (medium, confirmed; the same as R11-3)

- **Where:** `Makefile:56`, `codesign --force --sign - "$(BUNDLE)"`. It is the only signing step; `make trial` and
  `make cost-app` go through it.
- **Wrong:** without the hardened runtime macOS lets the environment of a start name a library to load into the
  app. That library then runs as Lantern, with every folder permission the user gave Lantern.
- **Must hold:** the bundle is signed ad hoc **with** the hardened runtime and with no entitlement. `make app`
  fails when the signature it has just made does not name the runtime. The app still starts and reads: it loads
  only the system's own code at run time (`LaunchdJobs.swift:14`, `PowerUnitSensors.swift:50`, the plug-in in
  `DrivePlugIn.swift:50`).

### R1-2 · A label that begins with `com.apple.` makes a service Apple's (medium, confirmed)

- **Where:** `Sources/LanternKit/ServiceList.swift:18` (`hasLabelOfApples`) and `:71-73`: such a service is given
  the owner `.apple` before any print is read, and is never printed. The test `aServiceOfApplesIsApples`
  (`Tests/LanternKitTests/ServiceOwnerTests.swift:229`) asserts it.
- **Wrong:** anybody can give a service of their own such a label. It then stands in the group *Apple*, which is
  folded, and never under *Mine* or *Other software*; its file, its runs and its owner are never read. Its state
  is still shown: a failing one counts as failing.
- **Must hold:** a service is Apple's only when launchd's print of it names a definition under `/System/Library/`,
  as section 5.2 of `SPEC.md` says and as the code already does for every other label (`ServiceList.swift:78`).
  D3 and D4 say how the hundreds of prints are spread.

### R1-3 · A service's own strings can stand in for lines of its print (medium, plausible)

- **Where:** `Sources/LanternKit/ServiceDetail.swift:47-80`. A block ends at any line that equals the margin and
  `}`; every later `name = value` line at the margin sets the field, and the last one wins. `runs` is read with
  `Int($0)` and no range (`:77`). `ServiceCounts.swift:61` and `:79` and `KnownServices.swift:235` then do plain
  arithmetic on it.
- **Wrong:** arguments, environment values and names of Mach services come from the service's own definition. If
  launchd prints a line break in one of them as it is, the service can close a block and write lines that read as
  launchd's: another `path`, which decides the owner and what `Show in Finder` shows, or a count of runs at which
  the arithmetic traps, at every reading. The test `onlyTheServicesOwnLinesCount` covers a line inside an open
  block only. **Not proven:** that `launchctl print` writes such a string raw. The parser's half is proven by
  reading.
- **Must hold:** D5. A print that holds a second `path`, `state` or `program` after a block gives the first;
  a count of runs outside `0...1_000_000_000` is no count; no sum of runs can trap.

### R1-4 · Files that a service names are opened with no look at their kind or size (medium, confirmed)

- **Where:** `Sources/LanternKit/ServiceDefinitionReader.swift:15`, `Data(contentsOf:)` on the path of the
  definition; `Sources/LanternKit/SecuritySignatureReader.swift:10-19`, where the program's path goes to
  `SecStaticCodeCreateWithPath` after `access(path, F_OK)` alone. Both run inside an `Asker`
  (`Asker.swift:29-38`), which is free again only when its reading returns.
- **Wrong:** both paths are the service's to choose. A path that is no plain file, a named pipe for one, never
  answers an open: the asker of the definitions, or the one of the whole service list (`Engine.swift:89`), then
  answers nothing until the app is started again, and no failing service is noticed. A definition that is a link
  to a very large file is read whole into memory at a click. **Not proven:** that the system's code-signing
  interface waits on a named pipe; the definition's half is proven by reading.
- **Must hold:** neither reader opens anything but a plain file (for the program also a folder, which is how a
  bundle is signed). A definition larger than 1 MB gives nothing. The definition is opened so that the kind is
  checked on what was opened, not on the name before it.

### R1-5 · Names from other programs reach the notification and the views as they are (low, confirmed)

- **Where:** `Sources/LanternKit/NoticeWords.swift:10` puts the name of the heaviest process into the text of a
  notification; `Sources/LanternKit/HealthWords.swift:124` puts the name from a crash report into the line of
  Health. The first is the last part of the path that `ps` gives (`Processes.swift:48-55`), up to 255 bytes; the
  second is read from the first line of any `.ips` file in a folder that the user's programs can write
  (`CrashReports.swift:138-146`). `AppFinder.swift:31-36` takes the first part of a path that ends in `.app`,
  wherever it lies.
- **Wrong:** a program chooses its own name, and can so put a sentence of its own into a notification that macOS
  shows as Lantern's. No line break can be in a process name here, since the output of `ps` is split on them first.
- **Must hold:** D6. A name from outside holds no control character and none that turns the direction of the
  text; in a notification and in the line of Health it is at most 40 characters, with `…` at its end.

### R1-6 · Each minute on Hogs leaves two prepared statements for good (low, confirmed; the same as R3-4)

- **Where:** `Sources/LanternKit/RecordHogs.swift:8-12`, `:16` and `:29-32`: `start` and `end.second` are written
  into the text of both SELECTs. `Database.statement(_:)` (`Database.swift:86-98`) keeps every distinct text with
  its prepared statement until the database is closed.
- **Wrong:** `end` is the last whole minute, so each minute with the Hogs view open makes two new texts: about
  2,900 statements a day that are never freed. There is no injection: the values are the app's own whole numbers.
- **Must hold:** `start` and `end` are bound. The stretch and the count of stretches have two values each and may
  stay in the text: the record then holds four texts for this question, however long the view is open.

### R1-7 · A row of `lantern.db` that cannot be true ends the app, also at its start (low, confirmed)

- **Where:** `Sources/LanternKit/Record.swift:277` and `:288` build a `DateInterval` from two columns, which traps
  when the end is before the start; `Sources/LanternKit/RecordServices.swift:95` and `:97` use `Int32(row.int(…))`,
  which traps outside 32 bits; `Record.swift:310` (`row.int(4) * 1_024`), `:330` (`row.int(3) * 1_024`) and
  `RecordHogs.swift:62` multiply unchecked. Beside them, and not in the review's list: the line of `ps` is read
  the same way, `residentKB * 1024` in `Sources/LanternKit/Processes.swift:54`. `Engine.init` (`Engine.swift:103-110`) reads some of these before
  anything is shown.
- **Wrong:** the app's own writes never make such a row. A file that was damaged or changed does, and the app then
  ends at every start with nothing that says why. A wrong header is refused cleanly already
  (`RecordError.notARecord`); a wrong row is not.
- **Must hold:** each of these reads leaves out the row, or the value, that cannot be true: an interval only when
  its end is not before its start, a 32-bit number only when it fits, a product only when it does not overflow.
  The engine starts on such a record, and the rest of the record is read as before. A line of `ps` whose memory
  would overflow is left out as any line that cannot be read, and a test holds it.

### R1-8 · The tool runner limits a tool's time and not what it writes (low, confirmed)

- **Where:** `Sources/LanternKit/SystemToolRunner.swift:76-89`, `readAll`: every piece is added until the end of
  the output or of the 2 seconds; line 30 then copies it into a `String`.
- **Wrong:** a print of a service grows with that service's own definition, and each service that is not Apple's
  is printed at every reading of the services. Memory and work once a minute are then somebody else's to set.
- **Must hold:** a tool that writes more than 4 MB is stopped as one that is late: its group is ended, and the
  answer is no output. The limit is a value of `Limits`.

### R1-9 · The port for "one copy" can be held by another program (low, confirmed)

- **Where:** `Sources/LanternLook/OneCopy.swift:39-50`: whoever answers `opens` on the port named by the bundle
  identifier makes `start` return `.second`, and `Sources/app/main.swift:15-17` then ends the app with success and
  one line on stderr. No answer at all ends it with an error after 10 seconds (`:18-20`).
- **Wrong:** a name in the login session is taken by whoever asks first. A program that holds it decides that
  Lantern never starts, and nothing on screen says so. **Not proven by a run:** that a program can take the name
  first; it is how such names work.
- **Must hold:** D7. The proof that a copy runs is a lock that only a running Lantern holds. With the lock free,
  Lantern starts, whoever holds the port. That any program can ask a running Lantern to open its window stays,
  and row 17 names it.

### R1-10 · The released app obeys the variables of the trials (low, confirmed)

- **Where:** `Sources/app/main.swift:26` (`isApart`, from `LANTERN_FOLDER`), `:29-32` and `:39`
  (`LANTERN_UNSEEN`); `Sources/LanternKit/DataFolder.swift:17-26`; `Sources/LanternLook/LanternWindow.swift:327-329`
  and `:195-197`.
- **Wrong:** a variable in the environment of the user's session makes the installed app keep its window where
  nobody sees it, or write its record into any folder named, send no notification and leave the login item alone.
  Nothing ties the variables to a trial.
- **Must hold:** D8. Under the released bundle identifier both variables are ignored, and one line on stderr says
  so when one is set. A trial (`….trial`) and a start without a bundle obey them as today.

### R1-11 · The walk opens each folder by its full path (low, plausible)

- **Where:** `Sources/LanternKit/FolderWalk.swift:19`, `FTS_PHYSICAL | FTS_XDEV | FTS_NOCHDIR`. Neither
  `FolderWalk.through` nor its visitors look at a folder again before the walk goes into it; `FolderScan.swift:29`
  has an `lstat` for the root only.
- **Wrong, if it holds:** a program that writes in a scanned place swaps a folder for a link between the moment
  the walk sees it and the moment the walk opens it. The walk then lists a tree outside the place: its size is
  added to the place, and macOS may ask the user in Lantern's name for a folder Lantern never asked for. Nothing
  is written and no file is opened. **Not proven:** that the system's `fts` follows a link there.
- **Must hold:** D9.

### R2-1 · AppKit writes outside the data folder for the app (medium, plausible)

- **Where:** `Sources/LanternLook/SettingsSheet.swift:11-13`: a titled window that never sets `isRestorable`,
  while `MainWindow.swift:31` does and `MainWindowTests.swift:76` checks it. `Sources/LanternLook/StatusIcon.swift:7`:
  the status item, whose place macOS keeps in the app's preferences when the user moves the icon.
  `Sources/LanternLook/MacFolderChooser.swift:9`: the system's panel, which keeps its size and the last folder
  shown there.
- **Wrong:** the rule says "writes inside its own data folder and nowhere else". The guard tests see the engine's
  writes and the names in the source; neither sees a write that a framework makes for the app. On one Mac with the
  app installed and running, none of the expected files was found, so the sheet's part is the weakest; the other
  two need a move of the icon and a use of `Add folder`.
- **Must hold:** the sheet is not restorable, and a test says so as the one of the window does. What macOS itself
  keeps for the app, and cannot be told not to, is named in the rule (row 17). A row of the Mac pass lists what the
  installed app has left under `~/Library` outside its folder.

### R2-2 · A scan of a folder that is not on the Mac makes macOS fetch it (medium, confirmed)

- **Where:** `Sources/LanternKit/ScanThread.swift:8-10` sets the thread's priority and nothing else.
  `FolderWalk.through` (`FolderWalk.swift:31`), `FtsFolderScanner.opens` (`FolderScan.swift:32-36`) and
  `ProjectSearch` list every folder down to level 8 and every dependency folder to its bottom.
  `MacFolderChooser.swift:24` returns any folder, and `Settings.swift:90` takes any path from `settings.json`.
- **Wrong:** under the default policy, listing a folder of a cloud provider that is not downloaded makes the
  system download it; a code folder on a network share is read over the network. `FTS_XDEV` does not help: the
  cloud folders lie on the home volume, and a share is a volume of its own that the walk stays on. The app that
  "opens no network connection" so causes traffic and writes, at each `Rescan` and each daily scan. It touches
  only a folder that the user adds: the seven known places and the usual code folders are no cloud folders.
- **Must hold:** the thread of a scan asks the system to fetch nothing
  (`setiopolicy_np(IOPOL_TYPE_VFS_MATERIALIZE_DATALESS_FILES, IOPOL_SCOPE_THREAD, IOPOL_MATERIALIZE_DATALESS_FILES_OFF)`).
  A folder below a root that is not on the Mac is then refused, and counted as the walk counts a refused folder
  today (`FolderScan.swift:64-66`). A root that is not on the Mac, or that lies on a volume that is not local
  (`statfs` without `MNT_LOCAL`), is not read at all: D12.

### R2-3 · The name of a crashed program is kept for good (low, confirmed)

- **Where:** `Sources/LanternKit/DailyHealth.swift:57-59` keeps `CrashCount(count:newest:)` (`Health.swift:47-58`)
  as JSON in the table `health`, one row a day; `newest` holds the program's name and the time.
  `Record.deleteRows` (`Record.swift:192-203`) cleans `process`, `minute`, `asleep`, `name` and the tables of the
  services after 30 days (`Limits.rowsAreKept`), and never `health`. The trend reads the counts of `crash_day`
  (`HealthTrend.swift:128`); the only reader of `newest` is `HealthWords.swift:123`, on the newest day.
  `Record.prepare` (`Record.swift:69-85`) sets no `secure_delete`.
- **Wrong:** after a year the record still says which program crashed last on each of 365 days, though it forgets
  every other name of a program after 30. Health is kept for good by the brief (A3), and that holds for the
  values; the name of a past day is used by nothing. Rows that were deleted may stay readable in the file's free
  pages.
- **Must hold:** D10. A row of crashes that is older than `Limits.rowsAreKept` holds its count and no name; the
  trend is unchanged. Deleted content is overwritten.

### R2-4 · `LANTERN_FOLDER` that names a folder with other files has them rewritten (low, confirmed)

- **Where:** `Sources/LanternKit/DataFolder.swift:21-25`: the only check is that the path begins with `/`.
  `SettingsStore.write` (`Settings.swift:62-71`) then replaces a `settings.json` found there, at the first scan
  (`EngineScan.swift:157-162`); `WindowMemory.finish` (`WindowMemory.swift:48-53`) replaces `window.json`;
  `Record.prepare` creates its tables inside a foreign SQLite file named `lantern.db` whose `user_version` is 0.
- **Wrong:** `make engine LANTERN_FOLDER=<a project's folder>`, a slip of the kind that `NoFullPath` already
  guards against, changes files that are not Lantern's.
- **Must hold:** D11. A folder from the environment that is there, is not empty and holds no `lantern.db` is
  refused before anything is written, with an error that says why. A `lantern.db` that is SQLite, has
  `user_version` 0 and holds tables already is no record.

### R2-5 · The nets under the promise have gaps (low, confirmed)

- **Where:** `Tests/LanternKitTests/OwnFolderTests.swift:189-205` (`nothingButTheRecordWrites`) lists three folders
  with `contentsOfDirectory`, not their subfolders; `waysToWrite` (`:237-247`) and `waysToStartAProcess`
  (`OnlyThreeToolsTests.swift:196` on) hold no pattern for the network.
- **Wrong:** "opens no network connection" is a third of the promise and no test guards it. A file in a subfolder
  is not read by the net for writes. The patterns for writes miss `SceneStorage`, `CFPreferencesSet…`,
  `NSUbiquitousKeyValueStore`, `FileManager.url(for:in:appropriateFor:create:)` with `create: true`, and
  `Logger` / `os_log`, which put values into the system's log. The code is clean of all of them today.
- **Must hold:** a third net, `nothingOpensAConnection`, with no exception: `URLSession`, `import Network`,
  `NWConnection`, `socket(`, `CFSocket`, `CFStream`, `getaddrinfo`, `WKWebView`, `AsyncImage`. The net for writes
  reads every Swift file below the three folders, and knows the missing names. Each new pattern has a line that
  shows it is found, as `aWayToWriteIsFound` does.

### R2-6 · The rule's list of what acts outside the app is not whole (low, confirmed)

- **Where:** `AGENTS.md`, the rule *The app only reads*: "three buttons are the only things in it that act outside
  it". Not named: the port of `OneCopy.swift:30`, which any program of the session can send to, and whose answer
  opens the window (`LanternApp.swift:105-108`); the monitor of `IconPopover.swift:144-148`, which is told that a
  click happened in another app while the popover is open, and is removed when it closes (`:79`); the system's
  panel of `MacFolderChooser.swift:9-13`.
- **Wrong:** the sentence is not false, since the port and the monitor change nothing outside; it is incomplete.
  A reader of the promise finds a listening port and a monitor of clicks that it did not name.
- **Must hold:** the rule names the three, each with why it is harmless, and what macOS keeps for the app by
  itself (R2-1). The words are in D13.

### R2-7 · `make frame` starts Chrome without a profile folder of its own (low, plausible)

- **Where:** `Makefile:169-170`: `--headless=new` with no `--user-data-dir`.
- **Wrong, if it holds:** Chrome then uses its usual folder outside `.build/`, the one a developer's own Chrome
  holds open, and may make its usual traffic at a start. It is a developer's target, no part of the app or of
  `make check`: it touches the rule *A session and a test keep to their own*. **Not proven:** whether the new
  headless mode writes there.
- **Must hold:** D14.

## Decisions

| | decision | by |
|---|---|---|
| D1 | a **plausible** finding (R1-3, R1-11, R2-1, R2-7) is shown first: a test, or for R2-7 a check in the session, that fails for the reason the finding gives. Shown: it is mended. Not shown: it is dropped, the reason stands in the report and in a comment at the code it was about, and nothing else changes. The parts of R1-3 and R2-1 that reading proved are mended in any case, as D5 and row 12 say | agent |
| D2 | signing: `codesign --force --options runtime --sign -`, no entitlements file. After it, `make app` reads the signature back and fails unless its flags name `runtime`. Iteration 13, which makes the `.dmg`, packs this bundle and signs nothing again | agent |
| D3 | a service is Apple's only by its print: a definition under `/System/Library/`. `hasLabelOfApples` is no proof and goes as one. A `com.apple.` label still says something: such a service is *expected* to be Apple's, and is checked once instead of printed at every reading. One that turns out not to be Apple's is from then on a service as any other: printed at each reading, with an owner by `OwnerRule` | agent |
| D4 | the checks are spread. At each reading of the services at most so many `com.apple.` services that are not checked yet are printed, a value of `Limits`; the user's domains before the system's, since a service there needs no password to add. Until its check, such a service stands in *Apple* as today. All are checked within an hour of a start on mains. What a check found is kept for the life of the app, as `apples` keeps it today | agent |
| D5 | the print: `path`, `state` and `program` are taken from before the first block only, where launchd writes them (the prints in `ServiceDetailReaderTests.swift` and `docs/sources.md` show the order; a print in the repo that shows another order: say so and take the first of each instead). `runs` is a count only in `0...1_000_000_000`. `ServiceTally` and `endedRuns` use arithmetic that reports an overflow and then give nothing. A job whose label, program or arguments hold a line break is not printed at all: its detail is nothing | agent |
| D6 | one function cleans a name from outside: control characters and the characters that override the direction of text are dropped. It is used where a name is read: the process's and the app's name (`Processes.swift`, `AppFinder.swift`) and the name in a crash report (`CrashReports.swift`), so the record holds clean names. A second step clips to 40 characters with `…`, and is used in `Notice.init(overload:)` and in the line of Health only: the views cut a line themselves. A label of a service is shown cleaned, and handed to `launchctl` as it is. That a program in a folder named `Safari.app` is listed under `Safari` stays: a name proves no maker, in Lantern as in Finder | agent |
| D7 | one copy: the running app holds `flock(LOCK_EX)` on a file `lock` in its data folder, taken before anything else is read or written and freed by macOS when the process ends, however it ends. Lock free: this is the first copy, whatever answers on the port; when the port's name is taken by somebody else, Lantern starts all the same and says on stderr that it cannot be asked for its window. Lock held: a copy runs; it is asked through the port to open its window, and this start ends with success. It answers `ends`: wait for the lock, as today for the port. No answer in the 10 seconds: the line and the error of today. A start without a bundle takes no lock and no port, as today. The file is a write in the data folder: `writers` in `OwnFolderTests.swift` gains it | agent |
| D8 | one function, given the environment and the bundle identifier, says whether this start stands apart: a folder of its own, a window nobody sees, notifications said on stderr, login items left alone. It says yes only without a bundle or under an identifier that ends in `.trial`. `main.swift` asks it once and passes the answer on; `DataFolder.url` is given the environment only when it is to count. The rule *A session and a test keep to their own* in `AGENTS.md` gains the sentence | agent |
| D9 | R1-11 is shown by a test in a folder of its own: `visit` is called as the walk enters a folder, and the test swaps that folder for a link to a second folder there and then. The walk lists files of the second folder: the finding holds, and `through` looks at a folder again after `visit` and before it lets the walk in (`lstat`: the same device and inode as the walk saw, and no link), skipping it otherwise. The walk does not follow: dropped, with the reason at `FolderWalk.options`. A walk of our own with `openat` is not built for it | agent |
| D10 | at the daily clean, a row of `health` for crashes whose day is older than `Limits.rowsAreKept` is rewritten with its count and without `newest`. The record's version stays: the row's form allows a missing `newest` already. `PRAGMA secure_delete = ON` is set in `Record.prepare`, and a test reads it back | agent |
| D11 | the check stands in `DataFolder`, on the folder that the environment names, before `makeFile` creates anything. A folder that `mktemp -d` has made is empty and is taken; so is one that is not there yet; so is one with a `lantern.db`. The error names the variable and the folder, as `NoFullPath` does | agent |
| D12 | A code folder that is not on this Mac, on a network share or in a cloud folder that is not downloaded, is not read, and Lantern says so: in Disk its row reads `not on this Mac` in `text.secondary`, with no size, as *Not found* does in section 5.3, which gains the row. Nothing is fetched and no share is read over the network. The other way would be to read a share as any folder and to say in the documents that the system then uses the network | operator, 2026-12-31 |
| D13 | the rule's new words, after the sentence on the three buttons: "Three more things reach outside it and change nothing there. A port under the app's name lets a second start ask the running app to open its window: it carries no data. While the popover is open, the app is told that a click happened in another app, not where or on what, so that it can close. `Add folder` opens the system's own panel. macOS keeps for the app, in the app's preferences, the place of the icon in the menu bar and what that panel remembers." The Mac pass says whether the panel's own menu offers to rename or to delete (row 7 of the Mac pass); if it does, the rule says that too | agent |
| D14 | R2-7 is shown in the cloud session, where `make frame` works: the folder that Chrome uses without the flag is listed before and after one `make frame`. It changed: the recipe gains `--user-data-dir="$(FRAMES)/.chrome" --no-first-run --disable-background-networking`, and the pictures are the same as before. It did not: dropped, with the reason in a comment at the recipe | agent |
| D15 | nothing here changes a screen but D12, and no token. The words of a state, the groups of Hogs and the rows of Health stay as they are | agent |

## Facts

- `make app trial` runs on GitHub for every branch that is not `main` (`.github/workflows/check.yml`): the signature
  of D2 and the two starts of D7 are proven there.
- `make trial` starts a second copy with `LANTERN_FOLDER="$folder/second"` and checks that it has written nothing
  (`Makefile:73-79`). With D7 the second start is given the folder of the first, and "has written nothing" is
  checked on the record of the first: the recipe changes with the code.
- `make trial` and `make cost-app` build the bundle as `io.github.alxb1t.lantern.trial`; `make engine` and
  `swift run app` have no bundle. D8 breaks none of them.
- The runner can be given other tools by a test (`toolsUnder`, `SystemToolRunner.swift:15`): a pretend tool that
  writes without end proves R1-8 without the real ones.
- An `Asker` is free again only when its reading returns (`Asker.swift:29-38`); `Limits.patience` is what the
  asker waits, not what frees it.
- The window tests run on GitHub only, where `CI` is set.
- `docs/sources.md`, *Tried in code*, says that Apple's services are "those whose label begins with `com.apple.`,
  and those whose print names a file in `/System/Library`". The first half goes with D3; the line is changed.
- Plan 04, D6: Apple's services are not printed each minute. D4 keeps that: each is printed once.
- The brief, A3: daily health values are kept for good. D10 keeps the values.
- The engine's cost limit is 1% of one core; `make cost` and `make cost-app` measure it on the operator's Mac only.
- A test may make a named pipe, a link or a folder in a temporary folder of its own: the net for writes reads
  `Sources/`, not `Tests/`.

## Done when

- **R1-1.** `make app` signs with the hardened runtime and fails when the signature read back does not name it.
  `make app trial` is green on GitHub with it.
- **R1-2.** A service with the label `com.apple.shuttled` and a definition in the home folder is not Apple's once
  its print is read: it has its owner by `OwnerRule`, and is printed at each reading from then on. One with such a
  label and a definition under `/System/Library/` is Apple's and is printed once. With 400 unchecked services the
  pretend runner is asked for no more prints in one reading than the limit, the user's first, and for all of them
  within the readings of an hour. `aServiceOfApplesIsApples` says the new rule.
- **R1-3.** A test gives the parser a print in which an argument closes its block and writes `path`, `state` and
  `runs` lines of its own: the detail has launchd's `path` and `state`. A count of runs below zero or above the
  limit reads as no count. `ServiceTally` with the largest and the smallest whole number does not trap. A job with
  a line break in an argument is not printed.
- **R1-4.** A test makes a named pipe in a folder of its own and asks both real readers for it: each answers
  nothing, at once, and a second question to the same asker is answered. A definition of more than 1 MB, and a
  link to one, give nothing; a plain definition reads as before.
- **R1-5.** A process name, an app's name and a crash report's name with a control character and with a
  direction override are kept without them. A name of 200 characters is 40 with `…` in the text of the overload's
  notification and in the line of Health, and whole in the Hogs list.
- **R1-6.** After the Hogs question was asked for 60 different minutes, the database holds no more prepared
  statements than after the first. The answers are those of the tests of iteration 04, unchanged.
- **R1-7.** A record with a minute whose overload ends before it begins, a sleep that ends before it begins, an
  exit code and a signal outside 32 bits, and a memory figure that overflows: the engine starts, each such row or
  value is left out, and the others are read.
- **R1-8.** A pretend tool that writes more than the limit is ended, its outcome is no output, and the answer
  comes before the 2 seconds are over.
- **R1-9.** With the lock free and the port's name held by a test's own port that answers `opens`, the start is
  the first. With the lock held, the start is the second and the holder is asked for its window. A copy that ends
  frees the lock without doing anything for it. `make trial` on GitHub: the second start ends with success, the
  first opens its window, and the record is not touched by the second.
- **R1-10.** Under `io.github.alxb1t.lantern` with both variables set: the folder is the app's own, the start does
  not stand apart, and a line says that the variables were ignored. Under `….trial` and without a bundle: as today.
- **R1-11.** The test of D9 is in the suite: it either fails before the mend and passes after, or it passes
  without a mend and the reason for dropping stands at `FolderWalk.options`.
- **R2-1.** The settings sheet is not restorable; a test says so.
- **R2-2.** A test reads the policy of a scan's thread after `lowerPriority()`: nothing is fetched. A pretend
  scanner that says "not on this Mac" for a root gives the answer of D12, and the content of Disk has the row.
  A root on a volume that is not local is not opened. Section 5.3 of `SPEC.md` has the row.
- **R2-3.** After a daily clean, a row of crashes older than 30 days has its count and no name; one of yesterday
  has both; the trend of crashes over a year is the same before and after. `PRAGMA secure_delete` reads 1 on the
  record.
- **R2-4.** A folder from the environment with a file in it and no `lantern.db` is refused, and the file is as it
  was. An empty folder, a missing one and one with a record are taken. A foreign SQLite file named `lantern.db`
  with tables and `user_version` 0 is refused as no record, and is as it was.
- **R2-5.** `nothingOpensAConnection` is in `make check`, and a line for each of its names shows that the name is
  found. `nothingButTheRecordWrites` fails for a write in a file of a subfolder (shown once, then the file is
  taken out again). Each new name of a way to write is found.
- **R2-6.** `AGENTS.md` has the words of D13, and the sentence of D8.
- **R2-7.** By D14: the flags are in the recipe and `make frame NAME=popover-normal.dark` draws the same picture,
  or the reason for dropping stands at the recipe.
- `docs/mac-pass.md` has the rows below, each with its command and what it must show.
- `docs/sources.md` says how a service is known as Apple's, as D3 has it.
- GitHub's run is green on the branch and on the merge.

## Rows for `docs/mac-pass.md`

What the commands write goes into `.build/`. A result names counts, never a path or a label of the operator's.

| | point | command | what it must show |
|---|---|---|---|
| 1 | R1-1, R1-9: the signature and the two starts on the operator's Mac | `make trial; echo "exit $?"; codesign -dv .build/trial/Lantern.app 2>&1 \| grep -i flags` | `exit 0`, the lines of the trial as before, and `runtime` among the flags |
| 2 | R1-1: the readings under the hardened runtime. **By the operator**, after they install the build | look at Health in the installed app | the SSD's wear and the temperature have values, as before the build: the plug-in and the sensors are still loaded |
| 3 | R1-2: where the `com.apple.` services of this Mac are defined | `launchctl list \| awk 'NR > 1 && $3 ~ /^com[.]apple[.]/ { print $3 }' > .build/apples.txt; while read -r l; do p=$(launchctl print "gui/$(id -u)/$l" 2>/dev/null \| awk -F' = ' '/^\tpath = / { print $2; exit }'); printf '%s\t%s\n' "$l" "${p:-none}"; done < .build/apples.txt > .build/apple-paths.txt; wc -l < .build/apple-paths.txt; grep -c "$(printf '\t')/System/Library/" .build/apple-paths.txt; grep -c "$(printf '\t')none$" .build/apple-paths.txt` | three counts: all, those under `/System/Library/`, those with no file. The result names them and the kinds of the rest. Many outside `/System/Library/` is a finding: they stand under *Other software* by D3 |
| 4 | R1-2, D4: the cost with the checks | `make cost; echo "exit $?"` | under the limit, `exit 0` |
| 5 | R2-1: what the installed app left outside its folder. **By the operator** first: move the lantern in the menu bar with Command held, and use `Add folder` once | `find ~/Library/Preferences ~/Library/"Saved Application State" ~/Library/Caches ~/Library/HTTPStorages -maxdepth 2 -name 'io.github.alxb1t.lantern*' > .build/left.txt; wc -l < .build/left.txt; defaults read io.github.alxb1t.lantern 2>/dev/null \| awk -F' = ' '/ = / { print $1 }' > .build/left-keys.txt; cat .build/left-keys.txt` | no `savedState` folder and no cache. At most one file of preferences, and its keys are AppKit's own, for the icon's place and the panel: none is Lantern's. Any other file is a finding |
| 6 | R2-2: nothing is fetched. **By the operator**, when they have a cloud folder with a folder that is not downloaded | add it in Settings, `Rescan`, look at it in Finder | Disk says `not on this Mac` for it, and Finder still shows it as not downloaded |
| 7 | R2-6: the panel's own menu. **By the operator** | in `Add folder`, a secondary click on a folder | whether the menu offers to rename or to move to the Trash. The result says which; D13 then gains the words |

## A proposed order of phases

The conductor writes the phases; this is one way that keeps each green by itself.

1. **The record and the runner:** R1-6, R1-7, R1-8, R2-3, R2-4. `LanternKit` alone, with records and tools of the tests' own.
2. **The services:** R1-2, R1-3, R1-4, R1-5, and the line of `docs/sources.md`.
3. **The scan:** R2-2 with its row in section 5.3, and R1-11.
4. **The start and the signature:** R1-1, R1-9, R1-10, R2-1, and `make trial` brought along.
5. **The nets and the rule:** R2-5, R2-6, R2-7, the rows of the Mac pass.

## Open

- Whether `launchctl print` writes a line break of an argument raw (R1-3) stays unknown: to see it, a service
  would have to be added to a Mac, which no session does. D5 holds either way.
- A `com.apple.` service stands in *Apple* until its check, at most an hour after a start (D4). Shorter costs more
  prints in the first minutes, which are the dearest already. Row 4 of the Mac pass says what it costs.
- Some of Apple's services are defined outside `/System/Library/`, under `/Library/Apple/` or by a program that
  submits them, with no file. By D3 they stand under *Other software*. Row 3 of the Mac pass counts them; whether
  another folder joins the rule is decided from that count, in a later iteration.
- What a check found is kept for the life of the app (D4). A service that is taken out and added again under the
  same label, from another file, keeps its first answer until Lantern is started again.
- The second look of D9 narrows the moment in which a folder can be swapped; it does not end it.
- The planned document on security says what the rule says, and is written in the iteration of the documents.
