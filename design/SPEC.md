# Lantern, build spec

Version 1, read-only. A macOS menu bar app for one Mac: Apple M1 Pro, 10 cores, 16 GB, 460 GB disk.

The frames are in `screenshots/` and `html/`; `README.md` maps each one to its section here. Where a frame and this file disagree, this file wins.

The figures in the frames, and in the examples of this file, are sample data. Section 14 lists the ones that were measured on the owner's Mac. All the others are invented for the design. None of them is a constant of the app.

## 1. What it is, and what it never does

Lantern shows load, hogs, disk and health. It never changes the Mac. It has no control that cleans, quits, deletes or stops anything.

It has four parts: the menu bar icon, the popover, the window, and two notifications. It starts at login. Closing the window does not quit the app: the lantern stays in the menu bar.

**The icon in the Dock.** The app icon is in the Dock while the window is open, and at no other time. The app starts without it (`LSUIElement`), and the popover alone brings none. It comes when the window opens and goes when the window is closed. A minimised window is open, and so is one on another space: the icon stays. A click on it brings the window to the front. While it is there the app is in Command-Tab, macOS shows the app's menu bar, and the menu of the icon is the system's: its `Quit` ends Lantern as `Quit Lantern` does.

Text on screen is a name, a number or a state. The one exception is the line of words at the top of the popover (section 4). Do not add tips, greetings or advice.

**Not in this version:** cleaning, deleting, quitting or stopping anything; uninstalling apps; advice or chat from an AI; a findings inbox; malware or security checks; network traffic; a map of the whole disk; scheduled jobs; widgets; an iPhone or web version; accounts; themes; settings beyond those in section 7. Leave room for a fifth view, and for nothing else; the line and the control of a later version have their sizes in the tokens, and no row keeps them (section 10).

## 2. States and rules

There are three states: *ok*, *watch*, *warn*. They are the only things in the app whose colour has a meaning. The grounds and the accent carry the look; they carry no meaning. The accent marks selection and controls, never a state. The one other warm thing is the lantern sign, which is a glyph and never a text colour (section 10).

| Subject | ok | watch | warn |
|---|---|---|---|
| Load | calm: below 60. busy: 60 to 130 | overloaded: above 130 | never |
| Disk, free space | 46 GB or more (10%) | below 46 GB | below 23 GB (5%) |
| Service | running, idle | failing: the last run ended with an error, and the service is not Apple's | crash-looping: 5 or more failed starts in 10 minutes |
| Battery | above 80% and condition "Normal" | 80% or less, condition "Normal" | condition is not "Normal" |
| SSD | self-test "Verified" | wear 80% or more, if the Mac gives wear | self-test is not "Verified", or wear 100% |
| Heat | thermal state nominal or fair | serious | critical |
| Memory | swap below 6 GB and pressure normal | swap 6 GB or more, or pressure warning | pressure critical |
| Crashes, 30 days | 0 to 9 reports | 10 or more | 25 or more |

The levels scale with the core count: busy starts at 6 × cores, overloaded above 13 × cores. The figures above are those of 10 cores. `overloaded` is for when the Mac is in real trouble: a load above its cores is usual work.

**A load on screen** is written with one decimal below 100, `4.3`, and as a whole number from 100 on, `142`: in the window, the popover, the chart, the notification and what VoiceOver says.

**State of a view.** The sidebar and the popover show the worst state inside the view. For Disk this is the state of the free space only. For Health, the popover names the worst value; on a tie it takes the first in the order Battery, SSD, Heat, Memory, Crashes.

**Old and large is not a state.** A place of 5 GB or more, unused for 90 days or more, stands out by weight: name, size and age in semibold. A project does the same from 1 GB of dependency folders and 90 days untouched. Neither gets a colour, and neither changes the state of Disk.

**Not states:** *not allowed*, *not available* and *not read*. They are written in `text.secondary` and have no state mark.

## 3. Menu bar icon

18 × 18 pt template image in one colour. macOS colours it for a light or dark menu bar. It is a lantern, and its light grows with the load: a small flame when calm, a full glass when busy, light past the glass when overloaded.

| Look | When | Accessibility label |
|---|---|---|
| calm | load below 60 | Lantern, load calm |
| busy | 60 to 130 | Lantern, load busy |
| overloaded | above 130 | Lantern, overloaded |
| no data yet | there is no data (section 8) | Lantern, no data yet |

**The mark** is a dot at the top right. It shows on any look while any view holds a *warn*. It does not show for *watch*. With no data no view has a state (sections 4, 5 and 8), so no view holds a *warn* then: the unlit lantern stands alone until the next reading of the load (plan 12, D13). A marked icon says `warning` after the label of its look, such as `Lantern, load calm, warning` (plan 14).

The look is drawn from the 1-minute load average. It changes only after two readings in a row agree, so that it does not flicker. Each look is a fixed drawing. It is not a live value.

Click: opens the popover. Click again, click outside, or Escape: closes it. While it is open, macOS draws its own highlight behind the icon.

## 4. Popover

320 wide, padding 8, under the icon. `MenuBarExtra` in window style, or `NSPopover`. Its ground is `ground.popover`, a quiet gradient in the blue of the window, so that the popover and the window look like one place. It takes the place of the system's popover material. macOS draws the popover's outline and shadow.

**The top line**, 38 high: the lantern sign at 18 pt with its glow, then the line of words in `type.line`. The line is made by fixed rules, given below. With four rows the popover is 247 high.

Four rows, 36 high; Load is 44. Leave room for a fifth. Each row names its view at the left, in `text.secondary`: `Load`, `Disk`, `Hogs`, `Health`. Each row is a panel, with 4 pt between panels, and one button: it opens the window on its view. So that a row reads as a panel on the blue ground, it has a fill and an edge of its own: `panel.popover` and `panel.popover.edge`. A row at *watch* has the edge `panel.edge.watch`; a row at *warn* has `panel.edge.warn`.

| Row | Value | Right side |
|---|---|---|
| Load | `4.3 calm`: the number in `text.primary`, the level in `text.secondary`. When overloaded: `189` and the mark with *overloaded* | the hour chart |
| Disk | `86 GB free of 460` | state |
| Hogs | the count and worst kind: `1 crash-looping service`, else `1 failing service`, else `nothing failing` | state |
| Health | the worst value: `battery 80%`, `battery needs service`, `swap 6.8 GB`, `SSD failing`, `heat critical`, `10 crash reports` | state |

Footer, without a hairline: `Read 14:32:05` at the left; `Open Lantern` and the settings button at the right. `Open Lantern` opens the window on the view it last showed. The settings button opens the window with the settings sheet.

| State | What changes |
|---|---|
| First day | the hour chart is replaced by `no history yet` until 10 minutes have been recorded |
| All is well | every state reads *ok*, in `text.secondary`. The line reads `All quiet.` The lit lantern is the only warm point |
| On battery | the lantern is dim. The footer reads `Read 14:27, on battery` with a battery symbol before it |
| No data | the lantern is out, and the line reads `No reading yet.` Each value reads `reading`, with no state and no chart. The footer shows no read time |

**The line of words.** Take the first case that applies.

| | Case | Line |
|---|---|---|
| 1 | the lantern is out | `No reading yet.` |
| 2 | one or more views at *warn* | `One warning.` `Two warnings.` `Three warnings.` `Four warnings.` |
| 3 | two or more views at *watch* | `Two things to look at.` `Three things to look at.` `Four things to look at.` |
| 4 | one view at *watch*, and it is Load | `Overloaded since 10:41.` |
| 5 | one view at *watch*, any other | `One thing to look at.` |
| 6 | all *ok*, and the load is busy | `Busy since 14:10.` |
| 7 | all *ok*, and the load is calm | `All quiet.` |

**Trouble** (plan 12, D14). When the engine does not run, the popover is as with no data, and its line says why in place of `No reading yet.`:

| The record | Line |
|---|---|
| another Lantern has it | `Another Lantern is using the record.` |
| a newer Lantern wrote it | `The record is from a newer Lantern.` |
| it cannot be opened for any other reason, such as a folder that is refused or cannot be written | `Lantern cannot open its record.` |

When the row of the last minute was not written, the line reads `The last minute was not recorded.` until a row is written again, in place of cases 2 to 7. The views stay as they are. With no data, the line of the lantern that is out comes first.

A view counts once, by its state (section 2). Load counts as a view at *watch* while it is overloaded. Case 2 counts the views at *warn* only. A time is when that level began. On battery the line stays as it is. With a fifth view the counts go on to five.

Keys: Up and Down move between rows, Return opens, Escape closes.

## 5. Window

760 × 520, resizable; smallest size 680 × 440.

**Frame.** The window has no title bar: the content and the sidebar reach its top edge (a hidden title bar with a full-size content view). The sidebar has the full height of the window, and the window's three buttons stand on it, at the top left, 18 pt from the top. The header of the content and the top of the sidebar move the window when dragged. The sidebar cannot be folded away: there is no control for it, and the smallest size of the window keeps it.

