# Iteration 14 — Accessibility · settled 2026-12-31

**What VoiceOver says and what the keyboard reaches, brought to what the screen shows: the mark of the icon is said,
three things that happen are announced, each control is one element, a project says where it lies, a cut name can be
read whole, the scroll keys follow one rule, and the keyboard is never left nowhere.**

- **Where:** a cloud session, with GitHub's Mac as the compiler. What only VoiceOver on a real screen shows waits for
  the operator: rows of `docs/look.md`, listed under *By the operator*. **Needs on `main`:** 10 to 13.
  **After it:** the iterations of the structure, then the docs.
- **Design:** `docs/design/SPEC.md` sections 3 (the icon and its labels), 5.3 (Disk), 10 (Row, Controls, State mark)
  and 12 (Accessibility). Frames: `disk-scanned` and `disk-not-allowed`, by D6.
- **From:** the review of 2026-12-31 read the whole code along ten lines, and a second reader checked each finding.
  This plan closes the nine of accessibility and the keyboard, R10-1 to R10-9. A finding is *confirmed* when the
  second reader traced it in the code, and *plausible* when the code is as said but only a run shows the effect.
  Files and lines are those of `main` at `7715bde`; iterations 10 to 13 have moved some of them.

## What is made

| | what | why |
|---|---|---|
| 1 | a test reads what VoiceOver is given: the elements of a window with their label, value, kind and actions, and what was announced, from a pretend announcer | rows 2 to 9 are proved by a test, and no test reads this today |
| 2 | the label of the icon in the menu bar says the mark (R10-4) | the one state the icon exists to flag is told by a drawing only |
| 3 | three announcements: a path was copied, a scan that `Rescan` started has ended, a switch of the settings was not changed (R10-2) | each happens in silence today |
| 4 | a switch and a segmented control are one element each for VoiceOver, with its name, its value and its own way to change it, and VoiceOver is there when the keyboard is (R10-3) | the keyboard's stop is hidden behind a switch, and is a second element with no action behind a segmented control |
| 5 | the state mark is not said beside its word (R10-8) | the word of the state always stands beside it |
| 6 | a project in *Dependency folders* says where it lies, to VoiceOver and to the eye (R10-5) | two projects of one name read alike; only a resting pointer shows the path |
| 7 | a name or a path that is cut can be read whole: a tooltip on the names of processes and services, on the command and the file of a service; VoiceOver hears the whole path of a known place (R10-7) | `com.apple.WebKit.WebContent` ends in an ellipsis, and several helpers of one app read alike |
| 8 | one rule for the scroll keys in every view (R10-6) | Page Down does nothing in Services, and Up and Down do nothing on the three buttons of Load |
| 9 | the keyboard goes to the known places when the list of projects empties under it (R10-9) | the ring is gone and Tab starts from nowhere |
| 10 | the design brought along: sections 3, 5.3 and 12 of `SPEC.md`, the frames that show a project, their pictures | the design stays the source of truth |
| 11 | what only VoiceOver on a real screen shows, as rows of `docs/look.md` | a session hears nothing |

Row 1 comes first: rows 3, 4 and 5 stand on it. **R10-1**, a scroll bar that takes room and moves every column, is
mended in iteration 10 as R4-1: nothing of it is made here, and its test stays green through this iteration.

## The findings

### R10-2 · Nothing is ever announced to VoiceOver · confirmed, low

- **Where:** `Sources/LanternLook/DiskPlaces.swift:72-84`, `Sources/LanternLook/DiskView.swift:41-43` and `185-187`,
  `Sources/LanternLook/SettingsView.swift:158` and `327-331`, `Sources/LanternKit/SettingsSession.swift:64-68`,
  `Sources/LanternKit/HogsServices.swift:148`.
- **What is wrong:** no file in `Sources` posts an accessibility announcement; `say` of the app writes to stderr only
  (`Sources/app/main.swift:6-8`).
  - A place in Disk is one element with its buttons as actions. After `Copy path` the action is renamed `Copied` for
    a moment (`DiskPlaces.swift:77`), and the label `row.spoken` does not change. The detail of a service does the
    same with its button (`copyTitle`).
  - The scan's progress is an element `Scan`, `N percent` (`DiskView.swift:185-187`) that goes when the scan ends;
    `Rescan` is enabled again in silence.
  - When macOS refuses a switch of the settings, `click` makes the switch anew with `.id(refusals)`: the control that
    VoiceOver was on is replaced, and no words say why. When the answer of macOS is that the login item needs approval,
    the line `Turned off in System Settings` comes under the switch, also in silence.
