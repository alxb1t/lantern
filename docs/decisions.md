# Decisions

**What was decided and still binds, one line each, with its reason and its source.** A source is a decision of a plan in
`.factory/iterations/`, a line of `.factory/brief.md`, or a section of `design/SPEC.md` that asks for it. Where a later
decision replaced an earlier one, only the later one stands here. The figures are in [limits.md](limits.md), how the
parts work in [how-it-works.md](how-it-works.md). `—` in *why* says that the source gives no reason.

## The promise

| decision | why | source |
|---|---|---|
| a personal tool in a public repo, for the Mac first | — | brief, Q1 |
| a menu bar app that is always on and uses little CPU and battery, with no web dashboard | open from the top bar, always there | brief, Q2 |
| it reads and shows: no model, no actions, nothing to approve, no admin password | first see the data; judgement and actions come after | brief, Q3 |
| four views: Load, Hogs, Disk, Health | the operator's priorities | brief, Q4 |
| the icon shows the load, a popover gives four lines, a window holds the detail | the disk and service lists are too long for a popover | brief, Q5 |
| it stays quiet: a mark on the icon, and a notification for a sustained overload and a health warning only | — | brief, Q10 |
| the name is Lantern | you light the lantern to see what goes on under the hood | brief, Q14 |
| one Swift app that samples the Mac itself: no engine process of its own, no daemon | read-only and Mac-only needs nothing more | brief, A1 |
| not sandboxed, and outside the App Store | the sandbox blocks reading other processes and folders | brief, A2 |
| a state (*ok*, *watch*, *warn*) comes from fixed rules and limits, with no judgement | there is no judge in this version | brief, A7 |
| what reaches outside the app is the login item, notifications, three buttons, the port of the one copy, a click elsewhere that closes the popover, the folder panel, announcements for VoiceOver and what macOS keeps of its own | the promise names all of it (the announcements: plan 14, D1) | plan 11, D13 |
| three tools, read-only, where code is refused: `ps`, `launchctl print`, `system_profiler` | code alone reads none of root's processes | brief, Q16 |
| a tool starts by its full path with fixed arguments and no shell, and only one place starts a process | a test proves that nothing else in the package can | plan 00, D7 |

## The load

| decision | why | source |
|---|---|---|
| three levels: `calm`, `busy` from 6 times the cores, `overloaded` above 13 times; no fourth and no grade | the operator's choice | plan 10, D1 |
| all that follows `overloaded` follows that limit: the word and *watch*, the icon, the popover, a peak, the notice | — | plan 10, D2 |
| while the load is busy the load and the processes are read every 10 seconds | what is born and gone between two readings is then rare | plan 10, D4 |
| one name answers whether a level is overloaded | no second comparison to keep in step | plan 10, D7 |
| the limit as a load of this Mac is worked out in one place, and the charts carry it to the drawings | the drawings do no sum with the cores | plan 10, D8 |
| the line of a chart stands at the limit of the overload, with its load written, and only above it is amber | the limit says when the Mac is in trouble, not the cores | plan 10, D3 |
| the scale runs to twice the cores and grows to the highest bar; a day below the limit has no line and no amber | a fixed scale would flatten a usual day | plan 10, D5 |
| a load below 100 has one decimal, from 100 on none | — | plan 10, D10 |
| a row from before the limit moved is read against the limit in force; the record is not rewritten | such a row is gone after 30 days | plan 10, D9 |
| the app of a process is the outermost bundle that holds its program, else that of the nearest parent with one, else `macOS` for a system program, else none | a tool belongs to the app it was started from | plan 03, D2 |
| the app is found at the reading, not when a screen asks | a parent may be gone a minute later | plan 03, D5 |
| memory is the resident memory of `ps`, added over the processes of one name | Activity Monitor's figure cannot be read for other users | plan 03, D3 |
| `CPU, 24 h` is read from the record, which keeps the heaviest processes of each row | a small, steady process reads low | plan 03, D4 |
| the bars grow wider with the window; the chart stays 144 bars of 10 minutes | — | plan 03, D6 |
| the number and the list follow each reading; the chart is drawn again when a row is recorded | — | plan 03, D7 |
| `Using the CPU now` shows 15 rows at most, of 1% of a core and more | — | plan 03, D8 |
| a time is written with 12 or 24 hours, as the system says | — | plan 03, D9 |
| a choice on the chart is gone when the view is left or the window closes | — | plan 03, D10 |
| `make peak` makes a real peak with busy loops that are copies of itself; it is never part of `make check` | their name in the record is known | plan 03, D12 |