Sidebar 156 wide, content beside it with 20 pt at each side. The content ground is `ground.sky`, a gradient from top to bottom; the sidebar is `ground.sidebar`. Content scrolls under the 48 pt header. What scrolls is as wide as the view, with its 20 pt at each side, whether a scroll bar shows or not, so no column moves when one comes; a bar that takes room, as with a mouse, stands in the 20 pt at the right, and a ring round a whole list ends left of it. Some frames are taller than 520, to show the content that scrolls.

The app remembers size, position and last view. When the window grows, the name column and the charts take the extra width; figures keep their column widths.

**Sidebar.** Load, Hogs, Disk, Health, with room for a fifth. Settings is at the bottom. An item shows a state mark at its right for *watch* or *warn*, and nothing for *ok*. Keys: Command-1 to Command-4, Command-comma for settings.

**Header.** The view's name at the left. The lantern sign, at 16 pt and without glow, stands first in the group at the right, in every view. After it:

| View | At the right of the header |
|---|---|
| Load, Health | the read time: `Read 14:32:05`; on battery, `Read 14:27, on battery` |
| Hogs, processes | the period switch, `24 hours` or `7 days`, and no read time |
| Hogs, services | the count, `568 services, 1 failing`, and no read time |
| Disk | the scan time or the scan's progress, and `Rescan` (section 5.3) |

On battery the lantern is dim, in every view. Frame: `load-on-battery`.

**With no data** (section 8) the lantern is out, and Load and Health read `No reading yet` in place of the read time. As in the popover, no view has a state then, so the sidebar shows no marks. Load shows the one word `reading`, in `type.title` and `text.secondary`, in place of its number and level; its chart shows the history it has, and its *now* list is empty. Hogs, Disk and Health show what they last read. Frame: `load-no-data`.

When the engine does not run (section 4, *Trouble*), Load and Health read the same words as the popover's line in place of `No reading yet`, and each value reads `reading`.

### 5.1 Load

1. The load now in `type.figure`, its level, and `load now, against 10 cores`. When overloaded, the level takes the *watch* mark and colour.
2. The 24-hour chart. Each peak has its highest load written above it, in `state.watch`, semibold. Minutes in which the Mac slept have no bar.
3. `Using the CPU now`: process, app, CPU, CPU over 24 h, memory. Heaviest first. Rows below 1% are left out. The column headers read `Using the CPU now`, `App`, `CPU`, `CPU, 24 h`, `Memory`; the first header is the title of the list.

**A peak** begins when the load goes above 130 (13 × cores) and ends when it stays at 130 or below for 5 minutes. Peaks shorter than 2 minutes are not marked.

**Choosing a moment**

| Control | Does |
|---|---|
| Pointer over the chart | a dashed accent rule follows it; the time and load show beside the rule |
| Click on a peak or its number | selects the whole peak |
| Click anywhere else on the chart | selects that 10-minute bar |
| Left and Right arrow | move the selection by one bar |
| `‹` and `›` | previous and next peak, counted from the selection; disabled when there is none in that direction |
| `Clear`, or Escape | removes the selection |

With a selection, every other bar turns `chart.soft`. The selection is a band in `fill.selected` over the height of the plot, with a 1 pt rule in `accent` at each side; the rules run 4 pt below the baseline. The number of a selected peak stands on a pill, 36 × 16 with radius 4, filled with `fill.selected`, in `accent`, semibold.

A heading and a list appear between the chart and the *now* list. The heading is one line: the time in semibold, then one text in `text.secondary`, and at the right `‹`, `›` and `Clear`.

| Selection | Heading | Below it | Frame |
|---|---|---|---|
| a peak | `Peak, 10:41 to 10:57`, `16 min, up to 189`, and the *overloaded* mark | the list `Using the CPU then` | `load-peak-selected` |
| any other moment | `02:02 to 02:12`, `load 2.4` | the list `Using the CPU then` | `load-moment-selected` |
| a moment while the Mac slept | `04:42 to 04:52`, `The Mac was asleep.` | no list | `load-asleep` |
| a moment before the history began | `09:02 to 09:12`, `No record for this time.` | no list | `load-no-record` |

In `Using the CPU then`, CPU is each process's highest value in that stretch.

The large number always stays the load now.

**What the app must record for this:** every minute, the load and the 15 processes with the most CPU. Keep 30 days. The chart shows the last 24 hours of them; *7 days* in Hogs is a view of the same record.

Load counts work that is waiting as well as work that is running. The CPU column therefore does not add up to the load, and is not meant to. In the measured build, the listed processes add up to 197% while the load was near 19.

First day: the chart keeps its axis, has its line as on any day (section 10, *Charts, one family*), and says `History starts today at 13:44.` The CPU column header names the span that exists: `CPU, 48 min`. The small drawing, the lantern alone, stands on the baseline, in the empty part of the chart (section 15).

### 5.2 Hogs

A switch in the header: `Processes` or `Services`.

**Processes.** Switch at the right: `24 hours` or `7 days`. Both are views of the minute record, which is kept 30 days (section 5.1). Columns: name, app, CPU time, chart by hour, memory. The headers read `CPU time over the last 24 hours`, `App`, `CPU time`, `By hour`, `Memory`; the first is the title of the list. Sorted by CPU time over the period. The list shows the 12 processes with the most CPU time. The chart by hour is scaled to the busiest hour of its own row: it shows the shape of the day, and the number shows the amount. With `7 days`, the title reads `CPU time over the last 7 days`, the chart has 21 bars of 8 hours, and its header reads `By 8 hours`. Frame: `hogs-7-days`.

**Services.** The header reads `568 services, 1 failing`. Columns: `Service`, `State`, `Since`, `Runs`, `Last exit`.

Order: first crash-looping, then failing, with no group title. Then the groups *Mine*, *Other software*, *Apple*, each with its count. *Apple* starts folded and says `none failing`. A failing service is listed once, at the top; its group says `listed above`. A group shows its first 5 rows, and under them `Show 23 more`, with the count of the rest. A click shows all of them; the group stays long until the view is left.

Who installed a service:

- *Apple*: defined under `/System/Library`;
- *Mine*: defined in `~/Library/LaunchAgents`, and the program it runs lies in my home folder and is not signed by a developer;
- *Other software*: all others.

`Since` is when the service entered its present state. `Last exit` reads `none` when the service has not ended yet.

A service of Apple's whose last run ended with an error is idle, and `Last exit` has its code: many of them end so in the usual course, and only Apple can mend one. A crash loop is one for every service.

A click on a row, or Return, opens it. The detail sits on a panel under the row. It shows *Runs* (the command), *Defined in* (the file), *Starts* in plain words (`every night at 02:00`), *Last run* with its result (`today 02:00, ended with exit code 1`), *Failed* as a share of the runs (`134 of 134 runs`), and two buttons: `Show in Finder` and `Copy path`. Both act on the file named in *Defined in*. After `Copy path` the button reads `Copied` for 2 seconds.

