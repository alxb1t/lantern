<p align="center">
  <img src="design/icons/app-icon-1024.png" width="160" alt="The app icon: a lit lantern in the snow at night, before a red house">
</p>

<h1 align="center">Lantern</h1>

<p align="center">
  <b>A menu bar app for the Mac that shows its load, its resource hogs, its disk and its health.</b><br>
  It only reads: it ends no program, deletes no file and opens no network connection.
</p>

<p align="center">
  <a href="#install-from-the-disk-image"><b>Install</b></a> ·
  <a href="#four-views"><b>The four views</b></a> ·
  <a href="#how-it-works"><b>How it works</b></a> ·
  <a href="docs/README.md"><b>Docs</b></a>
</p>

<p align="center">macOS 26 or later · Apple silicon · MIT · no code from others</p>

<p align="center">
  <img src="docs/pictures/popover-normal.dark.png" width="346" alt="The popover under the menu bar icon: one line each for Load, Disk, Hogs and Health, with the failing service and the memory pressure marked watch">
</p>

<p align="center"><sub>The pictures here are screenshots of the app, showing sample data.</sub></p>

## Four views

A click on the lantern opens a popover with a line for each view. A click on a line opens the window there. The lantern
burns brighter as the load grows, and carries a dot when something is at *warn*.

### Load

How busy the Mac is now and over the last 24 hours. Choose a peak to see which processes used the processor then.

<img src="docs/pictures/load-now.dark.png" width="760" alt="The Load view in the dark: the load now, a chart of 24 hours with two peaks, and the processes using the CPU now">

The window follows the appearance of macOS, or stays light or dark as you choose.

### Hogs

The processes that used the most CPU time over a day or over 7 days, and every background service with its state:
running, idle, failing or crash-looping.

<img src="docs/pictures/hogs-services.dark.png" width="760" alt="Hogs, Services: a failing service opened, with what it runs, where it is defined and how often it failed, above the other services">

### Disk

The free space, the known places that fill up with their size and when they were last used, and the dependency folders
of your code projects.

<img src="docs/pictures/disk-scanned.dark.png" width="760" alt="The Disk view: the free space, a bar of the disk, seven known places by size, and dependency folders by project">

### Health

The battery, the SSD, the heat, the memory and the crash reports, each with its trend over up to a year.

<img src="docs/pictures/health-now.dark.png" width="760" alt="The Health view: a row each for battery, SSD, heat, memory and crashes, with a figure, a state and a trend">

## How it works

One process reads the Mac on a schedule: the load and the processes each minute on mains and each five minutes on
battery, more often while the Mac is busy, and on mains while you look. It keeps a record in one SQLite file, 30 days
of detail and the daily health values for good, and the screens are drawn from what it has read. More in [how it
works](docs/how-it-works.md); every document is listed in [docs/](docs/README.md).

What shows that it is reliable is in [testing](docs/testing.md). What it reads, writes and starts, and what it does not
defend against, is in [security](docs/security.md); report a security fault in private, as [it says
there](docs/security.md#reporting-a-fault).

## What it needs

- A Mac with Apple silicon and macOS 26 or later. It is tried on macOS 27 alone: on macOS 26 a reading or a layout
  may differ, and a report of that is welcome.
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

- Lantern adds itself to your login items. To change it: `Start at login` in its settings, the gear in the popover.
- macOS asks whether Lantern may send notifications, when the first one is due.
- macOS asks for access to the folders it guards, such as `Downloads`, at the first scan: click `Rescan` in Disk.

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

1. Switch off `Start at login` in Lantern's settings, and quit Lantern.
2. In a clone of this repo, run `make uninstall`. It removes the app from Applications, its record and settings, and
   the preferences that macOS keeps for it, and says what it removed.

Without a clone, the same by hand:

```
rm -rf /Applications/Lantern.app ~/Library/"Application Support"/io.github.alxb1t.lantern
defaults delete io.github.alxb1t.lantern
```

What you allowed or refused stays in System Settings, under `Notifications` and under `Privacy & Security`.

## How it is built

By coding agents, one iteration at a time, each from a plan in [`.factory/iterations/`](.factory/iterations/). The
skills in [`.claude/skills/`](.claude/skills/) build a plan, have it reviewed and merge it. An agent starts at
[AGENTS.md](AGENTS.md), and the look is held to [the design](design/).

## Licence

MIT, one licence for the whole repo, the design with it: [LICENSE](LICENSE).