## The hogs

| decision | why | source |
|---|---|---|
| `ps` is the one source of the processes | code alone reads only the user's own | plan 00, D5 |
| the record keeps processes by name: one per name and row, with the app | — | plan 01, D4 |
| a process's CPU is the time it gained between readings | one that is born and gone between two is lost | plan 01, D5 |
| the services come from `SMCopyAllJobDictionaries`, with `launchctl print` for the run count and the file | deprecated by Apple, and it works | plan 00, D6 |
| a service's history is its changes of state, each with its time, with no rows a minute | — | plan 01, D6 |
| the run counts of services that are not Apple's are read with each reading of the services | Apple's are judged by a new process after a failed exit | plan 01, D7 |
| the run counts of Apple's are not read each minute, only of those somebody looks at | some hundreds of services cost too much | plan 04, D6 |
| `Since`, `Runs` and `Failed` count from when Lantern first saw the service, and `Failed` names that day | macOS keeps no older figures | plan 04, D1 |
| runs are summed: growth is added, and a lower count, after a login, is added whole | runs while Lantern is not running are missed | plan 04, D3 |
| `Since` is when the record saw the service enter its state | macOS does not say | plan 04, D4 |
| *Mine* is a service of your own that runs unsigned code from your home; a script that an interpreter runs, or one known by its ending, counts as not signed | read through the code-signing interface | plan 04, D5 |
| `Starts` is worded from the definition file by fixed cases, and else reads `as its definition says` | — | plan 04, D7 |
| `Starts` words each rule of `KeepAlive` by itself, `restarted if it crashes` or `kept running while a file is there`, and the events that start a service, `when matching hardware appears`; `kept running` is for a `KeepAlive` without a condition | a dictionary of `KeepAlive` is a condition, and no promise that the service runs. A rule with no words makes the whole `as its definition says` | SPEC.md, section 5 |
| `Last run` names the minute in which the record saw it, else `not seen yet` | — | plan 04, D8 |
| a last run that was not seen says how macOS says it ended: `not seen yet; macOS says: ended with exit code 1` | the row names the exit, and the detail is to say no less. Of Apple's an exit code of 0 says nothing: it stands also where no run has ended | SPEC.md, section 5 |
| a service of Apple's is never failing: one whose last run ended with an error is idle, with its code in `Last exit`; a crash loop is one for every service | many of them end so in the usual course, only Apple can mend one, and their runs are not counted. One that only has a label of Apple's is marked once its print has told | SPEC.md, section 2 |
| the header counts every service that can be read, of the user and of the system | — | plan 04, D9 |
| with less than 7 days of record, the title of `7 days` reads `CPU time since` and the first day | — | plan 04, D10 |
| `Show in Finder` opens the file of *Defined in*, and `Copy path` puts its path on the clipboard | neither changes a file | plan 04, D2 |
| a service is Apple's only by its print, a definition under `/System/Library/`, never by its label | a label is the service's own to choose | plan 11, D3 |
| `com.apple.` services are checked a few at a reading, until all are; the answer is kept while the app runs | a print of all at once costs too much | plan 11, D4 |
| of a print, `path`, `state` and `program` are taken from before the first block; a run count has a range; a job with a line break in what it says is not printed | a service could write lines into its own print | plan 11, D5 |
| a name from outside loses control and direction characters where it is read; where Lantern speaks it is cut to 40 characters | it is another program's text | plan 11, D6 |

## The disk

