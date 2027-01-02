# Changelog

The newest version stands first. Its number is that of `Sources/app/Info.plist`.

## 1.0.0 · not released yet

The first version. A menu bar app for macOS 26 and later on Apple silicon, tried on macOS 27 alone, that reads the Mac and shows it. It ends no program,
deletes no file and opens no network connection.

- **The icon**: the load now, as a lantern in the menu bar that burns brighter as the load grows, with a dot when
  something is at *warn*.
- **The popover**: a line with what there is to say, and one each for Load, Disk, Hogs and Health. A click on a line
  opens the window there.
- **Load**: the load now against the cores, a chart of the last 24 hours with its peaks, the processes that ran in a
  peak or at a chosen time, and those using the CPU now.
- **Hogs**: the processes by CPU time over a day and over 7 days, and every background service with its state:
  running, idle, failing or crash-looping. A service opens to show what it runs, where it is defined, when it starts
  and how often it failed.
- **Disk**: the free space, the places that are known to fill up with their size and when they were last used, and
  the dependency folders of code projects. `Rescan` reads them; after the first time they are also read once a day on
  mains. A place that it is
  refused reads `not allowed`, with a way to System Settings.
- **Health**: the battery, the SSD, the heat, the memory and the crash reports, each with its trend.
- **Two notifications**: an overload that lasts, and a health warning. A click opens what it is about.
- **Settings**: start at login, which is on from the first start out of an Applications folder; a light or a dark
  look, or that of macOS; each kind of notification; and the folders that hold code projects.
- `Show in Finder` and `Copy path` on a service and on a place of the disk.
- The icon is in the Dock while the window is open. A second start opens the window of the Lantern that runs.
- The window and the popover work from the keyboard and with VoiceOver.
- It says when it has no reading, or cannot keep its record.
- It reads less often on battery, and when its own cost grows.
- What it keeps stays in one folder on the Mac, for the user alone.
