# Iteration 7 — Quiet · settled 2026-12-27

**What makes Lantern stay quiet and stay on: the two notifications, the settings sheet, the start at login, and the
checks across the whole app for on battery, the mark and no data. After it the app is complete.**

- **Where:** a cloud session, with GitHub's Mac as the compiler. The points that name the operator's Mac wait
  for the Mac pass (`docs/mac-pass.md`). **Needs on `main`:** 0 to 6. **After it:** 8, which is done with the operator.
- **Design:** `docs/design/SPEC.md` sections 6 (notifications), 7 (settings), 8 (the schedule and "no data"), 3
  (the mark), 10 (Controls), 15 (the drawing in Settings). Frames: `notifications`, `settings`,
  `settings-off-and-empty`, `popover-on-battery`, `load-on-battery`, `popover-no-data`, `load-no-data`.

## What is made

| | what | why |
|---|---|---|
| 1 | the overload notification, with D2; a click opens the window on Load with that peak selected | one word for an overload, not a stream |
| 2 | the health notification: once for a value that moves to *warn*, until it has been *ok* or *watch* again; a click opens Health. Five of the six texts of section 6: Crashes has no state, so none is sent for it (plan 01, D17) | a slow fault is not missed |
| 3 | the settings sheet: `Start at login`, the two switches of the notifications, the code folders with `Add folder` and the minus, `Done` | the few things the operator may change |
| 4 | start at login, with D1 | always on, and never from a build folder |
| 5 | checks across the whole app: on a pretend battery; with a *warn* in each view in turn; with no data | each was built view by view; here they are proven together |
| 6 | the cost of the finished app, with `make cost` | the limit of plan 01 holds with every view built |
| 7 | the sheet's part of test 5 of section 14, added to `docs/look.md` | plan 02 left it for here |

## Decisions

| | decision | by |
|---|---|---|
| D1 | `Start at login` is on from the first start. The app then adds itself to the login items, and takes itself out when the switch goes off. It is the one thing Lantern sets on the Mac. It registers only when it runs from an Applications folder: a copy in the build folder never does | operator |
| D2 | the overload notification keeps the design's rule: sent when the load has stayed above the cores for 5 minutes; not again for the same peak; at most one an hour | operator |
| D3 | the settings are kept in a file in Lantern's own folder, not in the system's preferences. With `LANTERN_FOLDER` set, a session never touches the operator's settings | agent |
| D4 | notifications go through an interface. Tests send to a pretend centre. No session lets the real app reach the system's permission prompt: the real centre is first reached in iteration 8 | agent |
| D5 | the permission to notify is asked at the first moment a notification would be sent, as section 6 says. Refused, nothing is sent and nothing is asked again; the switches then show `Turned off in System Settings` | agent |
| D6 | `Add folder` opens the system's folder chooser. A folder removed from the list is taken out of the list only; its scan results leave the record, and nothing on disk is touched | agent |
| D7 | a folder added is read at the next scan. The view says `Rescan` is the way to see it at once | agent |
| D8 | the hour of "at most one an hour" is 60 minutes from the last overload notification, by the engine's clock | agent |
| D9 | notifications carry no sound and no buttons. A health notification names the figures of the moment, in the texts of section 6; the Memory text reads the swap, as the design has it | agent |
| D10 | the settings button of the popover and Command-comma now open the sheet, in place of the empty window of plan 02 (D12); so does the `Settings` button of Disk's empty list | agent |
| D11 | where the sheet does not take its own ground or loses the system's outline, it keeps the system's, as section 14 says | agent |
| D12 | each frame has a pretend state with its figures; the pictures of the two notifications show their texts only, since macOS draws the rest | agent |

## Facts

- Section 6: standard notifications, without a sound and without buttons; the titles and texts of both kinds.
- Section 7: the sheet is 420 wide on `ground.popover`; the defaults are on, on, on, and no folder. Plan 05 (D2)
  sets the code folders found at the first start, so the list is not empty on the operator's Mac.
- Section 8: the schedule on battery, and "no data" after three missed readings of the load.
- Plan 06 (D1): the battery is *warn* when macOS no longer calls its condition Normal, which is when
  `Battery: service recommended` is sent.
- `AGENTS.md`: a session never installs the app, registers it at login or answers a permission prompt.
- macOS tells the user once when an app adds itself to the login items.
- The operator's measured build held the load near 19 for about a quarter of an hour.

## Done when

- A pretend overload of 16 minutes sends one notification, 5 minutes after it began, with the load, the cores and
  the heaviest process. A second peak 30 minutes later sends none; one 70 minutes later sends one.
- A pretend battery that asks for service sends one notification. It sends no second until the value has been *ok*
  again and turned *warn* once more.
- A click on the overload notification opens the window on Load with that peak selected; on a health notification,
  on Health.
- With a switch off, its kind is not sent. With notifications refused by the pretend system, both switches are
  disabled and the line `Turned off in System Settings` stands below them.
- A folder added shows in Disk after the next scan. A removed one is gone from Disk at once, and a test proves that
  nothing on disk was touched.
- Started from the build folder, the app registers nothing at login: a test proves it on a pretend registry, and
  the report says that the real login items were not touched.
- On a pretend battery the popover and every view show the dim lantern, `on battery` in the read time, and the
  5-minute schedule; no daily scan starts.
- With a *warn* in Hogs, in Disk and in Health in turn, the icon carries the mark and the line counts the views.
- With no data, the lantern is out everywhere, and the sidebar shows no marks.
- `make cost` is green on the operator's Mac with every view built. The output is in the report.
- Each of `settings`, `settings-off-and-empty` and `notifications`, dark and light, has a picture the reviewer
  finds equal on size, tokens, text and positions.
- `make check` is green here and on GitHub.

## Open

- Whether an app signed ad hoc is accepted as a login item on the target macOS. It is tried in iteration 8; if
  macOS refuses, the operator is told, and signing with an own certificate is the way on.
