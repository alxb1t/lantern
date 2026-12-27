# Iteration 2 — Shell · settled 2026-12-27

**The first thing to see: the lantern in the menu bar with the live load, the popover, the window's frame with its
sidebar, the tokens and the shared parts. It answers the four untested questions of the look.**

- **Where:** a cloud session, with GitHub's Mac as the compiler. The points that name the operator's Mac wait
  for the Mac pass (`docs/mac-pass.md`). **Needs on `main`:** 0, 1. **After it:** 3.
- **Design:** `docs/design/SPEC.md` sections 3 (menu bar icon), 4 (popover), 5 up to 5.1 (the window's frame), 9
  (tokens), 10 (components), 13 (the drawings), 15 (the look and its rules). Frames: `popover-*`, `icon-looks`,
  `component-*`, `drawing-menu-bar-icon`, `drawing-lantern-sign`, `system-colour`, `system-type`.

## What is made

| | what | why |
|---|---|---|
| 1 | the app, as a program of the package; `make app` puts `Lantern.app` together in the build folder | the operator installs it; no session does |
| 2 | the tokens in code, held equal to `docs/design/tokens.json` by a test | one source for every colour and size |
| 3 | the shared parts of section 10: lantern sign (lit, dim, out), state mark, panel, row, the hour chart, the controls | iterations 3 to 6 build their views from them |
| 4 | the menu bar icon: four looks, the mark, the accessibility labels; a look changes only after two readings agree | the load at a glance, without flicker |
| 5 | a menu on a right-click of the icon: `Open Lantern`, `Quit Lantern` (D1) | the design had no way to quit |
| 6 | the popover in its five states, with true values in all four rows, the line of words, and its keys | the engine of iteration 1 already answers all four |
| 7 | the window's frame: no title bar, the sidebar with its marks, the header with the lantern sign, the keys, the remembered size, position and view. The four views are empty | iterations 3 to 6 fill them |
| 8 | `make pictures`: each built screen drawn off screen into `.build/pictures/`, under the name of its frame (D3) | the look is compared with the frames without a permission |
| 9 | `docs/look.md`: the answer to each of tests 5 to 8 of section 14, and the list of what only a real screen shows | iteration 8 goes through that list with the operator |

## Decisions

| | decision | by |
|---|---|---|
| D1 | Lantern is quit from a menu on the icon: a right-click gives `Open Lantern` and `Quit Lantern`. Command-Q does the same while the popover or the window is open. The menu is the system's own, with no design | operator |
| D2 | the mark on the icon shows for *warn* only, as section 3 says. A *watch* gives no mark | operator |
| D3 | the look is proven by pictures drawn off screen and compared with the frames. No session asks for, or relies on, the Screen Recording permission. What only a real screen shows (the outline and shadow of the popover and the sheet, the system's highlight behind the icon) goes on the list of item 9 | operator |
| D4 | the icon and the popover are built on AppKit's status item and popover, not on SwiftUI's `MenuBarExtra`: the right-click menu and an own ground need it. The content of the popover and the window is SwiftUI | agent |
| D5 | the app is signed ad hoc: the MacBook has no signing identity. macOS may ask for a permission again after a new build | agent |
| D6 | the bundle identifier is `io.github.alxb1t.lantern`. `Info.plist` sets `LSUIElement`: no Dock icon | agent |
| D7 | the app icon is made by `make app` from `docs/design/icons/app-icon-alone-1024.png` | agent |
| D8 | the drawings (the four looks of the icon, the mark, the lantern sign, the small drawing) are shapes in code, from the coordinates of section 13 and coloured from the tokens. The icon's looks are template images | agent |
| D9 | the appearance follows the system. Dark is built first, light in full | agent |
| D10 | the levels of the icon come from the engine's limits: busy from 0.6 × the cores, overloaded above 1.0 × the cores. On 10 cores these are the 6.0 and 10.0 of section 3 | agent |
| D11 | the engine runs inside the app's process. The app turns the engine's "a screen is open" switch while the popover or the window is open | agent |
| D12 | an empty view shows its header (name, lantern sign) and nothing else. The settings button and Command-comma open the window; the sheet comes in iteration 7 | agent |
| D13 | one copy runs at a time: a second start opens the window of the first and ends | agent |
| D14 | a picture is made by hosting the view in a window that is never shown, fed with a pretend state that carries the figures of its frame. The reviewer compares picture and frame (`make frame`) by eye, on size, tokens, text and positions. No comparison pixel by pixel: Chrome and AppKit draw type differently | agent |
| D15 | pictures stay in `.build/`, and are never committed | agent |
| D16 | `make pictures` is not part of `make check`. A test that needs a real window or the real Mac is named `Live…` and skipped while `CI` is set | agent |
| D17 | where one of tests 5 to 8 fails, that one place keeps the system's control, material or frame, as section 14 says, and `docs/look.md` and the report say so | agent |
| D18 | started from the build folder, the app keeps its data in `LANTERN_FOLDER`. A session sets it to a temporary folder, and quits the app it started | agent |

## Facts

- Section 1: there is no Dock icon, and closing the window does not quit the app. The design shows no way to quit.
- Section 3: the mark is cut into the drawing at `x 11.5, y 0, 6.5 × 6.5`, with a dot at `15.25, 2.75` of radius
  2.25. The labels are `Lantern, load calm`, `Lantern, load busy`, `Lantern, overloaded`, `Lantern, no data yet`.
- Section 4: the popover is 320 wide and, with four rows, 247 high. The line of words has seven cases; take the first
  that applies. Its states are normal, first day, all is well, on battery, no data; `popover-warnings` shows *warn*.
- Section 5: the window is 760 × 520, at least 680 × 440; the sidebar is 156 wide and cannot be folded; the window's
  three buttons stand on it, 18 pt from the top.
- Section 9, "In the build": the grounds are own colours, not system materials; the controls stay the system's, with
  the tint `control.fill`.
- Section 14, tests 5 to 8: an own ground for the popover window, the sheet and the sidebar list, and the system's
  outline round them; the segmented control on the blue ground; the tint of the switch and the prominent button; the
  three buttons on a window without a title bar.
- On the operator's Mac, 2026-12-27: no valid signing identity (`security find-identity`). The battery at 80% and
  one failing service are both *watch*, so the line reads `Two things to look at.` and the icon carries no mark.
- Tried the same day (`docs/sources.md`, *The look*): a view in a window that is never shown is drawn into a
  picture, on the MacBook and on GitHub's runner; the runner gives one pixel a point, so `make pictures` asks for
  two. The system's controls come out grey in such a picture, as in a window that is not in front: their tint is
  for the list of item 9. The three buttons stand 9 pt from the top; an empty unified toolbar gives 19; set by
  hand to 18 they jump back at a resize, so the place is set again at each layout.
- Settled after the probe: Crashes carries no state (plan 01, D17), so the popover's Health row never names the
  crashes; a size on disk is shown in thousands and memory in 1024s (plan 00, D14 and D15). A pretend state
  keeps the figures of its frame, so the pictures still read `86 GB free of 460`; the operator's Mac reads 494.
- The settings sheet is iteration 7; the sheet's part of test 5 is answered there, and `docs/look.md` says so.

## Done when

- The seven cases of the line of words pass on pretend states, the counts up to four included.
- A pretend load that jumps for one reading does not change the icon's look; two readings do.
- A pretend state with a view at *warn* gives the marked look; one with *watch* only does not.
- With no data, the popover shows `No reading yet.`, each value reads `reading`, and the footer shows no read time.
- Each `popover-*` frame, dark and light, has a picture from `make pictures`, and the reviewer finds it equal on
  size, tokens, text and positions. The same holds for the window's frame against the frame of any `load-*` picture.
- A test proves that every token in code equals `docs/design/tokens.json`.
- Read in code on a real window: the three buttons stand 18 pt from the top, on the sidebar; the window cannot be
  made smaller than 680 × 440.
- Started from the build folder on the operator's Mac, the icon shows the load within 5 seconds, a row opens the
  window on its view, and `Quit Lantern` ends the app.
- `docs/look.md` answers tests 5 to 8, each with how it was tried.
- `make check` is green here and on GitHub.

## Open

- The answers to tests 5 to 8.
- Whether the GitHub runner gives a test a window at all. If not, only the `Live…` tests miss it there.