- **Must hold after:** one announcement at each of these points, and at no other:
  `Path copied` when a path was put on the clipboard, in Disk and in the detail of a service;
  `Scan finished` when a scan that `Rescan` started has ended;
  `<the row's label> was not changed` when a press left a switch of the settings as it was;
  `<the row's label>: Turned off in System Settings` when a press ended with that line under the switch.

### R10-3 · The keyboard's stop behind a control is hidden, or a second element · plausible, medium

- **Where:** `Sources/LanternLook/SettingsView.swift:149-175` (the three switches), `178-212` (`Appearance`);
  `Sources/LanternLook/ViewContent.swift:169-210` (`HeaderSwitch`: `List`, `Period`, `Sort by`);
  `Sources/LanternLook/Controls.swift:48-62` (`OnOffSwitch`) and `:111` (the label of the AppKit control).
- **What is wrong:** the real controls are `.focusable(false)`, and the keyboard stops at a `Color.clear` behind each.
  - For the three switches that stop is `.accessibilityHidden(true)` (`SettingsView.swift:170`). The comment in the
    same file says that VoiceOver goes where the keyboard is; here it finds nothing. The `Toggle` itself stays a
    labelled switch, which VoiceOver's own keys find and flip.
  - For the segmented controls the stop is a bare element with a label and a value, no kind and no action
    (`SettingsView.swift:205-207`, `ViewContent.swift:202-204`), beside the real `NSSegmentedControl`, which carries
    the same label. Two elements have one name, and the first cannot be changed.
- **Not shown yet:** whether VoiceOver stays silent on Tab at a switch, and whether it lands on the element without
  an action first. `SettingsViewTests.swift:72` checks the label of the AppKit control only; nothing checks the pair.
- **Must hold after:** each of the three switches and of the four segmented controls is one element. It has the
  label of its row or its switch, the value that shows, the kind of a switch or of a thing that is stepped, and an
  action of VoiceOver that does what Space, Left and Right do. With the keyboard at the control, VoiceOver's place
  is that element.

### R10-4 · The mark on the icon is not in what VoiceOver says · confirmed, medium

- **Where:** `Sources/LanternKit/MenuBarIcon.swift:28-35`; drawn in `Sources/LanternLook/IconImage.swift:14-20`; the
  label goes to the status button and the image (`StatusIcon.swift:54`, `IconImage.swift:25`).
- **What is wrong:** `label` switches on `look` alone. With the disk nearly full and the load calm, the icon carries
  its dot, and VoiceOver reads `Lantern, load calm`. Section 12 of `SPEC.md` says that a state is always given by a
  word or a mark as well as a colour, and section 3 makes the dot the sign of *warn*. Two tests hold the omission:
  `Tests/LanternLookTests/StatusIconTests.swift:15-16` shows a marked icon and expects `Lantern, no data yet`, and
  `Tests/LanternKitTests/MenuBarIconTests.swift:127-134` reads the labels with `isMarked` false only.
- **Must hold after:** a marked icon says its look and then `warning`: `Lantern, load calm, warning`, and so for each
  of the four looks. An icon without the mark says what it says today.

### R10-5 · Where a project lies is told only by a tooltip · confirmed, medium

- **Where:** `Sources/LanternLook/DiskProjects.swift:86-107`, `Sources/LanternKit/DiskContentProjects.swift:86-98`,
  `Sources/LanternKit/DiskContentStops.swift:36`.
- **What is wrong:** a row shows `row.name`, the last part of the path, and has the path in `.help(row.path)` alone
  (`DiskProjects.swift:103`). For VoiceOver the row is `row.spoken`, which has no path. A project has no button, and
  Return on it does nothing. Two code folders that each hold a project `web` give two rows that read alike:
  `web, 3 folders, 1.2 GB, last touched ...`. The model expects the case: its order breaks a tie by the path.
- **Must hold after:** `spoken` of a project has its path, after the name. And the eye has it without the pointer:
  see D6.

### R10-6 · The scroll keys differ from view to view · confirmed, low

- **Where:** `Sources/LanternLook/ServicesView.swift:56-70`, `Sources/LanternLook/LoadView.swift:35-44` and `151-159`,
  `Sources/LanternLook/DiskView.swift:124-126` and `139-140`.
