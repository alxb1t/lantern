# Iteration 4 — Hogs · settled 2026-12-27

**The Hogs view: the processes that took the most CPU time over 24 hours or 7 days, and every background service
with its state, the failing ones first. A click on a service shows what it runs and how it ended.**

- **Where:** a cloud session, with GitHub's Mac as the compiler. The points that name the operator's Mac wait
  for the Mac pass (`docs/mac-pass.md`). **Needs on `main`:** 0, 1, 2, 3. **After it:** 5.
- **Design:** `docs/design/SPEC.md` sections 5.2 (Hogs), 2 (the states of a service), 10 (Row, Panel, View switch,
  Charts), 11, 12. Frames: `hogs-processes`, `hogs-7-days`, `hogs-services`, `hogs-first-day`.

## What is made

| | what | why |
|---|---|---|
| 1 | Processes: the 12 with the most CPU time over `24 hours` or `7 days`, each with its app, its chart by hour or by 8 hours, and its memory | who costs the most over a day |
| 2 | Services: crash-looping first, then failing, then the groups *Mine*, *Other software*, *Apple* with their counts; `Show 23 more`; *Apple* folded | a failing job is seen at once |
| 3 | `Since`, `Runs` and `Failed` from Lantern's own record (D1); the engine learns to keep a count of runs and of failed runs for each service | macOS keeps neither a date nor a lasting count |
| 4 | a service's detail on a panel: *Runs*, *Defined in*, *Starts* in plain words, *Last run*, *Failed* | why it fails, without a terminal |
| 5 | `Show in Finder` and `Copy path` (D2), and one sentence in `AGENTS.md` that names them as the exception | the two things that act outside the app |
| 6 | the first day: `CPU time since 13:44`, bars only for the hours that exist | no empty week |
| 7 | `make services`: the groups with their counts, and the failing services, read from the real Mac | the builder sees the real list without the app |

## Decisions

| | decision | by |
|---|---|---|
| D1 | `Since`, `Runs` and `Failed` count from the day Lantern first saw the service. `Failed` names that day: `3 of 3 runs since 27 Dec`. The figures of the frame, `134 of 134 runs` and `15 Aug`, cannot be read from macOS | operator |
| D2 | the two buttons of the detail stay. `Show in Finder` opens a Finder window on the file named in *Defined in*; `Copy path` puts its path on the clipboard. They are the only things in the app that act outside it, and neither changes a file | operator |
| D3 | the count of runs is the sum of what macOS reports: when its count has grown, the growth is added; when it is lower than at the last reading (a login), the new count is added whole. Runs while Lantern is not running are missed | agent |
| D4 | `Since` is when the record saw the service enter its present state. A state that was there at the first sight has the time of that first sight | agent |
| D5 | *Mine* is told as section 5.2 says. Whether a program is signed by a developer is read through the system's code-signing interface, read-only. A script is not signed | agent |
| D6 | the run counts of Apple's services are read when the group *Apple* is unfolded, once. They are not read each minute: 539 services cost too much | agent |
| D7 | *Starts* is made from the service's definition file by fixed cases: a time of day, an interval, at login, when a file changes, kept running, on demand. A definition that fits none reads `as its definition says` | agent |
| D8 | *Last run* names the minute in which the record saw the run. A service with no run seen reads `not seen yet` | agent |
| D9 | the count in the header is every service iteration 0 can read: those of the user's session and those of the system | agent |
| D10 | with `7 days` and less than 7 days of record, the title reads `CPU time since` and the first day | agent |
| D11 | tests and pretend states use stand-in names for services, programs and paths | agent |
| D12 | `services` is a program of the package | agent |

## Facts

- Section 5.2 gives the columns, the order, the groups, the rule for who installed a service, the detail and the
  first day. Section 2: failing is *watch*, crash-looping is *warn*.
- Probed on the operator's Mac, 2026-12-27: `launchctl print` gives a service's runs since the last login, and no
  date. Of 562 services in the user's session, 32 are not Apple's; exactly one reads as failing. 215 of Apple's
  show exit status -9 while idle, which is no failed run (plan 01).
- Plan 01: the run counts of the services that are not Apple's are read each minute (D7), and a service's history
  is its changes of state (D6). This iteration adds the two counts of D3 to the record.
- Tried in compiled code the same day (`docs/sources.md`): of the 482 rows of the user's domain, 15 are services
  that are not Apple's and 17 are running apps, listed as `application.…`; a running app is no service and is left
  out. The system's domain prints without a password. A print of one service takes 71 ms: Apple's 450 would take
  about 38 seconds, so by *Open* below the rows show first.
- The process figures come from the minute record of the 15 heaviest, so a small, steady process reads low (plan
  03, D4).
- The job dictionaries of iteration 0 carry the program, its arguments and the label; the definition file gives
  when it starts.

## Done when

- `make services` on the operator's Mac prints the three groups with their counts and one failing service, in
  *Mine*. In the view its row is at the top, *Mine* says `listed above`, and *Apple* is folded with `none failing`.
- A pretend service that fails on each run reads *failing* and `3 of 3 runs since` its first day. After a pretend
  login, at which macOS's count starts again, the count goes on.
- Five failed starts in ten minutes read *crash-looping*; the row stands first, and the sidebar shows *warn*.
- A pretend week gives 12 rows, sorted by CPU time; `7 days` gives 21 bars of 8 hours and the title
  `CPU time over the last 7 days`.
- Each case of *Starts* has a test, `every night at 02:00` among them.
- A test proves that `Copy path` puts the path on a pretend clipboard and the button reads `Copied` for 2 seconds,
  and that the view starts nothing else outside the app.
- Each of the four frames, dark and light, has a picture the reviewer finds equal on size, tokens, text and
  positions, with the figures of D1 in place of the frame's.
- `make check` is green here and on GitHub.

## Open

- How long the 539 readings of D6 take on the real Mac. Over 2 seconds, the group shows its rows first and fills
  in `Runs` as they come.
