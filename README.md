# Lantern

**A small app in the menu bar of a Mac that shows what the machine is doing: how busy it is, what has used the
processor, what fills the disk, and how it holds up.** It only reads and shows: it ends no program, deletes no file
and opens no network connection. You light the lantern to see what goes on under the hood.

<img src="docs/pictures/popover-normal.dark.png" width="320" alt="The popover under the menu bar icon: one line each for Load, Disk, Hogs and Health, with the failing service and the memory pressure marked watch">

The pictures here are drawn from the app's own views, with sample data.

## Four views

A click on the lantern opens a popover with a line for each view. A click on a line opens the window there. The lantern
burns brighter as the load grows, and carries a dot when something is at *warn*.

### Load

How busy the Mac is now and over the last 24 hours. Choose a peak to see which processes used the processor then.

<img src="docs/pictures/load-peak-selected.dark.png" width="760" alt="The Load view in the dark: the load now, a chart of 24 hours with a chosen peak, and the processes that ran then and now">

The window follows the appearance of macOS, or stays light or dark as you choose:

<img src="docs/pictures/load-now.light.png" width="760" alt="The Load view in the light appearance, with the chart of 24 hours and the processes using the CPU now">

### Hogs

The processes that used the most CPU time over a day or over 7 days, and every background service with its state:
running, idle, failing or crash-looping.

<img src="docs/pictures/hogs-processes.dark.png" width="760" alt="Hogs, Processes: processes ranked by CPU time over the last 24 hours, each with its app, a bar for each hour and its memory">

<img src="docs/pictures/hogs-services.dark.png" width="760" alt="Hogs, Services: a failing service opened, with what it runs, where it is defined and how often it failed, above the other services">

### Disk

The free space, the known places that fill up with their size and when they were last used, and the dependency folders
of your code projects.

<img src="docs/pictures/disk-scanned.dark.png" width="760" alt="The Disk view: the free space, a bar of the disk, seven known places by size, and dependency folders by project">

### Health

The battery, the SSD, the heat, the memory and the crash reports, each with its trend over up to a year.

<img src="docs/pictures/health-now.dark.png" width="760" alt="The Health view: a row each for battery, SSD, heat, memory and crashes, with a figure, a state and a trend">

### Notifications and settings

Lantern interrupts for two things only: an overload that lasts, and a health warning.

<img src="docs/pictures/settings.dark.png" width="760" alt="The settings sheet: Start at login, Appearance, the two kinds of notifications, each switched on, and the folders that hold code projects">

The three switches in this picture are on. They are grey because the picture is of a window that is not in front.

## How it works

One process reads the Mac on a schedule: the load and the processes each minute on mains and each five minutes on
battery, more often while the Mac is busy, and on mains while you look. It keeps a record in one SQLite file, 30 days
of detail and the daily health values for good, and the screens are drawn from what it has read. More in [how it
works](docs/how-it-works.md); every document is listed in [docs/](docs/README.md).

## Why it is reliable

| claim | shown by |
|---|---|
| each push is checked on a Mac at GitHub: the format, a build with warnings as errors, and the tests | `.github/workflows/check.yml`, `Makefile` |
| the tests give the app a pretend Mac, so that a failing battery or a crash loop can be tried | `Sources/LanternPretend/PretendMac.swift` |
| a reading that hangs holds up no other | `aBatteryThatHangsHoldsUpNoOther`, `aDiskThatHangsHoldsUpNoOther`, `aPrintThatHangsHoldsUpNoOther` |
| a load that cannot be read, or a row that cannot be written, is said on screen | `aLoadThatHangsIsNoData`, `aRowThatIsNotWrittenIsSaidUntilOneIsWritten` |
| a night asleep is a gap in the record, not a row of zeros | `aNightAsleepIsAGapInTheRecord` |
| a file that is no record, or one of a newer Lantern, is left as it is, and rows that cannot be true do not stop it | `theEngineStartsOnARecordWithRowsThatCannotBeTrue`, `aFileThatIsNoRecordIsRefusedAndLeftAsItIs`, `aRecordOfANewerVersionIsRefusedAndLeftAsItIs` |
| when Lantern itself costs too much, it reads less often | `aBusyDayWithDearToolsGivesWayInItsOrderAndComesBack` |

How all of this is tried, and what only a real Mac can prove, is in [testing](docs/testing.md).

## Why it is secure