- **What is wrong:**
  - Services: `used` takes Up, Down, Return, Space and Escape, and `false` for all else. The view has no
    `keyScrolled`. With the groups unfolded there are about a thousand rows, and the list moves one row a key. No
    test sends a page key to Services, so whether the scroll view takes an unhandled one is not known.
  - Load: only the stop of the chart passes a key on to `scroll.used`. With the keyboard on `Previous peak`,
    `Next peak` or `Clear`, `press` returns `false` for Up, Down and the page keys, and the view does not scroll.
  - Disk: Page Up and Page Down scroll and leave the row that has the keyboard; the next arrow brings that row back
    into sight. This is the design as tested (`Tests/LanternLookTests/DiskWindowTests.swift:253-259`), and no fault.
- **Must hold after:** the rule of D7, in every view.

### R10-7 · Names and paths are cut to one line with nothing that shows the rest · confirmed, low

- **Where:** `Sources/LanternLook/ListRow.swift:203`; the names at `HogList.swift:36`, `ProcessList.swift:37` and
  `ServicesView.swift:204`; the lines of a service's detail at `ServicesView.swift:272-273` and `:307`;
  `Sources/LanternKit/DiskContentPlaces.swift:36-37`, `:57` and `:120-126`.
- **What is wrong:** every row has `.lineLimit(1)`, and the name takes what the fixed columns leave. The only
  tooltips in `Sources` are on a folder of the settings, a part of the disk bar and a project. A process name, a
  service's label, and the command of a service, which is cut at four lines, have none; the two buttons of the
  detail act on the file of the definition, not on the command. The path of a known place is shortened in the model
  to `~/Library/…/com.docker.docker` once it is longer than 32 characters, and that shortened text is what
  `spoken` gives VoiceOver.
- **Not a fault:** the shown path is shortened by the design (section 5.3), and VoiceOver reads a cut `Text` whole.
- **Must hold after:** a pointer that rests on the name of a process, in Hogs and in Load, on the label of a
  service, or on the `Command` or `Defined in` of an opened service shows the whole text. `spoken` of a place has
  its whole path, from `~`, with no ellipsis. What is shown stays shortened.

### R10-8 · The state mark is not hidden where it stands in a combined element · plausible, low

- **Where:** `Sources/LanternLook/StateMark.swift:13-18`; combined at `LoadView.swift:122-129` (the word of a peak),
  `LoadView.swift:170-183` (the large figure) and `DiskBars.swift:41-53` (a key of the disk bar).
- **What is wrong:** `StateMark` is an `Image(systemName:)` that is not hidden from accessibility. The sidebar hides
  it by hand (`SidebarItem.swift:37`), and rows with a label of their own override it, but these three groups merge
  their children and leave it in. VoiceOver may then say the name of the symbol before the word:
  `82.8, <name of the symbol>, overloaded, load now, against 10 cores`.
- **Not shown yet:** whether macOS gives `exclamationmark.circle` and `exclamationmark.triangle.fill` a spoken name
  inside a combined element.
- **Must hold after:** each of the three groups says its texts and nothing else. The mark that stands alone
  (`LoadView.swift:131-133`) keeps its own label, the word of the state.

### R10-9 · The keyboard is left nowhere when the list of projects empties under it · confirmed, low

- **Where:** `Sources/LanternLook/DiskView.swift:63` and `72-83`, `Sources/LanternLook/DiskProjects.swift:38`.
- **What is wrong:** the stop of the projects is one only while `content.projectStops` is not empty, and the `Sort
  by` switch goes with the count. `onChange(of: focus)` returns at once when the focus is nil, and the handler of
  the stops moves `at`, not the focus. So: the keyboard is in the projects or on `Sort by`, a rescan ends and finds
  no dependency folder any more, and the focus is nil: no ring, the arrows do nothing, Tab starts where AppKit
  begins. Load and the settings hand the keyboard on in the same case (`LoadView.swift:64-75`,
  `SettingsView.swift:107-112`).
- **Must hold after:** the keyboard is at the known places, with the ring if the keyboard was in use, and Down goes
  to the next place.

## Decisions

