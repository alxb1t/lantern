# Iteration 6 — Health · settled 2026-12-27

**The Health view: five rows, Battery, SSD, Heat, Memory and Crashes. Each has its value, one line of plain words
and a trend over 12 months.**

- **Where:** a cloud session, with GitHub's Mac as the compiler. The points that name the operator's Mac wait
  for the Mac pass (`docs/mac-pass.md`). **Needs on `main`:** 0 to 5. **After it:** 7.
- **Design:** `docs/design/SPEC.md` sections 5.4 (Health), 2 (the states), 10 (Panel, Charts: the trend), 11, 12.
  Frames: `health-now`, `health-first-day`, `health-all-is-well`, `health-warn-and-not-available`,
  `component-charts`.

## What is made

| | what | why |
|---|---|---|
| 1 | five rows, each on its own panel with three columns: name and state, value and line, trend. Crashes has a name and no state (D12) | the slow things, seen in one place |
| 2 | the battery's state from macOS's own condition (D1); the engine's limit changes with it | no *watch* that never lets go |
| 3 | the Memory row led by the pressure (D2); the engine keeps, for each day, the hours the pressure was above normal | the large value is the one that carries the state |
| 4 | the degrees in the Heat row (D3) | heat harms at the hottest point |
| 5 | the trends: 12 months, one mark a week, growing in from the right; the three labels under each | a slow decline shows only over months |
| 6 | `not available` for a value that cannot be read; the first-day line, which goes after 7 days | no guess and no empty chart |
| 7 | the words for the popover's Health row, with D2 | the popover names the worst value |
| 8 | `make health`: the five values with their states, read from the real Mac | the reviewer sees real figures |

## Decisions

| | decision | by |
|---|---|---|
| D1 | the battery is *ok* while macOS calls its condition Normal, and *warn* when it does not. It has no *watch*. The dotted line at 80% stays in the trend. This replaces the design's rule of *watch* at 80% or less | operator |
| D2 | the Memory row leads with the pressure: the value is `Normal`, `Warning` or `Critical`, its unit `memory pressure`, its line `Swap: 7.7 of 9 GB in use.` Its trend is bars, the hours a week above normal, with the label `hours above normal`. The design's swap line and its mark at 6 GB are not built | operator |
| D3 | `Now 52 °C` is the hottest of the sensors that sit on the chip | operator |
| D4 | the record gains one figure a day: the hours the pressure was above normal. The file's version goes up, and a file of the older version is carried over, not refused | agent |
| D5 | the chip's sensors are the keys of the System Management Controller that begin with `Tp` and `Te`: the cores. If none answers, the line reads `Degrees: not available.` The names stand in one place | agent |
| D6 | Crashes counts crash reports of the last 30 days, the user's and the system's. Hang reports and other diagnostic reports are left out. `Newest` names the process and the day | agent |
| D7 | a mark of a trend is one week. The battery takes the week's last reading; the SSD a tick if every reading of the week was `Verified`; Heat, Memory and Crashes the week's sum | agent |
| D8 | in the popover the Memory value reads `memory pressure warning` or `memory pressure critical`, in place of the design's `swap 6.8 GB` | agent |
| D9 | the first-day line counts its 7 days from the first row of the record | agent |
| D10 | each of the four frames has a pretend state with its figures; the Memory row carries those of D2 | agent |
| D11 | `health` is a program of the package | agent |
| D12 | Crashes has no state: the row shows the count, the newest report and the trend, with no mark, no word and no coloured edge. It never makes Health *watch* or *warn*, and the popover never names it. This replaces the design's limits of 10 and 25 (plan 01, D17) | operator |
| D13 | where a frame shows a state on the Crashes row, the picture shows none there, and the reviewer takes that as equal | agent |
| D14 | the swap is shown in 1024s, as macOS shows memory (plan 00, D15) | agent |

## Facts

- Section 5.4 gives the rows, the units, the labels under a trend, the first day and `not available`. Section 2
  gives the limits of SSD and Heat, which stand; those of the battery and of Memory are replaced by D1 and by plan
  01, D2, and those of Crashes are not built (D12): by them this Mac would be *warn* from its first day, with 44
  reports in 30 days, 26 of them from Swift's test helper.
- Plan 01, D8: a health value is read each hour, and the record keeps one row a day; Heat also keeps the hours
  above nominal of that day, and Crashes the reports of that day.
- Probed on the operator's Mac, 2026-12-27: the battery reads 80% and "Good" from `system_profiler`, with 244
  cycles; the SSD's self-test reads Verified and gives no wear; 63 of 64 sensors answered, the hottest at 51.9
  degrees; the thermal state was nominal; the swap was 7.7 of 9 GB and the pressure level 2, which is *warning*.
- macOS words the battery's condition in more than one way ("Normal", "Good", "Service Recommended"), by
  interface. Iteration 0 reads it; the rule of D1 needs the words that mean Normal in one place.
- The sensors come from an interface Apple does not document (plan 00, D2). A macOS update may change it.
- Corrected the same day in compiled code (`docs/sources.md`, *Tried in code*): the 51.9 above is `PMU tcal`, a
  fixed value and no temperature. The cores read 53.5 and 56.4 at their hottest, from the System Management
  Controller. Crash reports of 30 days: 44, of which 26 come from one test helper.

## Done when

- `make health` on the operator's Mac prints the five values with their states. The battery reads 80% and *ok*.
  The output is in the report.
- A pretend battery at 79% with a normal condition is *ok*; one that asks for service is *warn*, and its panel has
  the edge `panel.edge.warn`.
- Pressure at warning is *watch* and at critical *warn*; a full swap with normal pressure is *ok*.
- A pretend Mac whose chip sensors do not answer reads `Degrees: not available.`, and Heat keeps its state.
- A value that cannot be read at all reads `not available`, with no unit, line, state or trend.
- A pretend year gives 52 marks in each trend. A pretend first day gives one, with the first-day line; on the
  eighth day the line is gone.
- A record of the older version is opened and carried over, with its rows kept.
- The popover names the worst value, and on a tie the first in the order Battery, SSD, Heat, Memory.
- A pretend Mac with 44 crash reports shows `44` and the newest report, with no state; Health is *ok*, and no
  notification is sent for it.
- Each of the four frames, dark and light, has a picture the reviewer finds equal on size, tokens, text and
  positions.
- `make check` is green here and on GitHub.

## Open

- Whether the crash reports of the system can be read without a prompt. If not, the user's alone are counted, and
  `docs/sources.md` says so.