| claim | shown by |
|---|---|
| it opens no network connection | `nothingOpensAConnection` |
| it writes in its own data folder and nowhere else | `nothingButTheRecordWrites`, `theEngineWritesInItsOwnFolderAlone`, `theRealWalkOfAScanChangesNothingOutsideItsOwnFolder` |
| no control deletes a file, or quits or stops another program | `nothingButTheRecordWrites`, `nothingEndsAnotherProgram` |
| it asks for no password | `nothingButTheRunnerStartsAProcess` |
| it starts three tools of the system and no other, each by its full path, with fixed arguments and no shell | `theThreeToolsAreAClosedSet`, `eachToolIsRunWithFixedArguments`, `aToolGetsItsArgumentsAsTheyAreWithoutAShell` |
| no code from others is in it; SQLite and the frameworks are the system's | `Package.swift` |
| it runs with the hardened runtime and no entitlement | `theAppIsSignedWithTheHardenedRuntimeAndNoEntitlement` |

Of what it does outside itself, you notice its own login item, its notifications, and three buttons that open Finder,
put a path on the clipboard or open System Settings; none of them changes a file of yours. The app is signed ad hoc and
not notarised, so no developer's name stands behind a download. [Security](docs/security.md) says all that is read,
written and started, and what Lantern does not defend against. Report a security fault in private, as [it says
there](docs/security.md#reporting-a-fault).

## What it needs

- A Mac with Apple silicon and macOS 27.
- To build it: Xcode 27. `make check` is held to the version in `.xcode-version`.

## Install from the disk image

1. Each release on the [releases page](https://github.com/alxb1t/lantern/releases) has `Lantern-<version>.dmg`, and
   its text gives the SHA-256 of that file. Where the page has no release yet,
   [build from source](#install-from-source).
2. Download the image and compare: `shasum -a 256 ~/Downloads/Lantern-<version>.dmg`.
3. Open the image and drag `Lantern` to `Applications`.

macOS refuses the first start, for the app is not notarised. To allow it, as Apple describes in
[its guide](https://support.apple.com/en-ie/guide/mac-help/mh40616/mac):

1. Open Lantern once. macOS warns and does not open it: close the warning.
2. Choose the Apple menu, then `System Settings`, click `Privacy & Security` in the sidebar and scroll down to
   `Security`.
3. Click `Open Anyway`; where `Open` stands there first, click that. The button is there for about an hour after the
   first try.
4. Enter your login password. When the warning comes back, click `Open`.

From then on Lantern opens as any app.

### At the first start

| what happens | when | to change it |
|---|---|---|
| Lantern adds itself to your login items | at its first start from an Applications folder | switch off `Start at login` in its settings, the gear in the popover |
| macOS asks whether Lantern may send notifications | when the first one is due | System Settings, `Notifications` |
| macOS asks for access to folders it guards, such as `Downloads` | at the first scan, which starts when you click `Rescan` in Disk; later scans run by themselves once a day on mains | System Settings, `Privacy & Security` |

## Install from source

```
git clone https://github.com/alxb1t/lantern.git
cd lantern
make app
```

`make app` puts `Lantern.app` together in `.build/` and signs it for this Mac. Drag it to `Applications` yourself. A
copy that you built is not a download, so macOS does not refuse it; the rest of the first start is as
[above](#at-the-first-start).

## Update

Quit Lantern (a right-click on the lantern, then `Quit Lantern`), replace the app in `Applications`, and open it. A
second start while the old one runs only brings up the old one. An app from a new disk image is a new download, so
macOS refuses its first start in the same way: allow it [as at the install](#install-from-the-disk-image). The
signature is ad hoc, so macOS may ask for the folders again.

## Remove

1. Switch off `Start at login` in Lantern's settings. Only a Lantern that runs from an Applications folder can take
   itself out of the login items; if it is already gone, use System Settings, `General`, `Login Items & Extensions`.
2. Quit Lantern and move it to the Trash.
3. Delete what it leaves, if you want it gone:

| what stays | where |
|---|---|
| the record and the settings: `lantern.db` with `lantern.db-wal`, `settings.json`, `window.json`, `lock` | `~/Library/Application Support/io.github.alxb1t.lantern/` |
| the preferences that macOS keeps for it | `defaults delete io.github.alxb1t.lantern` |
| what you allowed or refused | System Settings, under `Notifications` and under `Privacy & Security`, `Files & Folders` |

## How it is built

By coding agents, one iteration at a time, each from a plan in [`.factory/iterations/`](.factory/iterations/). The
skills in [`.claude/skills/`](.claude/skills/) build a plan, have it reviewed and merge it. An agent starts at
[AGENTS.md](AGENTS.md), and the look is held to [the design](design/).

## Licence

MIT, one licence for the whole repo, the design with it: [LICENSE](LICENSE).
