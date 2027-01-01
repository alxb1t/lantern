# Lantern

A steward for my Mac: a small app in the menu bar that shows what the machine is doing. I light the lantern to see
what goes on under the hood.

- **Load**: how busy the Mac is, the last 24 hours, and who caused each peak.
- **Hogs**: the processes that used the most CPU over the day, and every background service with its state.
- **Disk**: the places that fill up, with their size and their age.
- **Health**: the battery, the SSD, the heat, the memory and the crashes, each with its trend.

It only reads and shows. It changes nothing on the Mac, opens no network connection and needs no password.

Licensed under MIT: [LICENSE](LICENSE).

**Work in progress: so far there is the lantern in the menu bar, which shows the load, its popover with a line for
each of the four, and the window, whose views are still empty.** [The brief](.factory/brief.md) says what the first
version is and in what order it is built, [the design](docs/design/) what it will look like.

## Building it

On a Mac with macOS 27 and Xcode 27:

```
make check
```

runs the format check, the build and the tests.

```
make app
```

puts `Lantern.app` together in `.build/`. It is signed for this Mac alone, and nothing is installed.

## How it is built

By coding agents, one iteration at a time. Each iteration has a plan in [`.factory/iterations/`](.factory/iterations/),
and a skill in [`.claude/skills/`](.claude/skills/) turns a plan into phases, hands each phase to a fresh agent,
reviews the result and merges it.