*Starts* names each way that the service is started, and then when macOS starts it again: `when the Mac starts, when matching hardware appears, and restarted if it crashes`. `kept running` stands only where its definition keeps it so without a condition. A run that Lantern did not see has no time: *Last run* reads `not seen yet`, and with what macOS says of its end, `not seen yet; macOS says: ended with exit code 1`. *Failed* of a service of Apple's reads `not counted for Apple's services`.

First day: the list title reads `CPU time since 13:44`, and the chart by hour has bars only for the hours that exist. The services list is complete from the first minute; `Runs` is then the count macOS gives. Frame: `hogs-first-day`.

### 5.3 Disk

1. Free space in `type.figure`, `free of 460 GB`.
2. The key: `Known places` 70 GB, `Everything else` 304 GB, `Free` 86 GB.
3. The disk bar. The key and the bar sit on one panel. The upper bar is the whole disk, to scale. The lower bar enlarges the known places, because at full scale most of them are too thin to name.
4. *Known places*: name, path, size, last used. Biggest first. Headers: `Known places`, `Size`, `Last used`.
5. *Dependency folders*: beside the heading, the count `250 in 19 projects`; at the right, the label `Sort by` and the switch `Size` or `Untouched`. Columns: `Project`, `Folders`, `Size`, `Project last touched`. The list shows its first 3 projects, and under them `Show 16 more`, with the count of the rest. A click shows all of them; the list stays long until the view is left. After the name of a project stands its path from `~`, as in a known place: in `type.path` and `text.secondary`, shortened in the middle when it is long, and the first to be cut when the window is narrow. A project outside the home folder has its full path, shortened the same way. VoiceOver hears the path whole, after the name (plan 14, D6). The tooltip of a project is its full path.

Pointer over a place, in the bar or in the list: both light up, and the row shows `Show in Finder` and `Copy path` as two symbols. Parts too narrow for a name show it in a tooltip, with the size: `Go modules, 0.8 GB`. A long path is shortened in the middle, and VoiceOver hears it whole.

Known places in this version: `~/.cache`, `~/Library/Caches`, `~/Library/Containers/com.docker.docker`, `~/.ollama/models`, `~/Downloads`, `~/.npm`, `~/go/pkg/mod`. Names: Tool caches, App caches, Docker, Ollama models, Downloads, npm cache, Go modules.

Sizes are space used on disk, not apparent size. *Last used* is the newest access or change of any file inside.

| State | What shows |
|---|---|
| Scanned | `Scanned today 09:12` and `Rescan` |
| Scanning | `Scanning, 3 of 7 places`; `Rescan` disabled; a 3 pt progress line; `Grey sizes are from 09:12, until each folder is read again.` Each row has a symbol before its name and a value in the column `Read` (below). The free space is always current |
| Not allowed | a lock, `not allowed`, and `Open System Settings`. Below: `macOS has not let Lantern read this folder. Its size is counted in everything else.` The row goes to the end of the list |
| Not read | an error cut the walk through the folder off: `not read`, in `text.secondary`, with no lock and no button, and below the row `Lantern could not read this folder to its end.` Its size is counted in everything else. A code folder whose search was cut off has such a row and line at the end of *Dependency folders*, and its projects are not listed. No frame |
| Empty | `0 GB` and `empty` |
| Not found | the name in `text.secondary` and `not found`; no size |
| Not on this Mac | a place or a code folder in a cloud folder that is not downloaded, or on a network share, is not read: nothing is fetched. A place: as *Not found*, with `not on this Mac` in `text.secondary`. A code folder has such a row too, at the end of *Dependency folders*, by its path from the home folder on, such as `~/Work`; with no project to show, no message stands there. No frame |
| Not scanned yet | the header reads `Not scanned yet`, with `Rescan`. The key reads `Used` 374 GB and `Free` 86 GB; the upper bar shows used space in `chart.soft` and free space; the lower bar is hidden. The known places are listed by name and path, with no size and no age. *Dependency folders* is not shown. Frame: `disk-not-scanned` |
| First scan | as *Scanning*, but there are no older sizes: the line about grey sizes is left out, and a place that is not read yet has no size and no age. The key, the bars and *Dependency folders* are as in *Not scanned yet* until the scan ends. Frame: `disk-first-scan` |
| No project folders set | under the heading `Dependency folders`, which then has no count and no switch: the small drawing, and under it `No code folders are set.` with a `Settings` button, which opens the settings sheet. Frame: `disk-no-code-folders` |
| No dependency folders found | the same, with `No dependency folders found.` and no button |

**While it scans**, each row of *Known places* shows where it stands:

| Row | Symbol before the name | Column `Read` | Size and age |
|---|---|---|---|
| read in this scan | `checkmark`, in `text.secondary` | the time it was read, `14:31` | new |
| being read | the scan symbol, in `accent` | `reading` | from the last scan, in `text.secondary` |
| not read yet | `circlebadge.fill` at 2 pt, in `text.secondary` | `waiting` | from the last scan, in `text.secondary` |

The **scan symbol** is the SF Symbol `arrow.triangle.2.circlepath`, 12 pt, in `accent`. It turns once in 1.6 s while its place is being read (section 10, Motion).

`Open System Settings` opens Privacy & Security, Files and Folders: `x-apple.systempreferences:com.apple.preference.security?Privacy_FilesAndFolders`. When the app becomes active again, it reads the folder once more.

The app scans once a day while on power. `Rescan` starts a scan at once.

### 5.4 Health

Five rows, each on its own panel, 6 pt apart. A panel has three columns, 12 pt apart (`health.columns`): name and state, 76 wide; value and one line of plain words, flexible; trend, 196 wide. A panel whose value is at *watch* has the edge `panel.edge.watch`; at *warn*, `panel.edge.warn`.

| Row | Value | Line | Trend |
|---|---|---|---|
| Battery | `80%` of design capacity | `244 of 1000 cycles. Condition: Normal.` | line, with a dotted line at 80% |
| SSD | `Verified` self-test | `Wear: not available.` or `Wear: 4%.` | one tick per week the test passed; a gap where it did not |
| Heat | `Normal` thermal state | `Degrees: not available.` or `Now 80 °C.` | bars: hours per week above normal |
| Memory | `6.8 GB` of 8 GB swap in use | `Memory pressure: normal.` | line, with a dotted line at 6 GB |
| Crashes | `8` reports in 30 days | `Newest: swiftpm-testing-helper, 23 Dec.` | bars per week |

The unit follows the value in `text.secondary`: `of design capacity`, `self-test`, `thermal state`, `of 8 GB swap in use`, `reports in 30 days`.

**Under each trend**, three labels in `type.axis`: at the left, the month in which the trend begins, `Dec 2025`; in the middle, what the marks mean; at the right, `now`.

| Row | Label in the middle |
|---|---|
| Battery | `line at 80%` |
| SSD | `self-test, weekly` |
| Heat | `hours above normal` |
| Memory | `line at 6 GB` |
| Crashes | `per week` |

On the first day there is no label for the beginning, and the label in the middle stands at the left. In the first weeks it stays at the left, and the first day, `20 Dec`, stands under the start of the short line. Crash reports go back 30 days from the first day, so their trend begins there, with `26 Nov` under its first bar. `component-charts` shows a trend at the three ages.

If a whole value cannot be read, the row stays, the value reads `not available` in `type.value`, regular, `text.secondary`, and there is no unit, no line of words, no state and no trend.

A value at *warn*, for example the battery: `78%`, `251 of 1000 cycles. Condition: Service recommended.`, the *warn* mark and word, and the panel's edge in `panel.edge.warn`. Frame for both: `health-warn-and-not-available`.

First day, one line above the rows: `Trends start today, with one reading each. Crash reports go back 30 days.` It goes away after 7 days.

## 6. Notifications

Standard macOS notifications, without a sound and without buttons.

**Sustained overload.** Sent when the load has stayed above 130 for 5 minutes. Not sent again for the same peak, and at most once per hour.

> **Overloaded for 5 minutes**
> Load 189 on 10 cores. Heaviest: swiftpm-testing-helper, 112% CPU.

Click: opens the window on Load, with this peak selected.

**Health warning.** Sent when a health value moves to *warn*. Once per value, until it has been *ok* or *watch* again. Click: opens the window on Health.

| Value | Title | Text |
|---|---|---|
| Battery | **Battery: service recommended** | Maximum capacity 78% of the design, after 251 cycles. |
| SSD, self-test | **SSD: self-test failing** | The self-test no longer reads Verified. |
| SSD, wear | **SSD: wear 100%** | The drive has reached its rated wear. |
| Heat | **Heat: critical** | macOS is slowing this Mac down. |
| Memory | **Memory: pressure critical** | Swap in use 7.9 GB of 8 GB. |
| Crashes | **Crashes: 25 in 30 days** | Newest: swiftpm-testing-helper, today 14:02. |

Ask for permission to send notifications at the first moment one would be sent, not at first start.

## 7. Settings

A sheet over the window, 420 wide, on `ground.popover`, with the title `Settings`. Its rows are 38 high, with a hairline in `line.hair` between the rows of a group. `Start at login` and `Appearance` are the first group, without a heading; `Appearance` has the system's segmented control at its right, with `Auto`, `Light` and `Dark` (section 10, Controls). Then the heading `Notifications`, in `type.caption` and `text.secondary`, with its two switches; then the heading `Folders that hold my code projects` with its list, each folder as a path with a minus button, and `Add folder`. The small drawing stands at the bottom left, in line with `Done` (section 15). macOS draws the sheet's outline and shadow.

| Setting | Default |
|---|---|
| Start at login | on |
| Appearance | `Auto`: the app follows macOS from light to dark. `Light` and `Dark` hold that appearance whatever macOS is set to |
| Sustained overload | on |
| Health warning | on |
| Folders that hold my code projects | empty; `Add folder` opens the folder chooser; the minus removes a folder from this list only |

With no folders set, the list is empty and only `Add folder` stands under the heading. Frame: `settings-off-and-empty`, which also shows both notifications off.

A change that cannot be saved is not made (plan 12, D15): the switch or the choice is as the settings file holds it, what it does elsewhere is as before, and under its row stands `Could not be saved.`, in the style of `Turned off in System Settings`, until the next change that is kept. That of the folders stands under `Add folder`. Where both lines belong to one row, this one is the upper.

Changes apply at once. `Done`, Return or Escape closes the sheet. `Done` is the prominent button, and the switches are the system's (section 10, Controls). If macOS has notifications turned off for Lantern, both switches are disabled, with `Turned off in System Settings` below them.

A choice of the appearance shows at once in the window, the popover and the sheet, and holds after a restart. The menu bar icon is left to macOS in every choice: it is a template image, and macOS colours it for the bar. *Increase contrast* holds in all three choices (section 9). The keyboard reaches the control between `Start at login` and the first switch of the notifications; there Left and Right choose.

If macOS keeps Lantern out of the login items, `Start at login` is off and disabled, with the same line below it; under that line stand 6 pt and then the hairline over `Appearance`. In a window that has not the room for all folders, the list scrolls and `Done` stays in sight. Frame: `settings-refused`, which shows both refusals and eight folders under a window of 520, drawn 536 high so that the sheet is seen whole.

## 8. Reading schedule

| Value | On power | On battery |
|---|---|---|
| Load and processes | every 5 s with the popover or window open, else every 60 s | every 5 min |
| Services | every 60 s | every 5 min |
| Health | every hour | every 6 hours |
| Disk scan | once a day | not run; `Rescan` still works |

The minute record in 5.1 becomes a 5-minute record on battery. The chart draws those minutes with the last value read.

**No data.** This is the one rule for "no data"; sections 3, 4, 5 and 10 use it. The app has no data before its first reading of the load. After that it has no data when three readings of the load in a row were missed, on the schedule in force:

| Schedule in force | No data after |
|---|---|
| every 5 s | 15 s |
| every 60 s | 3 min |
| every 5 min, on battery | 15 min |

The next reading that succeeds ends it. On battery the lantern is therefore dim and never out between two readings.

## 9. Tokens

### Colour

Dark is the home appearance. Build and test dark first, and light in full.

| Token | Dark | Light | Used for | Lowest contrast, dark / light |
|---|---|---|---|---|
| `ground.sky.top` | `#121B2E` | `#F6F8FC` | Window ground, top of the gradient |  |
| `ground.sky.bottom` | `#1B2740` | `#E9EEF5` | Window ground, bottom of the gradient |  |
| `ground.sidebar` | `#0E1626` | `#DFE5EF` | Sidebar |  |
| `ground.popover.top` | `#1D2945` | `#F4F7FB` | Popover and settings sheet, top of the gradient |  |
| `ground.popover.bottom` | `#172138` | `#E8EDF5` | Popover and settings sheet, bottom |  |
| `panel` | `#222E4B` | `#FFFFFF` | Panel in the window: health values, disk bar, opened detail |  |
| `panel.edge` | `#33415C` | `#CBD4E3` | Hairline round a panel in the window |  |
| `panel.popover` | `#2A3859` | `#FFFFFF` | A row of the popover |  |
| `panel.popover.edge` | `#3A4869` | `#C2CBDB` | Hairline round a row of the popover |  |
| `panel.hover` | `#2F3D5F` | `#EAF0F9` | A row of the popover under the pointer |  |
| `panel.pressed` | `#253250` | `#DCE4F1` | A row of the popover while pressed |  |
| `panel.edge.watch` | `#8C7656` | `#BEA580` | Round a panel whose value is at watch |  |
| `panel.edge.warn` | `#8C5C64` | `#CD9690` | Round a panel whose value is at warn |  |
| `glow.outer` | `#27334E` | `#FAFBFD` | Outer disc behind the lit lantern, in the popover |  |
| `glow.inner` | `#35415A` | `#FFFFFF` | Inner disc behind the lit lantern |  |
| `chart.now` | `#35415A` | `#DAE4F4` | Disc behind the now mark of a chart |  |
| `surface.raised` | `#2E3C5E` | `#FFFFFF` | Selected segment, push button |  |
| `surface.track` | `#101929` | `#D3DAE6` | Segment track, disk parts, progress track |  |
| `fill.hover` | `#202B46` | `#E2E8F1` | Row or sidebar item under the pointer |  |
| `fill.pressed` | `#283554` | `#D6DDE9` | Row or sidebar item while pressed |  |
| `fill.selected` | `#283A62` | `#D2DDF3` | Selected view, selected moment, opened row |  |
| `line.hair` | `#2B3754` | `#D0D8E5` | Between rows and regions |  |
| `line.scale` | `#6F7D99` | `#6F7C98` | Chart baseline, the line of the overload, bar outline | 3.2 / 3.3 |
| `line.control` | `#3D4B6B` | `#BCC6D7` | Push button border |  |
| `text.primary` | `#E8EDF5` | `#1B2740` | Names and figures; the now mark | 9.1 / 10.9 |
| `text.secondary` | `#A6B2C7` | `#4A5773` | Labels, units, paths, ok | 5.0 / 5.3 |
| `accent` | `#A9C4F7` | `#25448F` | Selection, links, focus ring, progress line | 6.1 / 6.7 |
| `control.fill` | `#4370D4` | `#25448F` | A switch that is on, the prominent button | 3.1 / 7.8 |
| `control.on` | `#FFFFFF` | `#FFFFFF` | Knob of a switch, label of the prominent button | 4.7 / 9.1 |
| `chart.ink` | `#8D9BB0` | `#6B7893` | Bars and lines | 3.8 / 3.5 |
| `chart.soft` | `#4B5875` | `#A9B3C6` | Bars outside the selection; everything else |  |
| `state.watch` | `#F6BE62` | `#7D4B00` | watch, overloaded, failing | 6.4 / 5.3 |
| `state.warn` | `#F58B7C` | `#9B2C22` | warn, crash-looping | 4.5 / 5.5 |
| `lantern.glass` | `#F6BE62` | `#F6BE62` | Glass of the lantern sign, lit |  |
| `lantern.glass.dim` | `#786851` | `#B19569` | Glass of the lantern sign, dim |  |
| `lantern.flame` | `#FFF3D6` | `#FFF3D6` | Flame, when lit |  |
| `lantern.iron` | `#A6B2C7` | `#1B2740` | Frame of the lantern sign | 6.7 / 12.7 |
| `drawing.line` | `#828FA5` | `#78849D` | The small line drawing |  |

