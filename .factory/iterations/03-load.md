# Iteration 3 — Load · settled 2026-12-27

**The Load view: the load now as one large number, the 24-hour chart with its peaks, and the processes that use the
CPU. A click on a peak shows what ran then. A real peak, made on the operator's Mac, proves the chain from the
reading to the screen.**

- **Where:** a cloud session, with GitHub's Mac as the compiler. The points that name the operator's Mac wait
  for the Mac pass (`docs/mac-pass.md`). **Needs on `main`:** 0, 1, 2. **After it:** 4.
- **Design:** `docs/design/SPEC.md` sections 5.1 (Load), 10 (Row, Charts), 11 (the texts for an empty or missing
  thing), 12 (accessibility). Frames: `load-now`, `load-peak-selected`, `load-moment-selected`, `load-asleep`,
  `load-no-record`, `load-first-day`, `load-no-data`, `load-on-battery`.

## What is made

| | what | why |
|---|---|---|
| 1 | the large number with its level and `load now, against 10 cores`, new at each reading | the load now |
| 2 | the 24-hour chart: 144 bars of 10 minutes, the 10-core line, a peak's highest load above it, no bar for a minute asleep, the first day | when the Mac was loaded |
| 3 | choosing a moment: the pointer's rule, a click on a peak or a bar, the arrows, `‹` and `›`, `Clear` and Escape | what ran at that time |
| 4 | the lists `Using the CPU now` and `Using the CPU then` | who loads it |
| 5 | the App of a process, with D2 | a build tool names the app that started it |
| 6 | the Memory column, with D3 | one measure for every row |
| 7 | `make peak`, with D1 | a real peak in the real record |

## Decisions

| | decision | by |
|---|---|---|
| D1 | a real peak is made once on the operator's Mac. `make peak` starts busy loops, as many as the cores and four more, for 4 minutes, with the engine on a temporary folder; it waits until the peak has ended and prints the peak with its processes. About 10 minutes in all. The builder runs it once, with nothing else heavy beside it; it is never part of `make check` | operator |
| D2 | the App of a process is the app whose bundle holds its program; for a helper inside another bundle, the outermost. A process outside any bundle takes the app of the nearest parent that has one: a tool belongs to the app it was started from. One of Apple's system programs with no such parent reads `macOS`. Any other reads nothing | operator |
| D3 | Memory is the resident memory that `ps` gives, added over the processes of one name. It differs from the figure in Activity Monitor, which cannot be read for the processes of other users | operator |
| D4 | `CPU, 24 h` is read from the minute record, which holds the 15 heaviest processes of each minute. A small, steady process therefore reads low. `docs/` says so | agent |
| D5 | the rule of D2 is applied by the engine at the reading, because a parent may be gone a minute later. It is decision D16 of plan 01 | agent |
| D6 | when the window grows, the bars grow wider. The chart stays 144 bars of 10 minutes | agent |
| D7 | the number and `Using the CPU now` change at each reading, every 5 seconds while the window is open. The chart is drawn again when a minute is recorded | agent |
| D8 | `Using the CPU now` shows the rows of 1% and more, 15 at most | agent |
| D9 | a time is written as the system's setting says, with 12 or 24 hours | agent |
| D10 | the selection is not remembered: it is gone when the window closes or the view is left | agent |
| D11 | each of the eight frames has a pretend state with its figures, for `make pictures` and for the tests | agent |
| D12 | `peak` is a program of the package. Its loops are copies of itself, so their name in the record is known | agent |

## Facts

- The load is the system's own figure, read with `getloadavg`: an average over one minute of the threads that run
  or wait for a core. It lags: with 14 busy threads it crosses 10 after about 75 seconds.
- Section 5.1: a peak begins when the load goes above the cores and ends when it stays below for 5 minutes; one
  shorter than 2 minutes is not marked. In `Using the CPU then`, CPU is each process's highest value in the
  stretch. The large number always stays the load now.
- Section 10, Charts: a bar shows the highest reading in its span; 0 to 20, and above 20 the scale grows to the
  peak; the last bar is lit.
- The CPU column does not add up to the load, and is not meant to: the load also counts the work that waits.
- On battery the minute record is a 5-minute record; the chart draws those minutes with the last value read.
- `ps` gives each process its parent, its resident memory and the path of its program (iteration 0).
- Probed on the operator's Mac, 2026-12-27: the interface that gives Activity Monitor's memory figure answered for
  none of the processes of other users.

## Done when

- `make peak`, run once on the operator's Mac, ends with one peak in the record. Its list names `peak` first, and
  the App it shows is the one the chain of parents leads to. The output is in the builder's report.
- On a pretend day with the peaks of the frame, a click on the 18.9 peak gives `Peak, 10:41 to 10:57`,
  `16 min, up to 18.9` and its six processes, heaviest first; `‹` goes to the 13.2 peak, and `›` is disabled.
- A click elsewhere selects that 10-minute bar; Left and Right move by one bar; Escape clears.
- A moment asleep says `The Mac was asleep.`, and one before the history `No record for this time.`; neither has a
  list.
- On a pretend first day the chart says `History starts today at 13:44.` and the header reads `CPU, 48 min`.
- With no data the view shows `reading` in place of the number, and the chart keeps its history.
- A pretend tool started from a pretend app three parents up shows that app; a helper inside a bundle inside a
  bundle shows the outer app.
- Each of the eight frames, dark and light, has a picture the reviewer finds equal on size, tokens, text and
  positions.
- `make check` is green here and on GitHub.

## Open

- Whether 14 busy loops lift the load above 10 for 2 minutes on a Mac with 8 fast cores and 2 slow. If not, the
  builder raises the count, and the report says to what.
