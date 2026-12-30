# Iteration 9 — Appearance and Dock · settled 2026-12-30

**A choice in Settings between `Auto`, `Light` and `Dark`. `Auto` follows macOS, as the app has done so far; the
other two hold whatever macOS is set to. And an icon in the Dock for as long as the window is open.**

- **Where:** a session on the MacBook, with `make check` there and GitHub's run on each push. **Needs on `main`:**
  0 to 7. **After it:** 8, which is done with the operator: the test then covers this choice too.
- **Design:** `docs/design/SPEC.md` sections 1 (the parts of the app), 7 (settings), 9 (the colours of both appearances) and 10 (Controls,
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
| 7 | an icon in the Dock while the window is open: it comes when the window opens and goes when the window is closed. The popover alone brings none | the operator asked for it: the window is then found in the Dock and with Command-Tab, as the window of any app |
| 8 | the design and the look list say so: section 1 of `SPEC.md`, and `docs/look.md` with what iteration 8 looks at | the brief's line changed with this plan, and the design follows it |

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
| D8 | the appearance changes nothing else: no new colour, no new token. Both appearances are whole since iteration 2 | agent |
| D9 | the icon is in the Dock while the window is open, and at no other time. It replaces "no Dock icon" of the brief (A6) and of plan 02 (D6) | operator |
| D10 | a minimised window is open: the icon stays, and a click on it brings the window back. The settings sheet is part of the window. A window on another space is open too | agent |
| D11 | the app still starts without an icon in the Dock: `Info.plist` keeps `LSUIElement`, and the app changes its kind while it runs. It goes through an interface: the app sets the real kind, a test reads a pretend one | agent |
| D12 | a trial, whose window is not seen (`LANTERN_UNSEEN`), shows no icon in the Dock | agent |
| D13 | a click on the icon in the Dock brings the window to the front. The menu that the Dock gives the icon is the system's; its `Quit` ends Lantern as `Quit Lantern` does | agent |
| D14 | while the icon is in the Dock, macOS shows the menu bar of the app: it is the one the app has had since iteration 2, unchanged | agent |
| D15 | what the keys do stays as it is: with the window open, the popover put away leaves the keys with the window; with no window, it gives them back to the app that had them | agent |
| D16 | a line that says why a switch is disabled, `Turned off in System Settings`, has 6 pt under it where a row follows: without them it stood on the hairline over `Appearance`. A sheet with the login turned off is so 45 higher than before, not 39 | agent |
| D17 | in the smallest window, of 440, the sheet with a line of refusal no longer leaves 40 of the window: it leaves 10 with both lines. It stays inside the window, and the list of the folders keeps one row. In any higher window the 40 hold | agent |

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
- The operator asked for the icon in the Dock on 2026-12-30, and chose "while the window is open" over "always"
  and "never". The brief's A6 and the first line of its *Done when* were changed with this plan.
- The bundle has its icon, `Lantern.icns`, since iteration 2: the Dock draws that one.
- The app has a menu bar of its own (`AppMenu.swift`), which macOS has not shown so far, for an app without an icon
  in the Dock shows none.
- Closing the window does not quit the app (section 1): the lantern stays in the menu bar.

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
- After a start the pretend Dock has no icon of Lantern. It has one from the moment the window opens, and none
  from the moment the window is closed. Opened again, it has one again. A test proves each.
- The popover, opened and put away with no window, brings no icon. A minimised window keeps it.
- With a window that is not seen, as a trial has it, the Dock is never asked for an icon.
- The tests of the keys and of the popover from iterations 2 to 7 are green as they are: none is changed to fit the
  icon in the Dock. Those of the sheet's keys have one more stop of Tab, the control of the appearance, as the point
  of the row asks.
- Section 1 of `SPEC.md` says when the icon is in the Dock. `docs/look.md` names what iteration 8 looks at: the
  icon comes and goes with the window, the app is in Command-Tab while it is there, a click on the icon brings the
  window forward, the menu bar of the app, and whether the app in front loses the keys when the icon comes or goes.
- `make check` is green on the MacBook and on GitHub.

## Open

- Whether macOS still colours the menu of the icon by itself when the app holds an appearance. It is seen on the
  real screen in iteration 8; a menu that follows the app is as good as one that follows macOS.
- Whether macOS draws the menu bar of the app at once when the icon comes to the Dock, or only after the app was
  left and entered again. It is seen on the real screen in iteration 8, and a fault there is a finding.