Contrast is the lowest value against every ground, fill and panel the colour stands on, the row of the popover at rest, under the pointer and pressed included; `control.on` is against `control.fill`, and `control.fill` is against `ground.popover`. Text needs 4.5:1; chart marks, outlines and the fill of a control need 3:1. `chart.soft` is below 3:1 on purpose: it only marks what is not selected, and the figure for *everything else* is written beside the bar.

**Gradients.** There are two, both from top to bottom: `ground.sky` runs from `ground.sky.top` to `ground.sky.bottom` over the content area of the window; `ground.popover` runs from `ground.popover.top` to `ground.popover.bottom` over the popover and the settings sheet. It is the blue of the window, a little lighter in dark, so that the popover, the sheet and the window look like one place and the sheet can still be told from the window under it. No other gradient exists in the app.

**In the build.** The grounds are own colours, not system materials: hide the system background of the sidebar list and of the popover window, and draw the ground behind them. The controls stay the system's: push button, prominent button, switch and segmented control (section 10, Controls). Their tint is `control.fill`, not `accent`: in dark, `accent` is too light for the white knob and label that macOS draws. The surface and control tokens describe how the controls look in the frames. With *Increase contrast* on, `line.hair`, `panel.edge` and `panel.popover.edge` take the value of `line.scale`.

### Type

SF Pro with tabular figures (`.monospacedDigit()`); SF Mono for paths.

| Token | Size / line | Weight | Used for |
|---|---|---|---|
| `type.figure` | 40 / 44 | medium | the one large number of a view: Load and Disk only |
| `type.value` | 17 / 20 | medium | health values |
| `type.title` | 15 / 20 | semibold | view name, sheet title |
| `type.line` | 13 / 18 | semibold | the line of words in the popover |
| `type.body` | 13 / 18 | regular | sidebar, popover, headings in semibold |
| `type.row` | 12 / 16 | regular; names medium | list rows, buttons |
| `type.caption` | 11 / 16 | regular; headers medium | column headers, read time |
| `type.axis` | 10 / 12 | regular | chart axes |
| `type.path` | 11 / 16 | regular, SF Mono | paths |

### Spacing and dimensions, pt

`space.1` 2, `space.2` 4, `space.3` 6, `space.4` 8, `space.5` 10, `space.6` 12, `space.7` 16, `space.8` 20.

| Token | Value |
|---|---|
| `row.height` | 28; 32 with a day chart |
| `sidebar.width` | 156 |
| `sidebar.item` | 28 high |
| `header.height` | 48 |
| `content.padding` | 20 at the sides, 14 below |
| `popover.width` | 320, padding 8 |
| `popover.line` | 38 |
| `popover.row` | 36; Load 44; 4 between the panels |
| `radius.item` | 7 |
| `radius.control` | 6 |
| `radius.panel` | 10 |
| `radius.popover` | 14, for the popover and the sheet (the window's own radius is the system's) |
| `panel.padding` | 10 to 12 |
| `panel.gap` | 4 in the popover, 6 in Health |
| `health.columns` | 76, flexible, 196; 12 between them |
| `focus.ring` | 2 wide, `accent`, 2 outside; inside the edge on a row |

## 10. Components

### Row

| State | Look |
|---|---|
| rest | no fill, `line.hair` below |
| hover | `fill.hover`; controls appear at the right |
| pressed | `fill.pressed` |
| selected or opened | `fill.selected`. An opened service shows its detail on a panel |
| focused | focus ring inside the row's edge; controls appear |
| disabled | text in `text.secondary`: a place that waits for the scan |

**Room for a later version:** the slot of 116 × 20 at the right of a row and the line of 16 pt under the name are named in the tokens for a later version, and no row of this version keeps them. Where a row has a control (*Show in Finder*, *Copy path*, *Open System Settings*), it stands in the last column.

### Panel

A rounded rectangle with radius 10 and a hairline edge. There are two kinds:

| Kind | Fill | Edge | Holds |
|---|---|---|---|
| a panel in the window | `panel` | `panel.edge` | the five health values, the disk bar with its key, the detail of an opened row |
| a row of the popover | `panel.popover` | `panel.popover.edge` | one row; it is a button |

A panel never holds a list.

| State | Look |
|---|---|
| rest | the fill and the edge of its kind |
| its value is at *watch* | edge `panel.edge.watch`, in both kinds |
| its value is at *warn* | edge `panel.edge.warn`, in both kinds |
| hover, a row of the popover only | fill `panel.hover` |
| pressed, a row of the popover only | fill `panel.pressed`, which is darker than the fill at rest |
| focused, a row of the popover only | the focus ring |