| decision | why | source |
|---|---|---|
| the known places, biggest first, each with its age; no map of the whole disk | a full map is a large build and a slow scan | brief, Q8 |
| the known places and their names stand in one file | — | plan 05, D13 |
| a dependency folder is `node_modules`, a `.venv` or `venv` with `pyvenv.cfg`, or `.build`, `target` or `.next` beside its marker; `dist` and `build` are not | they may be your own work | plan 05, D1 |
| at the first start the usual code folders that exist are taken | — | plan 05, D2 |
| the first scan waits for a click on `Rescan` | macOS then asks for its permissions while you look at Disk | plan 05, D3 |
| a project is the nearest folder above that holds `.git`, else the first below the code folder | — | plan 05, D4 |
| the search goes 8 levels down from a code folder | — | plan 05, D5 |
| `Project last touched` is the newest change of a file, without the dependency folders and `.git` | a fetch is no touch | plan 05, D6 |
| a size is the space taken on disk, as `du` counts it; links are not followed, and the scan stays on its volume | — | plan 05, D7 |
| the scan runs at the lowest priority and reads one place at a time | the heaviest thing the app does | plan 05, D8 |
| a scan is due 24 hours after the start of the last full one, and starts only on mains | one that runs when the power goes is finished | plan 05, D9 |
| a scan that is cut off leaves the last full one | — | plan 05, D10 |
| the free space is that of `df`; space that macOS could clear is not free | so it can be lower than Finder's | plan 05, D11 |
| *watch* below 10% free, *warn* below 5% | — | plan 05, D12 |
| after `Open System Settings` the refused places are read once more when the app is active again | you may have allowed them | plan 05, D14 |
| a size on disk is counted in thousands, memory in 1024s, each in one place of the code | as Finder and macOS show them | brief, Q21 |
| a code folder that is not on this Mac is not read, and reads `not on this Mac`; nothing is fetched | no share is read over the network | plan 11, D12 |
| a folder that the walk enters is looked at again before the walk goes in | it could have been swapped for a link | plan 11, D9 |
| a scan keeps 250,000 files with several links in mind for a place or a project; past that one is counted again | a size is then too high, never too low | plan 12, D11 |
| a place whose walk an error cut off reads `not read`, with no mark and no button | what was summed is no size | plan 12, D12 |

## The health

| decision | why | source |
|---|---|---|
| five values: battery, SSD, heat, memory, crashes, each with a trend; crashes without a state | the operator's priorities | brief, Q9 |
| a reading of the health makes one row a day for each value, the day's last; heat, crashes and memory's hours above normal keep what the day had | — | plan 01, D8 |
| a value that macOS does not give reads `not available`, and `make readings` still ends well | a hang or a crash is a failure | plan 00, D10 |
| degrees come from the sensor interface that Apple does not document, else they are not available | no documented interface gives them without a password | brief, Q17 |
| `Now … °C` is the hottest sensor on the chip | — | plan 06, D3 |
| the chip's sensors are the controller's keys that begin with `Tp` and `Te` | these are the cores; the names stand in one place | plan 06, D5 |
| the battery is *ok* while macOS calls it Normal, else *warn*; the dotted line at 80% stays in the trend | what it holds only falls, and a *watch* would never let go | plan 06, D1 |
| the battery's health is the system's own figure, from `system_profiler` | no interface for code gives it | plan 00, D3 |
| the wear of the SSD is read from the drive itself through IOKit, and is `not available` where that asks for a password | — | plan 00, D8 |
| the battery and the SSD are asked until they answer, three times a day at the most | a slow tool must not leave a day empty | plan 12, D3 |
| memory's state is the pressure that macOS reports; the swap is shown and has none | — | plan 01, D2 |
| the Memory row leads with the pressure, and its trend is the hours a week above normal | the pressure carries the state | plan 06, D2 |
| the popover says `memory pressure warning` or `critical` | — | plan 06, D8 |
| the swap is shown in 1024s | as macOS shows memory | plan 06, D14 |
| crashes has no state: a count, the newest report and the trend, with no mark and no word | by the design's limits the mark would never go | plan 06, D12 |
| crash reports of the last 30 days, the user's and the system's; hang reports are left out | — | plan 06, D6 |
| a mark of a trend is one week: the battery's last reading, the SSD's tick if all were `Verified`, else the sum | — | plan 06, D7 |
| the line of the first 7 days counts from the first row of the record | — | plan 06, D9 |

## Notices and settings

