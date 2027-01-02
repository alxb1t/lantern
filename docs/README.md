# Documents

**What Lantern is and how it is today, for whoever extends it.** The rules for a session that changes the code are in
[AGENTS.md](../AGENTS.md).

| document | what it answers |
|---|---|
| [architecture.md](architecture.md) | what the parts are, what may depend on what, and which rules hold them together |
| [how-it-works.md](how-it-works.md) | what happens from the start of the app to its end |
| [code-map.md](code-map.md) | where a thing lies, what the names mean, every folder, target and `make` target |
| [readings.md](readings.md) | where each value on screen is read, what it costs, and what is shown without it |
| [extending.md](extending.md) | how to add something, test first |
| [testing.md](testing.md) | how to know that a change is done |
| [limits.md](limits.md) | which numbers decide what, and what the words of the code mean |
| [decisions.md](decisions.md) | what was decided that still binds, and why |
| [security.md](security.md) | what the app reads, writes and starts, and why there is no network |
| [release.md](release.md) | the steps of a release |

## If you are new

1. [how-it-works.md](how-it-works.md): one run, from the start to the end.
2. [architecture.md](architecture.md): the parts and the rules.
3. [code-map.md](code-map.md): where each part lies.
4. [testing.md](testing.md), then [extending.md](extending.md), before the first change.

## If you have a task

| I want to … | ▶ read |
|---|---|
| read something new from the Mac | [extending.md](extending.md#a-reading), and [below](#a-new-reading-in-short) |
| show a new figure or row | [extending.md](extending.md#a-value-in-a-view) |
| add a view, a setting, a notification or a frame | [extending.md](extending.md) |
| find the file for something | [code-map.md](code-map.md#i-look-for) |
| change a threshold, a time or a count | [limits.md](limits.md) |
| change something that was decided | [decisions.md](decisions.md), then the design |
| know where a value on screen comes from | [readings.md](readings.md) |
| write, start, send or open anything | [security.md](security.md) first: the app only reads |
| fix a red check | [testing.md](testing.md#tests-of-the-sources-and-the-documents) |
| make a release | [release.md](release.md) |

## A new reading, in short

| question | answer |
|---|---|
| where it goes | a file in `Sources/LanternKit/Mac/`: the value and its `Reader`; then `Sources/LanternKit/Mac/Mac.swift` |
| which test first | `Tests/LanternKitTests/<Name>ReaderTests.swift`: the reader is given made-up values |
| how to see its screen | `make pictures`, beside `make frame NAME=health-now.dark` or the frame of that screen; `make readings` prints the value of this Mac |

Both `make pictures` and `make readings` need a Mac: without one, [testing.md](testing.md#githubs-run) says how to get
the pictures of GitHub's run. The other steps are in [extending.md](extending.md#a-reading).

## Beside these

| where | what |
|---|---|
| `design/` | the design; `design/README.md` says how to read it, and `design/SPEC.md` is its source of truth |
| `.factory/brief.md`, `.factory/iterations/` | what the version is, and the plan of each iteration |
| `.claude/skills/` | the harness that builds a plan |
| `docs/pictures/` | the screenshots of the [README](../README.md), taken by `make readme-pictures` |