Only a row of the popover is a button. The panels in the window do not react to the pointer. The coloured edge is colour as state: the mark and the word always stand inside the panel as well.

**Why a row of the popover has its own fill.** The popover's ground is the blue of the window. On it, `panel` stands out by only 1.1 : 1. In dark, `panel.popover` is lighter and stands out by 1.24 : 1 at the top of the popover and 1.38 : 1 at the bottom. It cannot be lighter: `state.warn` must keep 4.5 : 1 on the row under the pointer, and it has 4.5 : 1 there. In light the fill is white, and the edge carries the row instead. The amber and red edges differ from the plain one in colour, not only in lightness.

### Lantern sign

A glyph that tells how fresh the figures are. Three looks:

| Look | When | Accessibility label |
|---|---|---|
| lit | the figures are fresh: read on schedule, on power | `Readings are fresh` |
| dim | the figures are older: the Mac is on battery (section 8) | `Readings are older` |
| out | there is no data (section 8) | `No reading yet` |

It stands in two places: before the line of words in the popover, at 18 pt with its glow; and first in the group at the right of the window header, at 16 pt without glow. It has the same look in both places at any moment. Frames: `popover-on-battery` and `load-on-battery` for dim, `popover-no-data` and `load-no-data` for out. It is a custom symbol in two colours (section 13). It is never a text colour and it is not a state: it gets no state mark, and it does not count in the line of words.

**Glow**, in the popover only: two flat discs behind the glyph, centred on its glass. On the 18 pt grid the centre is 9, 9.5; `glow.outer` has radius 19 and `glow.inner` has radius 12.5. Lit shows both. Dim shows only the inner disc, in `glow.outer`. Out shows none. The popover clips the discs at its edge. Nothing else in the app glows.

When the look changes, the glass, the flame and the glow change over 1.2 s, ease in and out (Motion, below).

### Motion

The app moves three things itself, and nothing else:

| What moves | How | With *Reduce motion* on |
|---|---|---|
| the lantern's light | when the look of the lantern sign changes, its glass, flame and glow change over 1.2 s, ease in and out | the change is at once |
| the scan symbol | it turns once in 1.6 s, at an even speed, while its place is being read | it stands still |
| the progress line of the scan | it grows as places are read, over 0.3 s for each step | it moves in steps, without a transition |

A chart is drawn again at each reading, without a transition. macOS moves its own things as it always does: the popover opens, the sheet comes down, a switch slides, a list scrolls. The app adds no motion to them and takes none away.

### Controls

All controls are the system's. The build draws none of them by hand.

| Control | Is | In the frames |
|---|---|---|
| push button: `Rescan`, `Clear`, `Add folder`, `Show in Finder`, `Copy path`, `Open System Settings`, `Settings` | the system's push button, with a symbol where the frame shows one | `surface.raised` with the border `line.control` |
| prominent button: `Done` | the system's push button in its prominent style (`.borderedProminent`), tinted with `control.fill` | filled with `control.fill`, label in `control.on` |
| switch | the system's switch, tinted with `control.fill` | on: `control.fill`; off: `line.scale`; the knob is `control.on` in both |
| list switch, period switch, sort switch, the appearance in the settings | the system's segmented control. SwiftUI gives no way to colour it on macOS (section 14, tests) | track `surface.track`, the chosen part `surface.raised` |
| `Show 23 more`, `Open Lantern` | a borderless button, text in `accent` | text in `accent` |
| symbol button: settings, `‹`, `›`, minus, the two symbols in a row | a borderless button with one symbol, 24 × 24 | the symbol in `text.secondary`; in a row under the pointer, `text.primary` |

A white label on `control.fill` reaches 4.7 : 1 in dark and 9.1 : 1 in light. The sizes of the controls are the system's; the frames only come close to them.

What the build draws itself: the panel, the row of the popover (a button on a panel, with the states given under Panel), the lantern sign, the menu bar icon, the charts, the disk bar, the state mark, the sidebar item with its mark, and the pill of a selected peak (section 5.1).

### Symbols

The frames draw the symbols by hand. Use these SF Symbols:

| Where | SF Symbol |
|---|---|
| sidebar: Load, Hogs, Disk, Health, Settings | `chart.bar`, `list.bullet`, `internaldrive`, `waveform.path.ecg`, `gearshape` |
| state marks | `exclamationmark.circle`, `exclamationmark.triangle.fill`; `lock` for *not allowed* |
| `Rescan` | `arrow.clockwise` |
| scan: read, being read, not read yet | `checkmark`, `arrow.triangle.2.circlepath` (the scan symbol), `circlebadge.fill` |
| `Show in Finder`, `Copy path` | `folder`, `doc.on.doc` |
| `Add folder`, remove a folder | `plus`, `minus` |
| previous and next peak | `chevron.left`, `chevron.right` |
| a group or a row, opened and folded | `chevron.down`, `chevron.right` |
| settings button in the popover | `gearshape` |
| on battery, in the footer of the popover | `battery.50percent` |

### State mark

12 pt. *watch*: a ring with an exclamation mark, `exclamationmark.circle`. *warn*: a filled triangle with an exclamation mark, `exclamationmark.triangle.fill`. *ok*: the word, no mark. *not allowed*: `lock`. The word stands beside the mark everywhere except in the sidebar, where the accessibility label carries it: `Health, watch`, and in the line of a chosen peak that has no room for the word, where the mark is called by it. Beside its word, VoiceOver says the word alone.

### View switch

Sidebar item: rest, hover, pressed, selected (`fill.selected`, text and symbol in `accent`, semibold), focused, disabled at 45%. Symbols: see Symbols, above.

### Charts, one family

Common to all: `chart.ink`, a `line.scale` baseline, no grid, no fill, no animation except the redraw at each reading. The one exception is the hour chart in the popover: its baseline and its line of the overload are `chart.ink`, because `line.scale` does not reach 3 : 1 on a row of the popover. **Now is lit:** the last bar, tick or dot of a chart is `text.primary`, with a flat disc in `chart.now` behind its top: radius 7 in the 24-hour chart, 5 in the hour chart, 6.5 in a trend. The day chart of a row has the last bar in `text.primary` and no disc. The axis label `now` is `text.primary`, semibold. A bar takes two thirds of its pitch. Where load is drawn, the line of the overload stands at its limit, 13 × cores, and the part of a bar above it takes `state.watch`. The line, and in the 24-hour chart the load of the limit at its right, written as any load (`130` on 10 cores), are drawn only when the highest bar is at the limit or above: a chart of a day below it has no line and no amber. With a bar at the limit the line is at the top of the plot.

| Chart | Size | Marks | Scale |
|---|---|---|---|
| Hour, in the popover | 84 × 28 | 30 bars of 2 min | 0 to 20, twice the cores, 1.25 pt per unit. Above 20, the scale grows to the highest bar |
| 24 hours | 564 × 146, plot 518 × 108 | 144 bars of 10 min, bar 2.4, pitch 3.6 | 0 to 20, twice the cores, 5.4 pt per unit. Above 20, the scale grows to the highest bar |
| Day, in a row | 72 × 16 | 24 bars of 1 h, pitch 3; with *7 days*, 21 bars of 8 h | the row's own busiest bar |
| Trend | 196 × 52 | line, bars or ticks, one per week | fixed per value; time is always 12 months |

A bar shows the highest reading in its span.

**A short trend.** The time scale is always 12 months, so history grows in from the right.

- One point: a dot at the right edge, and `now`.
- A week: a short line, one point per day, spread over the last 57 pt so that it can be read; the axis names its first day.
- From 8 weeks: weekly points at true scale, up to a full year.

The last reading is always a dot in `text.primary`.

### Disk bar

The key and the bar sit on one panel with padding 11, 12, 12; inside it the bar is 538 wide. Upper bar 18 high, lower bar 24 high, 2 pt gaps, radius 4. Known places `chart.ink`, everything else `chart.soft`, free space empty with the outline `line.scale`. Lower parts `surface.track`; pointer over a part: `fill.selected` with `accent` text. While scanning, the names of places not read yet are in `text.secondary`.

## 11. Every text for an empty or missing thing

| Where | Text |
|---|---|
| Popover, Load, first 10 minutes | `no history yet` |
| Popover, with no data | `reading` in each row, and the line `No reading yet.` |
| Window, with no data | `No reading yet` in the header of Load and Health; `reading` in place of the load |
| Popover and window, another Lantern has the record | `Another Lantern is using the record.` as the popover's line and in the header of Load and Health; each value `reading` |
| Popover and window, the record of a newer Lantern | `The record is from a newer Lantern.`, in the same places |
| Popover and window, the record cannot be opened | `Lantern cannot open its record.`, in the same places |
| Popover, the last minute was not written | the line `The last minute was not recorded.` |
| Load chart, first day | `History starts today at 13:44.` |
| Load, a moment before the history began | `No record for this time.` |
| Load, a moment while the Mac slept | `The Mac was asleep.` |
| Hogs, processes, first day | `CPU time since 13:44` |
| Hogs, services, all well | `568 services, none failing` |
| Hogs, *Mine* with no services | `Mine 0`, folded |
| Disk, before the first scan | `Not scanned yet` and `Rescan`; the key reads `Used` and `Free` |
| Disk, the first scan | no size and no age for a place that is not read yet |
| Disk, an empty place | `0 GB`, `empty` |
| Disk, a place that does not exist | `not found` |
| Disk, not allowed | `not allowed`, and the line in 5.3 |
| Disk, a folder that was not read to its end | `not read`, and `Lantern could not read this folder to its end.` |
| Disk, no code folders | `No code folders are set.` |
| Disk, no dependency folders | `No dependency folders found.` |
| Health, first day | `Trends start today, with one reading each. Crash reports go back 30 days.` |
| Health, no crash reports | `0 reports in 30 days`, `None on disk.` |
| Any value the Mac does not give | `not available` |
| Settings, no code folders | no text: only `Add folder` under the heading |
| Settings, a change that cannot be saved | `Could not be saved.` under its row |