| decision | why | source |
|---|---|---|
| `Start at login` is on from the first start, only from an Applications folder | a copy in a build folder never registers | plan 07, D1 |
| an overload is told when the load was above the limit for 5 minutes, once for a peak, at most once an hour | one notice, not a stream | plan 07, D2 |
| the hour is 60 minutes from the last overload notice, by the engine's clock | — | plan 07, D8 |
| macOS is asked to allow notices at the first moment that one would be sent, and never again | refused, the switches say `Turned off in System Settings` | plan 07, D5 |
| a notice has no sound and no buttons, and names the figures of the moment; the Memory one reads the swap | — | plan 07, D9 |
| `Notifier` says whether a notice is wanted, and the engine asks it also before it looks for one to tell | a switched-off notice costs nothing, and an overload that nobody wanted is not counted as told | plan 16, D9 |
| notices go through an interface | a test sends to a pretend centre | plan 07, D4 |
| the settings are a file in Lantern's own folder, not in the system's preferences | a session with a folder of its own never touches yours | plan 07, D3 |
| `Add folder` opens the system's chooser; a folder removed leaves the list and the record, and nothing on disk | — | plan 07, D6 |
| a folder that is added is read at the next scan | `Rescan` shows it at once | plan 07, D7 |
| the settings button, Command-comma and Disk's empty list open the settings sheet | — | plan 07, D10 |
| a setting that cannot be written goes back, and reads `Could not be saved.` until the next change that is kept | — | plan 12, D15 |
| the settings file keeps its names and values; an unknown entry stays, an unknown value reads as the default | no setting is lost | plan 16, D8 |

## The look and the window

| decision | why | source |
|---|---|---|
| quit is a menu on the icon, by a right-click, and Command-Q with the popover or window open | the menu is the system's own | plan 02, D1 |
| the icon gets its dot for *warn* only | — | plan 02, D2 |
| a marked icon says `, warning` after its look | the first words of each label stay | plan 14, D4 |
| with no data no view has a state, and the icon has no dot | — | plan 12, D13 |
| what keeps the app from its work is said: another Lantern, a newer record, no record, a row not recorded | — | plan 12, D14 |
| the status item and popover are AppKit's; what is in the popover and window is SwiftUI | the menu and a ground of its own need it | plan 02, D4 |
| the popover has its own ground to its edge, `hasFullSizeContent`, with 13 pt of room for the arrow at each side; the arrow stays the system's | the ground then fills also under the arrow | SPEC.md, section 4 |
| the settings sheet has its own ground, in a window with a full-size content view | its outline and shadow are the system's | plan 07, D11 |
| the app draws the sidebar itself | the system's list draws the chosen item in its own colour and sets items 32 pt apart | SPEC.md, section 10 |
| the window's three buttons are placed 18 pt from the top and left after each layout | macOS puts them back; they are 14 pt wide, 23 pt apart, where the frames have 12 and 20 | SPEC.md, section 5 |
| the app icon is the lantern alone | it is the name, and the small drawing shows the same | brief, Q15 |
| the icons and the signs are shapes in code, from the coordinates of the design; the icon's looks are templates | — | plan 02, D8 |
| the drawn screens are proven by pictures of a window that is never shown, compared by eye; no Screen Recording permission | Chrome and AppKit draw type differently | plan 02, D14 |
| three appearances, `Auto`, `Light`, `Dark`; `Auto` follows macOS | — | plan 09, D1 |
| `Appearance` stands in the first group of Settings, under `Start at login` | the word of System Settings | plan 09, D3 |
| *Increase contrast* holds in all three | — | plan 09, D6 |
| the choice goes through an interface, and a folder of its own has its own | — | plan 09, D5 |
| the appearance changes no colour and no token | — | plan 09, D8 |
| the icon is in the Dock while the window is open, and at no other time | — | plan 09, D9 |
| a minimised window and one on another space are open | — | plan 09, D10 |
| the app starts without a Dock icon and changes its kind while it runs | `LSUIElement` stays | plan 09, D11 |
| a trial, whose window is not seen, has no Dock icon | — | plan 09, D12 |
| a click on the Dock icon brings the window to the front; `Quit` of its menu ends Lantern | — | plan 09, D13 |
| while the icon is in the Dock, macOS shows the app's menu bar | — | plan 09, D14 |
| with the window open a popover put away leaves it the keys; without, they go back to the app that had them | — | plan 09, D15 |
| in the smallest window the settings sheet stays inside, with one row of the folders | — | plan 09, D17 |
| the window is never below 680 × 440: set after its content, asked for by the view, and kept at a resize | macOS sets the smallest size to nothing once | plan 10, D14 |
| what scrolls is as wide as the view, and a scroll bar that takes room stands in the margin | no column moves | plan 10, D15 |
| which kind of scroll bar the Mac has is read through an interface | a test gives one that takes room | plan 10, D16 |
| the ring round a list ends left of a bar | — | plan 10, D17 |
| rows of a list are flush; the slot for a later control and its line are tokens only | no list keeps the space | plan 15, D1 |
| no token leaves `tokens.json`; those that no view uses are held for the design | it is the design's | plan 15, D5 |
| an announcement goes through an interface, and is posted whether or not VoiceOver is on | macOS drops it when nobody listens | plan 14, D1 |
| the words said are `Path copied`, `Scan finished` and that a switch was not changed or is off in System Settings | nothing new is written on the screen | plan 14, D2 |
| `Scan finished` is said only for a scan that `Rescan` started, while the window is open | the daily one ends in silence | plan 14, D3 |
| a project's path stands after its name in the row | the eye learns where it lies without the pointer | plan 14, D6 |
| in a list with rows Up and Down move the row and Page keys scroll; elsewhere all four scroll | one rule for the keys | plan 14, D7 |
| a text that a row may cut has a tooltip, whether it is cut or not | rows of processes are no stops of the keyboard | plan 14, D8 |

