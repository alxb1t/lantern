# Iteration 9 — Appearance · settled 2026-12-30

**A choice in Settings between `Auto`, `Light` and `Dark`. `Auto` follows macOS, as the app has done so far; the
other two hold whatever macOS is set to.**

- **Where:** a session on the MacBook, with `make check` there and GitHub's run on each push. **Needs on `main`:**
  0 to 7. **After it:** 8, which is done with the operator: the test then covers this choice too.
- **Design:** `docs/design/SPEC.md` sections 7 (settings), 9 (the colours of both appearances) and 10 (Controls,
  the segmented control). Frames: `settings`, `settings-off-and-empty`, `settings-refused`. None shows the new row
  yet: row 5 below adds it.

## What is made

| | what | why |
|---|---|---|
| 1 | the choice kept in the settings file: `Auto`, `Light` or `Dark`, with `Auto` at a first start and for a file written before this iteration | the operator's choice outlasts a restart, and nothing changes for one who never opens Settings |
| 2 | the row `Appearance` in the settings sheet, under `Start at login`, with the system's segmented control at its right: `Auto`, `Light`, `Dark` | the operator asked for a switch in Settings |
| 3 | the choice applied at once, and again at each start: to the window, the popover, the settings sheet and the menu of the icon | section 7: changes apply at once |
| 4 | the icon in the menu bar left to macOS in every choice | macOS colours a template image for the bar, which may be dark under a light app |
| 5 | the design brought along: section 7 of `SPEC.md` gains the row and its default; the three frames of the sheet gain the row; the pictures of the sheet are drawn with it | the design stays the source of truth, and a picture still has its frame |
| 6 | what only a real screen shows, added to `docs/look.md` for iteration 8 | a session opens no window that is seen |

## Decisions

| | decision | by |
|---|---|---|
| D1 | three choices: `Auto`, `Light`, `Dark`. `Auto` is the default and follows macOS | operator |
| D2 | it is built now, before iteration 8, as an iteration of its own. The findings of iteration 8 then become iteration 10 | operator |
| D3 | the row stands in the first group, under `Start at login`, with a hairline between the two. Its name is `Appearance`, the word of System Settings; the control has that label for VoiceOver | agent |
| D4 | the entry in the settings file is `appearance`, with `auto`, `light` or `dark`. A missing entry, or any other value, counts as `auto` | agent |
| D5 | the choice goes through an interface, as the login items do: the app sets the real appearance, a test reads a pretend one. With `LANTERN_FOLDER` set, the choice is that folder's, as plan 07 (D3) has it | agent |
| D6 | *Increase contrast* of macOS holds in all three choices: `Light` with it on takes the light colours of high contrast, and `Dark` the dark ones | agent |
| D7 | the pictures keep one appearance each, as before: `make pictures` draws `settings.dark` in dark and `settings.light` in light, whatever the choice in the scene. The control shows `Auto` chosen in the frames | agent |
| D8 | nothing else changes: no new colour, no new token. Both appearances are whole since iteration 2 | agent |

## Facts

- Every colour of the app is one of the design's tokens, and follows the appearance of the view that draws it
  (`TokensInUse.swift`): light, dark, and each with *Increase contrast*.
- The settings are a file in Lantern's own folder; an entry that this Lantern does not know is kept when the file is
  written (plan 07, D3).
- Section 9: dark is the home appearance, and light is built in full.
- Section 10: the segmented control is the system's, and its tint is `control.fill`.
- The sheet is as high as it needs (`SettingsLook`): with one more row of 38 and its hairline it grows by 39.
- The window tests of `make check` run on GitHub only, where `CI` is set; on the MacBook they are skipped.
- `AGENTS.md`: the app writes inside its own data folder and nowhere else. This choice is written there, and sets
  nothing on the Mac.

## Done when

- At a first start, and with a settings file from before this iteration, the choice is `Auto` and the app follows
  the pretend system from light to dark and back.
- `Light` chosen under a dark pretend system: the window, the popover and the sheet are light. `Dark` under a light
  one: they are dark. Back to `Auto`: they follow the system again. Each without a restart; a test proves each.
- The choice is in the settings file after the change and holds after a restart on the same folder. An entry with
  an unknown value reads as `Auto`, and the other entries of the file are kept.
- With *Increase contrast* on in the pretend system, `Light` and `Dark` take the colours of high contrast.
- A test proves that the icon of the menu bar is not given the app's choice.
- The row has the name `Appearance` and three segments in the order `Auto`, `Light`, `Dark`; the keyboard reaches
  the control between `Start at login` and the first switch of the notifications.
- Each of `settings`, `settings-off-and-empty` and `settings-refused`, dark and light, has a frame with the row and
  a picture the reviewer finds equal on size, tokens, text and positions, but for the system's own size of the
  control.
- `docs/look.md` names what iteration 8 looks at on the real screen: the three choices, each under macOS in light
  and in dark, and the icon of the menu bar in each.
- `make check` is green on the MacBook and on GitHub.

## Open

- Whether macOS still colours the menu of the icon by itself when the app holds an appearance. It is seen on the
  real screen in iteration 8; a menu that follows the app is as good as one that follows macOS.