## 12. Accessibility

- Everything can be reached and used from the keyboard. Tab goes through sidebar, header, content.
- The scroll keys follow one rule. In a list where the arrows go from row to row, Services and the two lists of Disk, Up and Down move the row, and Page Up and Page Down scroll by what is seen and leave the row; the next arrow brings its row back into sight. Elsewhere, in Processes, Health and Load, Up, Down, Page Up and Page Down scroll, at every stop of the view under the header that does not use the key itself.
- A switch and a segmented control that the keyboard stops at are one element each for VoiceOver, with the label of the row or of the switch, what shows as its value, and its action: a press of a switch, whose value is `on` or `off`, and a step forwards or back of a segmented control, whose value is the name of the choice, as Right and Left. With the keyboard at the control, VoiceOver is at that element. A switch that macOS has turned off is read as dimmed.
- A tooltip has the whole text where it may be cut, whether it is cut or not: on the name of a process, in Hogs and in Load; on the label of a service, and on the `Runs` and `Defined in` of an opened one; and on a folder of the settings, with its full path. A project's has its full path. A part of the disk bar that is too narrow for its name has it there, with the size (section 5.3).
- VoiceOver is told what happens with no element that has it, once each time: `Path copied`; `Scan finished`, for a scan that `Rescan` started, while the window is open; `<the row's label> was not changed`, when a press leaves a switch of the settings as it was; and `<the row's label>: Turned off in System Settings`, when a press ends with that line under the switch.
- A chart is read as one sentence, for example: `Load, last 24 hours. Two peaks: 142 at 21:08, 189 at 10:41.` The arrow keys then read each bar.
- With *Reduce motion* on, the lantern's light changes at once, the scan symbol stands still and the progress line moves in steps (section 10, Motion).
- State is always given by a word or a mark as well as a colour.
- A symbol button has a label: `Settings`, `Previous peak`, `Next peak`, `Show in Finder`, `Copy path`, `Remove ~/Code`. A switch has the label of its row. The switches of the views have the labels `List`, `Period` and `Sort by`, and that of the settings sheet `Appearance`; the sidebar is `Views`.
- The small charts have labels: `Load, last hour` in the popover, `CPU use by hour` or `CPU use by 8 hours` in a row of Hogs, `Peak, load 189` on the number of a peak. The disk bar reads `Disk: 374 GB used, of which known places 70 GB; 86 GB free`; before the first scan, `Disk: 374 GB used; 86 GB free`.
- The lantern sign has an accessibility label for each look (section 10). When the popover opens, the line of words is read first.
- Every text colour reaches 4.5:1 on every ground, fill and panel, in both appearances (section 9).

## 13. Icon drawings

Each drawing is a file in `icons/`. The source of each is also given here, because the files carry a long block of Content Credentials metadata.

### Menu bar icon

Grid 18 × 18 pt, origin at the top left. A lantern: a small flame when calm, a full glass when busy, light past the glass when overloaded, dashes when there is no data. Files: `menubar-calm.svg`, `-busy`, `-overloaded`, `-no-data`, and each with the mark as `-marked`. Use them as template images. Coordinates: `html/drawing-menu-bar-icon.html`, and `screenshots/drawing-menu-bar-icon.png`.

The mark on any look: the area `x 11.5, y 0, 6.5 × 6.5` is cut out of the drawing, then a dot is added at `15.25, 2.75` with radius 2.25.

**`icons/menubar-calm.svg`**

```svg
<svg xmlns="http://www.w3.org/2000/svg" width="18" height="18" viewBox="0 0 18 18" fill="#000">
<path d="M6.2 3.6a2.8 2.8 0 0 1 5.6 0" fill="none" stroke="#000" stroke-width="1.25" stroke-linecap="round"/>
<rect x="4" y="3.5" width="10" height="1.75" rx="0.6"/>
<rect x="4" y="14.25" width="10" height="2" rx="0.6"/>
<path d="M5.4 5.25V14.25M12.6 5.25V14.25" fill="none" stroke="#000" stroke-width="1.25" stroke-linecap="round"/>
<path d="M9 8.6c1.1 1.35 1.5 2.2 1.5 3a1.5 1.5 0 0 1-3 0c0-.8.4-1.65 1.5-3z"/>
</svg>
```

**`icons/menubar-busy.svg`**

```svg
<svg xmlns="http://www.w3.org/2000/svg" width="18" height="18" viewBox="0 0 18 18" fill="#000">
<path d="M6.2 3.6a2.8 2.8 0 0 1 5.6 0" fill="none" stroke="#000" stroke-width="1.25" stroke-linecap="round"/>
<rect x="4" y="3.5" width="10" height="1.75" rx="0.6"/>
<rect x="4" y="14.25" width="10" height="2" rx="0.6"/>
<rect x="4.775" y="5.25" width="8.45" height="9" rx="0"/>
</svg>
```

**`icons/menubar-overloaded.svg`**

```svg
<svg xmlns="http://www.w3.org/2000/svg" width="18" height="18" viewBox="0 0 18 18" fill="#000">
<path d="M6.2 3.6a2.8 2.8 0 0 1 5.6 0" fill="none" stroke="#000" stroke-width="1.25" stroke-linecap="round"/>
<rect x="4" y="3.5" width="10" height="1.75" rx="0.6"/>
<rect x="4" y="14.25" width="10" height="2" rx="0.6"/>
<rect x="4.775" y="5.25" width="8.45" height="9" rx="0"/>
<path d="M1 7.2l2.2 1M.8 10.4h2.4M1 13.6l2.2-1M17 7.2l-2.2 1M17.2 10.4h-2.4M17 13.6l-2.2-1" fill="none" stroke="#000" stroke-width="1.25" stroke-linecap="round"/>
</svg>
```

**`icons/menubar-no-data.svg`**

```svg
<svg xmlns="http://www.w3.org/2000/svg" width="18" height="18" viewBox="0 0 18 18" fill="#000">
<path d="M5.4 6.4V13.6M12.6 6.4V13.6" fill="none" stroke="#000" stroke-width="1.25" stroke-linecap="round" stroke-dasharray="1.6 2"/>
<rect x="4" y="3.5" width="2.4" height="1.5" rx="0.6"/>
<rect x="7.8" y="3.5" width="2.4" height="1.5" rx="0.6"/>
<rect x="11.6" y="3.5" width="2.4" height="1.5" rx="0.6"/>
<rect x="4" y="14.5" width="2.4" height="1.5" rx="0.6"/>
<rect x="7.8" y="14.5" width="2.4" height="1.5" rx="0.6"/>
<rect x="11.6" y="14.5" width="2.4" height="1.5" rx="0.6"/>
</svg>
```

**`icons/menubar-calm-marked.svg`**

```svg
<svg xmlns="http://www.w3.org/2000/svg" width="18" height="18" viewBox="0 0 18 18" fill="#000">
<defs><mask id="qlmcalm" maskUnits="userSpaceOnUse" x="0" y="0" width="18" height="18">
<rect width="18" height="18" fill="#fff"/>
<rect x="11.5" width="6.5" height="6.5" fill="#000"/></mask></defs>
<g mask="url(#qlmcalm)">
<path d="M6.2 3.6a2.8 2.8 0 0 1 5.6 0" fill="none" stroke="#000" stroke-width="1.25" stroke-linecap="round"/>
<rect x="4" y="3.5" width="10" height="1.75" rx="0.6"/>
<rect x="4" y="14.25" width="10" height="2" rx="0.6"/>
<path d="M5.4 5.25V14.25M12.6 5.25V14.25" fill="none" stroke="#000" stroke-width="1.25" stroke-linecap="round"/>
<path d="M9 8.6c1.1 1.35 1.5 2.2 1.5 3a1.5 1.5 0 0 1-3 0c0-.8.4-1.65 1.5-3z"/>
</g>
<circle cx="15.25" cy="2.75" r="2.25"/>
</svg>
```

### Lantern sign

Grid 18 × 18 pt. Drawn at 18 pt in the popover and at 16 pt in the window. Files: `lantern-sign-lit`, `-dim` and `-out`, each as `.dark.svg` and `.light.svg`; `lantern-sign-lit-glow.dark.svg` shows the glow on a 40 pt square. Coordinates: `html/drawing-lantern-sign.html`, and `screenshots/drawing-lantern-sign.png`.