## The record

| decision | why | source |
|---|---|---|
| the history is one SQLite file: rows kept 30 days, daily health values for good | trends need years, peaks a day of minutes | brief, A3 |
| the file has a version; one of a newer Lantern is refused and left as it is | — | plan 01, D9 |
| a file of an older version is carried over, not refused | — | plan 06, D4 |
| the data folder is `~/Library/Application Support/io.github.alxb1t.lantern`, and the app moves no older one | another app used the old name | plan 13, D12 |
| the time the Mac slept leaves no rows, and is told from the clocks | — | plan 01, D11 |
| the engine takes its time from an interface | a test moves the clock | plan 01, D10 |
| a running copy holds a lock on a file `lock` in its data folder; a second start asks it through a port and ends | the lock, not the port, says that a copy runs | plan 11, D7 |
| a folder named for the data that holds somebody else's files is refused | nothing is written there | plan 11, D11 |
| the name of a crashed program is forgotten after 30 days, and what is deleted is overwritten | — | plan 11, D10 |
| the record waits 2 seconds for a lock | only another Lantern can make it wait | plan 12, D4 |
| the record keeps its version and all its steps, with a test that carries a file over from the first version and from the fourth | — | plan 15, D3 |

## The engine and its cost

| decision | why | source |
|---|---|---|
| with a screen open on mains the load is read every 5 seconds | — | plan 01, D12 |
| the record keeps one row a minute on mains while the processes are read oftener, and a row holds the CPU of a process summed over it | — | plan 01, D1 |
| the health is read each hour, and each 6 hours on battery | — | plan 01, D8 |
| the limit is under 1% of a core and under 60 MB; when the CPU is above it the services yield, then the processes; nothing yields for the memory | the brief's target | plan 01, D3 |
| the engine runs inside the app's process | — | plan 02, D11 |
| what the main thread used is not weighed, while `make cost` judges the whole process | drawing is no cost of the engine | plan 12, D6 |
| the 10 seconds of a busy Mac have no limit in time | the readings are for that very time, and cost gives way by itself | plan 12, D7 |
| after a wake the services, and on battery the processes, are read 15 seconds later, and the health no sooner | a wake may be over before then | plan 12, D8 |
| the controller's list of keys and Apple's services with another label are read once at a start, not kept | 55 ms for the keys | plan 12, D9 |
| macOS is told of background work with no screen open, and of the user's with one | — | plan 12, D10 |
| the app ends 5 seconds after it was asked to, whatever has not returned | some waits take no cancel | plan 12, D5 |
| 60 MB hold with no screen; with the window open the limit is 90 MB | the brief's figure is for a day without a screen | plan 12, D16 |
| the engine is one actor, and every question runs on it, on one connection to the record | a second connection only if questions grow | plan 16, D4 |
| the engine tells no change of its own for a setting until a view must follow one | no session would read it | plan 16, D1 |

## The code, tests and build