| | decision | by |
|---|---|---|
| D1 | an announcement goes through an interface, as the login items and the Dock do: the app posts the real one, a test reads a pretend one. It is posted whether or not VoiceOver is on: macOS drops it when nobody listens | agent |
| D2 | the words are `Path copied`, `Scan finished`, `<label> was not changed` and `<label>: Turned off in System Settings`. Nothing new is written on the screen: the design has no text for a refusal, and the switch that goes back says it to the eye | agent |
| D3 | `Scan finished` is said for a scan that `Rescan` started, while the window is open, whichever view shows. The scan of the day, which the app starts by itself, ends in silence | agent |
| D4 | a marked icon says `, warning` after its look. The first words of each label stay, so that whatever waits for them in what the app says still finds them | agent |
| D5 | a *plausible* finding, R10-3 and R10-8, is mended only after a test shows it. The test of its *Must hold after* is written first and stays in either case. It fails: the finding is mended. It is green on the code as it is: nothing is changed, and the report names the test. What VoiceOver is given cannot be read in a test at all: the finding is dropped from this iteration, the report says what was tried, and its row of `docs/look.md` stays, so that a fault on the real screen comes back as a finding | agent |
| D6 | How the eye learns where a project lies without the pointer. **Taken:** the path stands after the name in the row, as the path of a known place does: in `type.path`, in `text.secondary`, from `~`, shortened in the middle as a place's, and the first to be cut when the window is narrow. Section 5.3 and the frames `disk-scanned` and `disk-not-allowed` gain it. Not taken: VoiceOver alone gets the path, in `spoken`, and the row stays as drawn. Also not taken: `Show in Finder` and `Copy path` on a project, since `AGENTS.md` names where those buttons stand, and the line under the name, which section 10 keeps empty in this version | operator, 2026-12-31 |
| D7 | one rule for the scroll keys. In a list where the arrows go from row to row, Services and the two lists of Disk, Up and Down move the row, and Page Up and Page Down scroll by what is seen and leave the row; the next arrow brings its row back into sight. Elsewhere, in Processes, Health and Load, Up, Down, Page Up and Page Down scroll, at every stop of the view under the header that does not use the key itself. Disk stays as it is | agent |
| D8 | a tooltip is always there on the texts of row 7, cut or not, as on a folder of the settings. The words are in the content of the view, where a test reads them. Rows of processes stay no stops of the keyboard: it gets no more here than it had | agent |
| D9 | the tooltip of a project stays, with its full path, whatever D6 becomes | agent |
| D10 | no new colour, no new token, no new control | agent |

## Facts

- `AGENTS.md`: the app only reads. An announcement and a tooltip write nothing and start nothing.
- Section 12 of `SPEC.md` names what is read: the labels of the symbol buttons and the switches, the sentences of the
  charts and of the disk bar. It has no word on announcements, on the scroll keys or on tooltips; section 3 has the
  four labels of the icon, without the mark.
- VoiceOver follows the keyboard inside the lists that are one stop: the popover, Services, Disk
  (`AccessibilityFocusState`). The switches and segmented controls do not have this.
- A known place shows its name and, after it, its path in `type.path` and `text.secondary`, cut in the middle
  (`DiskPlaces.swift:96-104`). A project row is flush: it has no slot at its right and nothing to press.
- The frames that show rows of projects are `disk-scanned` and `disk-not-allowed`, dark and light. Their names are
  sample data: `harbour`, `Northwind`, `atlas`, `Coursework`.
- The window tests are the suite `OnScreen`; they run on GitHub only, where `CI` is set. They send keys to a window
  that is not seen and wait for what they need, as `DiskWindowTests.swift:240-262` does with the page keys.
- The tests that read an accessibility label today read it from an AppKit control or from an image. None reads an
  element of SwiftUI.
- `docs/look.md`, *Only a real screen shows*, is a table of `do` and `see`. It has rows with VoiceOver on from
  iterations 2 to 7.
- The first words of the icon's label are what `make trial` waits for in what the app says (`Makefile`, `trial`).
- After iteration 10 the load is *overloaded* above 13 times the cores, so the mark beside the figure of Load is
  rare on the operator's Mac.

## Done when

- A test reads the elements of the window, of the settings sheet and of the popover with label, value, kind and
  actions, and reads what a pretend announcer was given. Where it cannot, D5 says what follows.
- The icon with the mark says `Lantern, load calm, warning`, `Lantern, load busy, warning`,
  `Lantern, overloaded, warning` and `Lantern, no data yet, warning`; without it, the four labels of before. The
  status button and its image have the same words. The two tests that held the omission say the new words.
- `Copy path` on a place of Disk, by its action and by its symbol, gives the announcer `Path copied` once; so does
  `Copy path` in the detail of a service. `Show in Finder` gives it nothing.
- A scan that `Rescan` started gives `Scan finished` once, when it ends. A scan of the day gives nothing. A test
  proves both on a pretend Mac.
- A press on `Start at login` that the pretend macOS refuses gives `Start at login was not changed`; one that ends
  with the line under the switch gives `Start at login: Turned off in System Settings`. A press that is taken gives
  nothing.