Build it as one custom symbol with two layers, coloured from the tokens: the frame in `lantern.iron`; the glass in `lantern.glass` when lit, `lantern.glass.dim` when dim, empty when out; the flame in `lantern.flame`, when lit only.

**`icons/lantern-sign-lit.dark.svg`**

```svg
<svg xmlns="http://www.w3.org/2000/svg" width="18" height="18" viewBox="0 0 18 18">
<path d="M6.3 4.4a2.7 2.7 0 0 1 5.4 0" fill="none" stroke="#A6B2C7" stroke-width="1.2"/>
<rect x="5.6" y="5.6" width="6.8" height="7.8" fill="#F6BE62"/>
<path d="M9 7.3c1.25 1.55 1.65 2.5 1.65 3.4a1.65 1.65 0 0 1-3.3 0c0-.9.4-1.85 1.65-3.4z" fill="#FFF3D6"/>
<path d="M5.6 5.6V13.4M12.4 5.6V13.4" stroke="#A6B2C7" stroke-width="1.1"/>
<rect x="4.6" y="4.1" width="8.8" height="1.8" rx=".7" fill="#A6B2C7"/>
<rect x="4" y="13.1" width="10" height="2" rx=".7" fill="#A6B2C7"/>
</svg>
```

**`icons/lantern-sign-dim.dark.svg`**

```svg
<svg xmlns="http://www.w3.org/2000/svg" width="18" height="18" viewBox="0 0 18 18">
<path d="M6.3 4.4a2.7 2.7 0 0 1 5.4 0" fill="none" stroke="#A6B2C7" stroke-width="1.2"/>
<rect x="5.6" y="5.6" width="6.8" height="7.8" fill="#786851"/>
<path d="M5.6 5.6V13.4M12.4 5.6V13.4" stroke="#A6B2C7" stroke-width="1.1"/>
<rect x="4.6" y="4.1" width="8.8" height="1.8" rx=".7" fill="#A6B2C7"/>
<rect x="4" y="13.1" width="10" height="2" rx=".7" fill="#A6B2C7"/>
</svg>
```

**`icons/lantern-sign-out.dark.svg`**

```svg
<svg xmlns="http://www.w3.org/2000/svg" width="18" height="18" viewBox="0 0 18 18">
<path d="M6.3 4.4a2.7 2.7 0 0 1 5.4 0" fill="none" stroke="#A6B2C7" stroke-width="1.2"/>
<rect x="5.6" y="5.6" width="6.8" height="7.8" fill="none"/>
<path d="M5.6 5.6V13.4M12.4 5.6V13.4" stroke="#A6B2C7" stroke-width="1.1"/>
<rect x="4.6" y="4.1" width="8.8" height="1.8" rx=".7" fill="#A6B2C7"/>
<rect x="4" y="13.1" width="10" height="2" rx=".7" fill="#A6B2C7"/>
</svg>
```

### The drawing

The lantern of the lantern sign, alone, as a line drawing: 26 × 34 pt, one line of 1.2 pt in `drawing.line`, with round ends and joins. It is the sign at 2.4 times its size, with its cap and its foot as outlines. It has no fill and no amber; its flame is an outline. Files: `drawing-lantern.svg`, and `drawing-lantern-ground.svg`, 64 × 36 pt, with a ground line under it and the lantern 14 pt from the left. Section 15 says where each stands.

**`icons/drawing-lantern.svg`**

```svg
<svg xmlns="http://www.w3.org/2000/svg" width="26" height="34" viewBox="0 0 26 34">
<g fill="none" stroke="#828FA5" stroke-width="1.2" stroke-linecap="round" stroke-linejoin="round">
<path d="M6.52 7.72a6.48 6.48 0 0 1 12.96 0"/>
<rect x="2.44" y="7" width="21.12" height="4.32" rx="1.68"/>
<path d="M4.84 11.32V28.6M21.16 11.32V28.6"/>
<path d="M9 7.3c1.25 1.55 1.65 2.5 1.65 3.4a1.65 1.65 0 0 1-3.3 0c0-.9.4-1.85 1.65-3.4z" transform="translate(-8.6 -2.84) scale(2.4)" stroke-width="0.5"/>
<rect x="1" y="28.6" width="24" height="4.8" rx="1.68"/>
</g>
</svg>
```

**`icons/drawing-lantern-ground.svg`**

```svg
<svg xmlns="http://www.w3.org/2000/svg" width="64" height="36" viewBox="0 0 64 36">
<g fill="none" stroke="#828FA5" stroke-width="1.2" stroke-linecap="round" stroke-linejoin="round">
<path d="M20.52 7.72a6.48 6.48 0 0 1 12.96 0"/>
<rect x="16.44" y="7" width="21.12" height="4.32" rx="1.68"/>
<path d="M18.84 11.32V28.6M35.16 11.32V28.6"/>
<path d="M9 7.3c1.25 1.55 1.65 2.5 1.65 3.4a1.65 1.65 0 0 1-3.3 0c0-.9.4-1.85 1.65-3.4z" transform="translate(5.4 -2.84) scale(2.4)" stroke-width="0.5"/>
<rect x="15" y="28.6" width="24" height="4.8" rx="1.68"/>
<path d="M1 34.4C17 33.5 42 34.9 63 34"/>
</g>
</svg>
```

### App icon

The source of the look. Grid 1024 × 1024, flat fills, no gradients. Files: `icons/app-icon.svg` and `icons/app-icon-1024.png`. Layers and coordinates: `html/drawing-app-icon.html`, and `screenshots/drawing-app-icon.png`.

A lit lantern stands in the snow at night. For Icon Composer, use the groups of the file as layers: sky and glow; barn; snow and tracks; lantern.

**A second version, to choose from.** The lantern alone, in the snow at night, with its glow and its light on the snow: `icons/app-icon-alone.svg` and `icons/app-icon-alone-1024.png`. Its layers: sky and glow; snow and the light on it; lantern. The lantern is the one of the first version, 1.34 times its size, centred. `html/app-icon-versions.html` and `screenshots/app-icon-versions.png` show both versions at 256, 128, 64, 32 and 16 pt, on a dark and on a light ground. Until the owner chooses, the app icon is the first version, and nothing else in the design depends on the choice.

**`icons/app-icon.svg`**

```svg
<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024">
<defs><clipPath id="capp">
<rect x="100" y="100" width="824" height="824" rx="185"/></clipPath></defs>
<g clip-path="url(#capp)">
<rect x="100" y="100" width="824" height="824" fill="#1B2740"/>
<circle cx="318" cy="600" r="250" fill="#24324F"/>
<circle cx="318" cy="600" r="165" fill="#33415C"/>
<path d="M560 700V470L700 340 840 470V700z" fill="#6B2B25"/>
<path d="M660 700V560h80V700z" fill="#451A17"/>
<path d="M530 492 700 334 870 492" fill="none" stroke="#DCE4EE" stroke-width="34" stroke-linejoin="round" stroke-linecap="round"/>
<path d="M100 716C300 672 470 690 640 690S860 672 924 664V924H100z" fill="#DCE4EE"/>
<ellipse cx="318" cy="752" rx="190" ry="40" fill="#F3E6C8"/>
<g fill="#8D9BB0">
<ellipse cx="548" cy="742" rx="15" ry="9" transform="rotate(-24 548 742)"/>
<ellipse cx="520" cy="770" rx="15" ry="9" transform="rotate(-24 520 770)"/>
<ellipse cx="476" cy="752" rx="15" ry="9" transform="rotate(-14 476 752)"/>
<ellipse cx="446" cy="782" rx="15" ry="9" transform="rotate(-14 446 782)"/>
<ellipse cx="404" cy="768" rx="15" ry="9" transform="rotate(-6 404 768)"/>
<ellipse cx="372" cy="798" rx="15" ry="9" transform="rotate(-6 372 798)"/>
</g>
<path d="M270 500a48 48 0 0 1 96 0" fill="none" stroke="#101828" stroke-width="16"/>
<rect x="258" y="496" width="120" height="34" rx="10" fill="#101828"/>
<rect x="268" y="530" width="100" height="176" fill="#F6BE62"/>
<path d="M268 530V706M368 530V706" stroke="#101828" stroke-width="14"/>
<path d="M318 566c26 34 34 54 34 74a34 34 0 0 1-68 0c0-20 8-40 34-74z" fill="#FFF3D6"/>
<rect x="250" y="700" width="136" height="38" rx="10" fill="#101828"/>
</g>
</svg>
```

**`icons/app-icon-alone.svg`**

```svg
<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024">
<defs><clipPath id="calone">
<rect x="100" y="100" width="824" height="824" rx="185"/></clipPath></defs>
<g clip-path="url(#calone)">
<rect x="100" y="100" width="824" height="824" fill="#1B2740"/>
<circle cx="512" cy="566" r="300" fill="#24324F"/>
<circle cx="512" cy="566" r="196" fill="#33415C"/>
<path d="M100 742C290 716 400 724 512 724S760 708 924 716V924H100z" fill="#DCE4EE"/>
<ellipse cx="512" cy="790" rx="236" ry="48" fill="#F3E6C8"/>
<g transform="translate(512 778) scale(1.34) translate(-318 -738)">
<path d="M270 500a48 48 0 0 1 96 0" fill="none" stroke="#101828" stroke-width="16"/>
<rect x="258" y="496" width="120" height="34" rx="10" fill="#101828"/>
<rect x="268" y="530" width="100" height="176" fill="#F6BE62"/>
<path d="M268 530V706M368 530V706" stroke="#101828" stroke-width="14"/>
<path d="M318 566c26 34 34 54 34 74a34 34 0 0 1-68 0c0-20 8-40 34-74z" fill="#FFF3D6"/>
<rect x="250" y="700" width="136" height="38" rx="10" fill="#101828"/>
</g>
</g>
</svg>
```

