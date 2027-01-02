# Lantern, design handoff

Lantern is a small macOS menu bar app that shows one developer what their Mac is doing: load, hogs, disk, health. You light the lantern to see what goes on under the hood of the Mac. It reads and shows. It never changes anything on the Mac.

This folder is the finished design of version 1. It holds no app code. Treat it as read-only input, and write the app elsewhere.

## Read in this order

1. **`SPEC.md`**: the source of truth. Every part, its states, the rules behind each state, what each control does, every text on screen, the tokens. Section 15 gives the look and its rules.
2. **`tokens.json`**: the colours (dark and light), the two gradients, type, spacing, dimensions, chart sizes, the lantern sign, the line of words, the rule for "no data" and the motions, for generating code.
3. **`html/`**: every frame as one HTML file. A frame needs no network: it loads no font and no file from the web. Read these when you need an exact padding, width or colour that `SPEC.md` does not give.
4. **`screenshots/`**: the same frames as pictures at 2×. This folder may be absent; everything in it is also in `html/`.
5. **`icons/`**: the final icon files. To read a drawing, use section 13 of `SPEC.md`, not the SVG file: a file may carry a long block of Content Credentials metadata, which does not affect how it is drawn.

If they disagree: `SPEC.md`, then `tokens.json`, then the HTML, then the screenshots.

**Dark is the home appearance.** Build and test dark first, and light in full.

## The look

A lantern in the night.

- **The night is the ground.** The grounds are night blue, with two quiet gradients, in place of the system's materials. The popover, the settings sheet and the window are the same blue, so that they look like one place. Light is the same design by day.
- **The lantern is the only warm thing.** Its amber is *watch* and the glass of the lantern sign, and nothing else. The lantern sign is a glyph with three looks, lit, dim and out: it tells that the figures are fresh. It stands in the popover and in the header of the window.
- **Red is *warn***, and nothing else. *ok* has no colour.
- **No figure, no face, no mascot.**
- A panel is a rounded rectangle that is lighter than its ground. Panels hold the rows of the popover, the health values, the disk bar and an opened row. Lists stay on the ground.
- One line of words stands at the top of the popover. It has seven fixed forms.
- In a chart, *now* is lit: the last bar or dot is the brightest mark.
- A small line drawing of the lantern, alone and not lit, stands in three places.

## Frames

Each name has `html/<name>.dark.html` and `html/<name>.light.html`, and the same two as `.png` in `screenshots/`.

| Name | Shows | SPEC section |
|---|---|---|
| `icon-looks` | the menu bar icon: calm, busy, overloaded, with the mark, no data | 3 |
| `popover-normal` | a normal day | 4 |
| `popover-warnings` | overloaded, and three views at *warn* | 4 |
| `popover-first-day` | no history yet | 4 |
| `popover-all-is-well` | nothing coloured but the lantern | 4 |
| `popover-on-battery` | the lantern dim, older figures marked in the footer | 4, 8 |
| `popover-no-data` | the lantern out, with no data | 4, 8 |
| `load-now` | the load, the 24-hour chart, processes now | 5.1 |
| `load-peak-selected` | a peak chosen on the chart, processes then and now | 5.1 |
| `load-first-day` | the chart before there is history, with the drawing | 5.1, 15 |
| `load-moment-selected` | a moment chosen that is no peak | 5.1 |
| `load-asleep` | a moment chosen in a night in which the Mac slept | 5.1, 11 |
| `load-no-record` | a moment chosen before the history began, on the first day | 5.1, 11 |
| `load-on-battery` | the header on battery: the lantern dim | 5, 8 |
| `load-no-data` | the window with no data: the lantern out | 5, 8 |
| `hogs-processes` | CPU time over 24 hours | 5.2 |
| `hogs-services` | services by group, the failing one opened | 5.2 |
| `hogs-7-days` | CPU time over 7 days | 5.2 |
| `hogs-first-day` | CPU time on the first day | 5.2 |
| `disk-scanned` | the disk bar, known places (one row under the pointer), dependency folders | 5.3 |
| `disk-scanning` | a scan in progress; projects sorted by *Untouched* | 5.3 |
| `disk-not-allowed` | a folder macOS has not let the app read | 5.3 |
| `disk-not-scanned` | before the first scan | 5.3 |
| `disk-first-scan` | the first scan in progress | 5.3 |
| `disk-no-code-folders` | an empty list, with the drawing | 5.3, 15 |
| `health-now` | the five values with a year of history | 5.4 |
| `health-first-day` | the five values with one reading | 5.4 |
| `health-all-is-well` | the five values, all *ok* | 5.4 |
| `health-warn-and-not-available` | the battery at *warn*; the SSD *not available* | 5.4 |
| `settings` | the settings sheet, with the drawing | 7, 15 |
| `settings-off-and-empty` | both notifications off, no code folders set | 7 |
| `settings-refused` | `Start at login` and the notifications turned off by macOS, and more folders than the sheet has room for | 7 |
| `notifications` | the two notifications. macOS draws these; only the texts and the icon are ours | 6 |
| `component-row` | the row: its states, what it can hold, the room kept for later. No picture is drawn of it: the rows of the app keep no such room | 10 |
| `component-controls` | sidebar item, switches, buttons, state marks, with their states | 10 |
| `component-charts` | the four charts, the trend at three ages, the disk bar | 10 |
| `component-panels` | a row of the popover and its states, the lantern sign, the line of words, the drawing, motion | 10, 15 |