- R10-3, by D5: in the settings sheet each of `Start at login`, `Sustained overload`, `Health warning` and
  `Appearance` is found once among the elements, and so are `List` and `Period` in Hogs and `Sort by` in Disk. A
  switch has the value on or off and the kind of a switch; a segmented control has the name of its choice as value
  and can be stepped. The action of the element changes what Space, Left or Right change. After Tab to each, the
  element that has the keyboard is that one.
- R10-8, by D5: the figure of Load at *overloaded* is `82.8, overloaded, load now, against 10 cores`, with the
  figures of its scene; the word of a peak is `overloaded`; a key of the disk bar with a state is its title, its
  size and its word. None has a word of a symbol.
- `spoken` of a project is its name, its path, and then what it says today. Two projects of one name in two code
  folders have two different sentences.
- D6: a row of a project shows its path after its name; in the smallest
  window the name is whole and the path is cut; `disk-scanned` and `disk-not-allowed`, dark and light, have a frame
  with the paths and a picture that the reviewer finds equal on size, tokens, text and positions.
- The content of Hogs, of Load and of the services has the whole text for each tooltip of row 7, and a window test
  finds it on the element. `spoken` of Docker's place has `~/Library/Containers/com.docker.docker`; what the row
  shows is still `~/Library/…/com.docker.docker`.
- Services with more rows than the window shows: Page Down moves the list by about what is seen, Page Up brings it
  back, the row with the keyboard is the same after both, and Down then brings that row into sight. A window test
  proves it.
- Load with a peak chosen and more than the window shows: with the keyboard on `Next peak`, Down and Page Down
  scroll the view, and Space still goes to the next peak. A window test proves it.
- The tests of the keys from iterations 2 to 9 are green as they are, the page keys of Disk among them.
- Disk with one project, the keyboard in the projects: a rescan that finds none leaves the keyboard at the known
  places, and Down moves to the second place. The same with the keyboard on `Sort by`. A window test proves both.
- The test of iteration 10 that holds the columns still is green: nothing here moves a column when a scroll bar
  takes room.
- Section 3 of `SPEC.md` has the label of a marked icon. Section 12 has the announcements with their words, the rule
  of the scroll keys, and what has a tooltip. Section 5.3 has D6.
- `docs/look.md` has the rows of *By the operator*.
- GitHub's run on the last commit of the branch is green.

## By the operator

With VoiceOver on, about 20 minutes. The iteration writes these as rows of `docs/look.md`, *Only a real screen
shows*; no session can hear them.

| | do | hear |
|---|---|---|
| 1 | Put VoiceOver on Lantern's icon in the menu bar while it carries its dot | the look, then `warning`; without the dot, the look alone |
| 2 | In Disk, on a known place, run the action `Copy path` | `Path copied` |
| 3 | In Hogs, `Services`, open a service and press `Copy path` | `Path copied` |
| 4 | In Disk, press `Rescan`, and go on to another view | `Scan finished` when it ends, once |
| 5 | Open Settings and press Tab through the three switches; press Space on one | at each, its name and `on` or `off`; after Space, the new value |
| 6 | With VoiceOver's own keys, go through the settings sheet, the header of Hogs and the heading of *Dependency folders* | `Appearance`, `List`, `Period` and `Sort by` once each, not twice; each can be changed from there |
| 7 | In Disk, go down the list of *Dependency folders* | each project with its path, so that two of one name differ |
| 8 | In Disk, go to a place with a long path, as Docker's | the whole path, with nothing left out in the middle |
| 9 | Where a mark stands beside a word, as beside the state of the disk in the key of the bar | the word once, and no name of a symbol before it |

## Open

- Whether a test on GitHub's Mac can read the elements that SwiftUI gives VoiceOver from a window that is not seen.
  If not, rows 4 and 5 fall to D5, the words of rows 2, 6 and 7 are still proved in the content, and row 3 by the
  pretend announcer.
- A refusal of `Start at login` by macOS cannot be made at will on the real Mac: its announcement is proved on the
  pretend system only.
- Row 1 of *By the operator* needs a view at *warn*, and row 9 a state with a mark. On a Mac that is well neither
  shows; the tests are then the proof, and the rows wait for the day one does.
- What the review left unjudged here, since the design decides it: all type has fixed sizes and cannot follow a
  larger text size; `chart.soft` stays near 2:1; a row chart of Hogs has one label and its bars are not read.