| decision | why | source |
|---|---|---|
| one Swift package with no code from others and no Xcode project; SQLite is the system's | a test can open a window of the part that is seen | brief, A8 |
| what wins is a plan, then `design/SPEC.md`, then `tokens.json`, then the HTML frames | the plans settle what the design left open | brief, A9 |
| a reader is an interface, and the engine and views take the interface only | — | plan 00, D4 |
| each frame has a pretend state with its figures, for `make pictures` and the tests | — | plan 03, D11 |
| tests and pretend states use invented names for services, programs and paths | — | plan 04, D11 |
| a test of the scan builds its own tree of folders in a temporary folder | — | plan 05, D16 |
| a helper that both test targets need, and a pretend Mac may hold, lies in `LanternPretend` | — | plan 15, D8 |
| `make trial` waits for a line that begins `Lantern, ` and is not that of no data | — | plan 13, D15 |
| each pretend key and click of a window test pumps the loop for its full time | an early end let work run among the tests | plan 13, D16 |
| each limit of sections 2 and 8 of the design has one name in one file | — | plan 01, D15 |
| `make pictures` is no part of `make check` | — | plan 02, D16 |
| no test holds the words of Hogs and Health to a frame | the plans differ from the frames there | plan 13, D17 |
| a value of the health has one file of words and rules; the switches over values stay exhaustive | the compiler names a new case | plan 16, D2 |
| what acts outside is one value, `Outside`, beside `Mac`, built once for the app and once for a start apart | one place for each thing | plan 16, D5 |
| the four sessions share one protocol, `follow()` and `leave()` | the window keeps them by view | plan 16, D7 |
| a file goes to `LanternTools` only if the app and libraries name nothing it declares | the app links no code of a program | plan 17, D2 |
| what the programs need of the library is `package`, not `public` | — | plan 17, D3 |
| the delegate of the app lies in `LanternOutside` with the real parts | it is the app itself, and what ends it | plan 17, D5 |
| `Outside` is built in `LanternOutside`, and `main.swift` names no type of the Mac | — | plan 17, D6 |
| the tests stay two flat targets | a test is found by the name of what it tests | plan 17, D7 |
| `LanternKit` is foldered by layer, with what fits none at the top | — | plan 17, D8 |
| `LanternLook` is foldered by kind: tokens, drawings, parts, views, window, menu bar | — | plan 17, D9 |
| `LanternPretend`, `pictures` and the programs keep flat folders | — | plan 17, D10 |
| a released app ignores `LANTERN_FOLDER` and `LANTERN_UNSEEN`; they count only without a bundle or in a `.trial` one | they are for sessions and trials | plan 11, D8 |
| a trial's bundle without a folder of its own does not start | it would take the user's record | plan 13, D13 |
| `make engine` keeps its record in `.build/engine/` unless a folder is named | never in the app's own by chance | plan 13, D14 |
| the app is signed with the hardened runtime and no entitlements, and `make app` reads the signature back | — | plan 11, D2 |
| the signature is ad hoc | the MacBook has no signing identity; macOS may ask for a permission again | plan 02, D5 |
| the frames are drawn by a Chrome of a folder of its own, off the network | Chrome wrote into the user's profile otherwise | plan 11, D14 |
| window tests run only where `CI` is set; `make check-screen` sets it | on a Mac in use they take the keyboard | plan 13, D8 |
| tests of the drive and the sensors are skipped on a virtual Mac | GitHub's has neither | plan 13, D9 |
| `make check` is held to the Xcode of `.xcode-version`, and says so, not in red, when another is in use | — | plan 13, D10 |
| a pump of the main loop that took too long is said in the log, and is no failure | a slow Mac is no failure | plan 13, D11 |
| `make readings`, `disk`, `engine`, `peak`, `cost` and `cost-app` are kept, each for a proof that is run again | — | plan 15, D2 |
| the adaptors that only hand a question to macOS have no test | a test would ask the real Mac to act | plan 13, D21 |

## The release

| decision | why | source |
|---|---|---|
| the licence is MIT, held by `the Lantern authors` | — | plan 13, D1 |
| one licence for the whole repo, the design with its icons, tokens and frames | — | plan 13, D2 |
| the version stands once, in `Sources/app/Info.plist` | `make dmg` and `make version` read it | plan 13, D3 |
| the bundle says from which commit it was built | an installed app can be held against a tag | plan 13, D4 |
| `make dmg` packs the bundle with a link to Applications, signed ad hoc and not notarised | no Apple Developer membership | plan 13, D5 |
| GitHub builds the disk image on each push and keeps no file | the released one is built on the MacBook | plan 13, D6 |
| the tag and the release are made on the operator's MacBook alone | — | plan 13, D7 |
| the tag is `v1.0.0`, and the release offers the `.dmg`, which macOS refuses until allowed | — | plan 08, D4 |
| the steps of a release stand in `docs/release.md` | — | plan 13, D22 |