One file each, in dark only, as `html/<name>.html` and `screenshots/<name>.png`:

| Name | Shows | SPEC section |
|---|---|---|
| `system-colour` | every colour token, dark and light, with its lowest contrast | 9 |
| `system-type` | type, spacing, dimensions | 9 |
| `drawing-menu-bar-icon` | the menu bar icon on its grid | 13 |
| `drawing-lantern-sign` | the lantern sign on its grid | 13 |
| `drawing-app-icon` | the app icon, with its layers | 13 |
| `app-icon-versions` | two versions of the app icon to choose from, at 256, 128, 64, 32 and 16 | 13 |

## Icons

| File | Is |
|---|---|
| `app-icon.svg`, `app-icon-1024.png` | the first version of the app icon, the lantern before a house: not the one the app has |
| `app-icon-alone.svg`, `app-icon-alone-1024.png` | the app icon: its second version, the lantern alone, which the owner chose |
| `menubar-calm.svg`, `-busy`, `-overloaded`, `-no-data` | the menu bar icon, as template images |
| `menubar-*-marked.svg` | the same with the mark, shown while any view holds a *warn* |
| `lantern-sign-lit`, `-dim`, `-out`, each `.dark.svg` and `.light.svg` | the lantern sign at 18 pt |
| `lantern-sign-lit-glow.dark.svg` | the lit sign with its two glow discs, on a 40 pt square |
| `drawing-lantern.svg`, `drawing-lantern-ground.svg` | the small line drawing: the lantern alone, without and with a ground line |

## How to use the frames

- **Do not port the HTML.** It is a drawing. Build with native controls: the system's sidebar list, segmented control, switch, push button, sheet and notifications, on the grounds of section 9. Section 10, Controls, says how each control is tinted.
- **The HTML names the system's font**, so on a Mac it shows SF Pro. The screenshots were made with Inter in its place, so their text widths differ a little. The app uses SF Pro and SF Mono only.
- **Symbols are redrawn by hand** in the frames. Use the SF Symbols named in section 10, Symbols. The lantern sign and the menu bar icon are the only custom symbols.
- **Pictures are at 2×.** Divide pixels by 2 for points.
- **Some windows are drawn taller than 520 pt** to show content that scrolls. The default window is 760 × 520.
- **Figures and names in the frames are sample data.** Section 14 lists the ones that were measured; all others are invented. Never put them in the app as constants.

## Rules that are easy to break

- No control may change the Mac: no quit, stop, delete or clean, also not in a context menu.
- Colour means state. Amber is *watch* and the lantern's glass, and nothing else. Red is *warn*, and nothing else. *ok* has no colour.
- A state is always told by a word or a mark as well as by colour.
- The lantern sign is a glyph. Never use its amber for text, and never show it as a state.
- Two gradients and one glow (section 15). Three things move, and nothing else (section 10, Motion). Do not add more of any.
- Panels only where section 10 names them. Lists stay on the ground. A row of the popover has its own fill and edge; do not use them in the window.
- "No data" has one rule, in section 8. Do not write a second one.
- *Not allowed*, *not available*, *empty* and *not found* are four different things, with four different texts (section 11).
- One large number per view at most, and only in Load and Disk.
- Numbers use tabular figures and line up in columns.
- The line of words has seven fixed forms (section 4). Do not write new ones.
- No row keeps the reserved slot and line (section 10). Do not design for them.

## Before you build

The design depends on some things that have not been tested on a Mac. They are listed once, in section 14 of `SPEC.md`, under *To test before the build relies on it*. Test them first.

The same section lists the choices that the briefs left open. Build with the values given there, and keep each limit in one place in the code.
