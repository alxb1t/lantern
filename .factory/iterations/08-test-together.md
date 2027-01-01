# Iteration 8 — Test together · settled 2026-12-27

**The operator installs Lantern and uses it for a working day. Then the operator and a session go through the
brief's *Done when*, measure the day's cost, and check that nothing was changed and no connection was opened.**

- **Where:** done with the operator, on the MacBook. No session builds this one: `/build-all` leaves it out.
- **Needs on `main`:** 0 to 7 and 9, and every line of `docs/mac-pass.md` with a result.
- **Design:** the whole of `docs/design/SPEC.md`, and `docs/look.md` for what only a real screen shows.

## What is done

| | what | why |
|---|---|---|
| 1 | **Sitting 1, about 30 minutes.** The operator runs `make app` and moves `Lantern.app` to Applications, starts it, and sees the login item reported by macOS. On Disk, a click on `Rescan` and the answers to the prompts of macOS. The look list of `docs/look.md` is gone through on the real screen. A witness is started (D3) | the prompts and the login item need the operator's hand |
| 2 | **A working day.** Ordinary work with at least one long build, and 20 minutes on battery. Lantern is left alone | peaks, the daily scan, the trends and the cost need hours of real use |
| 3 | **Sitting 2, about an hour.** Each line of the brief's *Done when* is checked, with the command or the place that shows it. The day's cost is read. The witness's record is read. Findings are written down | the brief's promise, checked by two |
| 4 | the findings become the plan of an iteration 10, by a b1tplan, built in one run (D2) | the app does not change under the test |
| 5 | after a day without a finding that breaks a line of *Done when*: the tag `v1.0.0`, pushed from the MacBook, and a README that says how to build the app, and a `.dmg` in the release (D4) | a version to return to |

## Decisions

| | decision | by |
|---|---|---|
| D1 | two sittings with a working day between them | operator |
| D2 | a finding is noted with what was seen, and is not mended during the test. The findings together become iteration 10 | operator |
| D3 | "changes nothing, opens no connection" is proven without a password: a witness reads, every 10 minutes over the day, the files the app has open and its sockets, and the tests of each iteration stand beside it | operator |
| D4 | the tag is `v1.0.0`. The release offers a `.dmg`, signed ad hoc: macOS refuses the first start of a downloaded copy, and the user allows it (plan 13, `docs/release.md`) | operator |
| D5 | the witness is a shell loop that the session of sitting 1 writes and starts in a terminal the operator leaves open. Each round it writes one line to a file in `.build/`: the time, the app's CPU time so far and its memory from `ps`, the files it has open for writing from `lsof`, and its sockets | agent |
| D6 | the day's cost is the CPU time the app gained between the first and the last line of the witness, set against the time between them, and the highest memory of any line. The limit is the brief's: under 1% of one core and under 60 MB | agent |
| D7 | a finding is a fault only against a line of a plan's *Done when*, of the brief, or of the design. A new wish goes to the operator's own notes, not into iteration 10 | agent |
| D8 | the session of each sitting reads and measures. It does not install the app, answer a prompt, or change a setting of the Mac: the operator does | agent |
| D9 | the witness samples. A write between two rounds is not seen by it; the tests that prove "writes nothing outside its folder" in iterations 1, 5 and 7 cover that | agent |
| D10 | the tag is pushed from the MacBook: a cloud session cannot push a tag | agent |

## Facts

- The brief's *Done when* has eight lines: the icon after login and no Dock icon until the window is opened (plan 09); the processes of an earlier peak;
  a failing service listed as failing; disk sizes within 5% of `du` and the day each project was last touched; the
  battery as System Information shows it; one notification for a sustained overload; nothing changed outside the
  app's folder and no connection; the day's cost.
- By plan 07 (D1) the app adds itself to the login items, and by plan 04 (D2) two buttons act outside the app. The
  line "changes nothing" is read with these two named exceptions.
- By plan 05 (D3) the guarded places, `~/Downloads`, `~/Library/Caches` and Docker's container, are first read
  here. By plan 07 the real login item and the first real notification are first reached here.
- By plan 02 (D3) the outline and shadow of the popover and the sheet, the system's highlight behind the icon, and
  the tint of the system's controls are judged here, on the real screen.
- The open files and the sockets of a process of one's own can be read with `lsof` without a password.

## Done when

- Each of the eight lines of the brief's *Done when* has a yes with what showed it, or a finding.
- Each line of `docs/look.md` that waited for a real screen has an answer.
- The witness's record covers the day, and no line of it shows a file open for writing outside Lantern's folder, or
  a socket.
- The day's cost is written down beside the limit.
- The findings are written down, each with what was seen and the line it breaks; or there are none, and `v1.0.0`
  is tagged.

## Open

- Whether macOS accepts an app signed ad hoc as a login item, and whether it asks for the folders again after a
  new build (plans 02, 05 and 07).