## 14. Design decisions, tests, and the figures

### Decisions, open to change

The briefs left these open. The design uses the answers below, and the frames show them. The owner accepted the design on 26 December 2026, but has not answered these one by one. Build with them, and keep each limit in one place in the code so that it is easy to change.

1. **A failing service is *watch*; only a crash-looping one is *warn*.** With *warn*, the owner's nightly job would have kept the mark on the menu bar icon since 15 August, and it would no longer be seen.
2. **Overloaded is *watch*, never *warn*.** A build is expected work. The notification covers the long ones.
3. **Busy starts at 6 × the cores, and overloaded above 13 ×**: 60 and 130 on 10 cores. The owner's Mac does not notice a load of 15, hardly one of 100, and is hard to use at 150 (plan 10, D1).
4. **"Several minutes" of overload is 5 minutes**, with at most one notification per hour.
5. **Memory is *watch* from 6 GB of swap.** The measured 6.8 GB therefore shows as *watch* beside the battery.
6. **Old and large is weight, not colour**: 5 GB and 90 days for a place, 1 GB and 90 days for a project.
7. **The disk bar has a second, enlarged bar** for the known places. In one bar at full scale, Go modules would be 1 pt wide.
8. **The menu bar icon has one fixed drawing for each look**, not a live meter.
9. **A selected 10-minute bar shows each process's highest CPU in that stretch**, not the average.
10. **The remaining limits in section 2** (disk 10% and 5%, crash-looping, SSD, crashes) and the reading schedule in section 8 are proposals.
11. **Names given to places:** Tool caches for `~/.cache`, App caches for `~/Library/Caches`. The Docker, Ollama and Go paths are the usual defaults; check them on the Mac.
12. **`~/Code` and `~/Projects`** in the settings frame, and the script path of the nightly job, are placeholders.
13. **The line of words for *warn*** reads `One warning.`, and counts the views at *warn* only.
14. **The lantern sign stands in the window header**, first in the group at the right, in every view.
15. **The small drawing** is the lantern alone, and stands in three places only: the first-day chart, an empty list of Disk, Settings.
16. **A panel at *watch* or *warn* has a coloured edge.** The mark and the word stand inside it as well. A row of the popover has its own fill and edge, so that it reads as a panel on the blue ground (section 10).
17. **There is a popover for "no data"**, with the lantern out.
18. **No data begins after three missed readings of the load** (section 8). The number three is a proposal.
19. **With no data, the window shows `reading` in place of the load**, the header reads `No reading yet`, and the sidebar shows no marks (section 5). The other views keep what they last read.
20. **Hogs shows no read time in its header.** Its switch and its count stand there. The lantern sign still tells how fresh the figures are.
21. **The sidebar cannot be folded away** (section 5).
22. **A long list is cut short:** 3 projects in *Dependency folders*, 5 services in a group, 12 processes in Hogs (sections 5.2 and 5.3).
23. **Before and during the first scan**, the disk shows used and free space only, and no dependency folders (section 5.3).
24. **The scan symbol turns once in 1.6 s**, and the progress line takes 0.3 s for a step (section 10).
25. **The app icon has two versions to choose from** (section 13). The design uses the first until the owner chooses.

### To test before the build relies on it

The design depends on these, and none has been tested. This is the only list of them.

1. Can an app without administrator rights read the SSD wear and the temperature in degrees? If not, the design already covers it with *not available*.
2. Can it read the run count, the last exit code and the state of all services, about 568? The Hogs view needs this.
3. Can it read the CPU use of processes that belong to the system or to other users?
4. Does the System Settings link in section 5.3 open the right page?
5. Do the popover window, the settings sheet and the sidebar list accept an own ground, in place of the system material, on the macOS version that is the target? And does macOS still draw the outline of the popover and of the sheet then? If macOS does not draw it, draw a 1 pt line in `panel.edge` round both.
6. Does the system segmented control sit well on the blue ground? SwiftUI gives no way to colour it on macOS; it may need a small AppKit wrapper.
7. Do the switch and the prominent button take the tint `control.fill` in both appearances, with a white knob and a white label? If the switch keeps the accent colour of the system, leave it so.
8. Can a window without a title bar keep its three buttons on the sidebar, 18 pt from the top, on the target version?

If 2 or 3 fails, tell the owner before changing the design. If one of 5 to 8 fails, keep the system's control, material or frame in that one place and tell the owner.

### Measured, and invented

**Measured** on the owner's Mac on one day:

- the Mac: Apple M1 Pro, 10 cores, 16 GB of memory, a 460 GB disk;
- load: 2.7 on a quiet morning, 4.3 at work, near 19 for a quarter of an hour during builds; on 31 December 2026, a load of 15 was not noticed, 100 hardly, and at 150 the Mac was hard to use;
- the six processes of one peak of builds with their CPU: `swiftpm-testing-helper` 112%, `WindowServer` 29%, `zed` 20%, `ecosystemd` 20%, `ecosystemanalyticsd` 10%, `trustd` 6%;
- services: 568, of which 29 are not Apple's; the failing one, `com.acme.notebook-autocommit`, with exit code 1 on each of its 134 runs since 15 August; the names of the five services shown under *Other software*, and that `com.docker.vmnetd` runs;
- disk: 86 GB free of 460 GB, and the sizes of the seven known places;
- dependency folders: 250 in 19 projects; for `harbour`, `Northwind`, `atlas` and `Coursework`, the number of folders, the size and the age. The four names are stand-ins;
- battery: 80% of the design capacity, 244 of 1000 cycles, condition "Normal";
- SSD: self-test "Verified", wear not available;
- heat: thermal state normal;
- memory: 6.8 GB of 8 GB swap in use;
- crashes: 8 reports.

**Invented:** every other figure, name and time in the frames and in the examples of this file. Among them: the processes in *Using the CPU now* and at any moment but the 189 peak; the loads of the two peaks, 142 and 189, and of the bars beside them; CPU time and memory per process; the exact times of both peaks; the age of every known place; the project `lighthouse`; the details of every service but those named above; memory pressure; the newest crash; every trend; the figures in the notifications; and everything in the frames for warnings, no data, on battery, the first day, 7 days and "all is well".

## 15. The look and its rules

A lantern in the night.

- **The night is the ground.** Dark is the home appearance, and it is night blue, not grey. Light is the same design by day: cool paper, with ink in night blue, not black.
- **The lantern is the only warm thing.** Its amber is `state.watch` and the glass of the lantern sign, and nothing else. The lantern sign tells that the figures are fresh. On a day when all is well, the lit lantern is the one warm point on a surface.
- **Red is `state.warn`**, and nothing else.
- **No figure, no face, no mascot.**

### Rules

- **Colour means state.** Amber is *watch*, red is *warn*, *ok* has no colour. No other use of amber or red, and no colour for a view.
- **Two gradients only:** `ground.sky` and `ground.popover` (section 9). No blur, no glass, no 3D, no shadow inside the window. The popover and the sheet keep the system's own outline and shadow.
- **One glow only:** the two discs behind the lantern in the popover. Nothing glows more than this. The `chart.now` disc is flat and smaller.
- **Panels only where section 10 names them.** Lists stay dense, on the ground, with hairlines.
- **One accent**, `accent`, for selection, links and the focus ring. A filled system control, the switch or the prominent button, takes `control.fill`: the same blue, deep enough for a white knob and label.
- **One large number per view at most.** Tabular figures, lined up in columns.
- **Type is SF Pro and SF Mono only.**
- **Three motions only:** the lantern's light, the scan symbol, and the progress line of the scan (section 10, Motion). Each has its rule for *Reduce motion*.
- **Calm.** No text that warns or advises beyond the line of words and the state words.

### The drawing

A small line drawing of the lantern, alone. Source in section 13. It stands in three places and nowhere else:

| Place | File | Where |
|---|---|---|
| the first-day Load chart | `drawing-lantern.svg`, 26 × 34 | its foot on the baseline of the chart, 204 pt from the left, after the end of `History starts today at 13:44.`, in the empty part of the chart. Frames: `load-first-day`, `load-no-record` |
| an empty list of Disk | `drawing-lantern-ground.svg`, 64 × 36 | at the left, 10 pt under the heading and 10 pt above the one line of text (section 11): with no code folders set, or with no dependency folders found. Frame: `disk-no-code-folders` |
| Settings | `drawing-lantern-ground.svg`, 64 × 36 | at the bottom left, its ground line level with the lower edge of `Done`. Frames: `settings`, `settings-off-and-empty` |

It never stands beside data. It is never lit, so that the lantern sign stays the only warm point: no fill, no amber, and no glow.
