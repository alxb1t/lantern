# The look

**The four questions of the look that the design left untested (`docs/design/SPEC.md`, section 14, tests 5 to 8), and
what only a real screen shows.** What the probe and the tests saw: `docs/sources.md`, *The look*.

*Picture* means `make pictures`: a view drawn in a window that is never shown. *Test on GitHub's Mac* means a test on
a window of a Mac that nobody looks at. *Not seen* means that neither can tell.

## Tests 5 to 8

| test | answer | how it was tried, and where |
|---|---|---|
| **5**, an own ground for the popover | **Yes.** With `hasFullSizeContent` the ground fills the window, also under the arrow. The arrow is the system's and stays | Test on GitHub's Mac: `itHasItsOwnGroundUpToItsEdge` reads the colour back at the top edge |
| **5**, the outline round the popover | **Not known** | Not seen. Where macOS draws none, the design asks for a 1 pt line in `panel.edge` |
| **5**, an own ground for the sidebar | **Not with the system's list.** It takes the ground, but draws the chosen item in a colour of its own, black in the picture, and stands the items further apart. So the app draws the sidebar, as section 10 says | Test on GitHub's Mac, and its picture. The sidebar that is built: `theGroundsAreThoseOfTheDesign`, and the `load-*` pictures |
| **5**, an own ground for the settings sheet | **Yes.** The sheet is a window of its own with a full-size content view, and its view draws `ground.popover` up to the edge | Test on GitHub's Mac: `theSheetHasItsOwnGroundUpToItsEdge` reads the colour back at the top and the bottom edge |
| **5**, the outline and the shadow of the sheet | **Left to the system**, as section 7 has it: the app draws neither. Whether macOS keeps them with this ground is not known | Not seen: a window that nobody looks at gets none. The pictures `settings*` have the dimming and the corner of the frames, drawn by `make pictures`, and no outline |
| **6**, the segmented control on the blue ground | **Not known.** It is the system's, in a small AppKit wrapper so that the click that brings the window to the front takes it (`Controls.swift`) | Picture `component-controls`, where it is drawn as in a window that is not in front. Not seen on a screen |
| **7**, `control.fill` on the switch and the prominent button | **Not known.** The code asks for the tint (`ControlLook.tint`); whether macOS takes it, with a white knob and label, no picture tells: both come out grey. A switch that keeps the accent of the system is left so | Probe and picture `component-controls`. Not seen on a screen |
| **8**, the three buttons on a window without a title bar | **Yes.** They stay 18 pt from the top and the left, on the sidebar, after a resize, a move and a new layout, because the app places them again after each layout | Test: `theThreeButtonsStandOnTheSidebar18PointsFromTheTop`, on GitHub's Mac; `make check` on the operator's Mac runs it too. Over the whole screen and back: not seen |

## Only a real screen shows

Iteration 8 goes through this list with the operator. A switch, a segmented control, a prominent button and a row of a
list come to the screen with iterations 3 to 7.

| do | see |
|---|---|
| Click the icon, then click the desktop or another app | The popover opens under the icon, which is lit by the system's highlight, and closes |
| Open the popover, and use the arrows, Tab, Return and Escape | It has the keyboard: the ring moves, Return opens the view, Escape closes |
| Look at the popover's edge in dark and in light | Arrow, outline and shadow; one ground up to the edge |
| Open Load, with more than a screenful of processes, and turn VoiceOver on | The view scrolls under the header; the chart is read as one sentence, and each peak's number by itself |
| In Load, move the pointer over the chart, then click a peak's number, a bar, and right of the plot | A dashed rule with the time and the load follows the pointer and can be read over the bars; the peak or the bar is chosen; right of the plot nothing happens |
| Tab from the sidebar to the chart and on; use Left, Right, Space, Return and Escape | The ring is on the chart, then on `‹`, `›` and `Clear`, and only for the keyboard; a dimmed button is passed over; Escape clears from wherever the keyboard is |
| With the keyboard on the chart, choose a peak in the smallest window, then press Down, Up, Page Down and Page Up | The view scrolls by three rows, or by what is seen, and stops at both ends; each row of both lists can be reached; holding a key goes on |
| With the keyboard on `›`, press Space until there is no later peak; the same with `‹` | The ring goes to the chart as the button is dimmed, and Left, Right and Tab work on from there |
| Make the window as small as it goes, with a peak chosen and the clock at 12 hours | The time, the detail and the three buttons are whole; the word `overloaded` may be gone and its mark stays, which VoiceOver names |
| Look at `‹` or `›` where there is no peak to go to | Dimmed once, and not so faint that it is lost |
| With VoiceOver on, choose a peak, then step the chart up and down | The value of the chart is the line of the choice; a step reads each bar; a peak's number is a button |
| Right-click the icon; choose `Quit Lantern`. Start again, press Command-Q with the popover or the window open | The menu has two entries; both ways end the app |
| Log out while the app runs | macOS does not wait for it |
| Open the window from a row, from the icon's menu and by a second start | It comes in front each time |
| Point at the window's three buttons; fill the screen and come back | Their colours and signs; they stand on the sidebar again |
| Close the window | Which app has the keyboard then |
| Type in another app, click the lantern, then press Escape or click the lantern again; do the same by a right-click and close the menu; type on | The keys reach the other app again, with no click there |
| Type in another app, click the lantern, then click another icon in the menu bar, or open Spotlight; put that away and type on | Whether the keys reach the other app: the popover closes as for a click in another app, and Lantern does not give the keyboard back |
| With the window open behind another app, click the lantern | Whether the window comes in front too: macOS may bring it with the popover |
| The same, then press Escape; do it also with the window on another space | Where the keys go: Lantern keeps them for a window that is open and not in the Dock, also one that is not in front. To hide the app then would take that window away until the next click on the lantern |
| Minimise the window, type in another app, click the lantern, press Escape; then click the window in the Dock | The keys reach the other app again; the window is still in the Dock, and comes back from there |
| Point at, press and Tab to the sidebar, the popover's rows and its footer | Hover, press and the focus ring |
| Turn VoiceOver on, open the popover and the window | The line of words is read first; each row, item and symbol button has its words |
| Turn *Reduce motion* on, then unplug the Mac | The lantern dims at once; without it, over 1.2 s |
| Change between light and dark, and turn *Increase contrast* on | All follows; the hairlines grow stronger |
| Cover the window wholly, and watch the app's CPU | It falls to what it is with the window closed |
| Measure the CPU with nothing open, with the popover and with the window | The app's cost, also that of keeping App Nap away |
| With another app in front, open Hogs behind it and click `Services`, `Processes`, `7 days`; then Tab from the sidebar on, and use Left, Right, Up and Down | Each switch takes its first click; the ring is on the list switch, on the period switch and inside the list, and only for the keyboard; VoiceOver names the switches `List` and `Period`, and reads the chart of a row as `CPU use by hour` or `by 8 hours` |
| In Hogs, Services: open a service, press `Show in Finder`, then `Copy path` and paste; unfold *Apple* and press `Show … more`; scroll all of it, and walk it with Up, Down, Return and Escape | Finder shows the file and the path is pasted; the button reads `Copied` for 2 seconds; a thousand rows scroll without a halt, the row with the keyboard stays in sight, and the ring is inside its edge |
| With VoiceOver on, step through the list of services | A row is one element with its state in words, says whether it is opened, and opens by a press; a group says whether it is unfolded. With the arrows of the keyboard, VoiceOver goes along from row to row and says each |
| Where a switch, a segmented control or a prominent button stands | Tests 6 and 7: the fill, the white knob and label, and the control on the blue |
| In Disk, press `Rescan`, or open Disk while a scan runs (a real scan is first run in iteration 8, and this and the rows on a scan are looked at then) | The symbol of the place being read turns once in 1.6 s, evenly and round its middle; the line grows in 0.3 s with each place; `Rescan` is dimmed. Tab still comes to it, Space does nothing there, and the keyboard stays |
| The same with *Reduce motion* on | The symbol stands still and the line moves in steps |
| Let Lantern want to send its first notification (a load above the cores for 5 minutes, or a value at *warn*), and leave the question of macOS open for a while before answering | macOS asks then and not at the first start; meanwhile the app goes on as before and can be quit; after *Allow* the notification comes, with the figures of that moment, without a sound and without buttons, also with the window in front |
| Click the overload notification with the window closed, then on another view, then with the app quit | The window comes in front on Load with that peak selected; a start by the click does the same. A click on a health notification opens Health |
| Cover or close the window while a scan runs, and watch the app's CPU | The turning symbol adds nothing |
| Point at a part of the lower bar, then at a row of the known places | Both light up each time, the part with `accent` text, and the row shows its two symbols; a part without a name shows it with the size in a tooltip; a project shows its path |
| In Disk, press `Show in Finder` and `Copy path` on a row, and `Open System Settings` where a folder is not allowed; do each also with another app in front | Finder shows the folder, the path is pasted and the symbol is a checkmark for 2 seconds, and System Settings opens at Files and Folders (a place that is not allowed is there after a real scan: iteration 8). Whether each takes its first click with another app in front: the two symbols of a row are drawn only under the pointer, and macOS may tell a window that is not in front nothing of it |
| Look at `Rescan`, `Sort by`, `Open System Settings` and `Settings` of the empty list in dark and in light | The system's controls, legible on the ground, and the dimmed one not lost |
| In Disk, Tab from the sidebar on; use Up, Down, Left, Right, Return and Space, also with a window as small as it goes | The ring is on `Rescan`, on a row and its symbol, on `Sort by` and on the projects, only for the keyboard; the row with the keyboard stays in sight, and so does what Tab comes to. Up at the first place goes to the top, and Page Up and Page Down scroll |
| With VoiceOver on, go through Disk | The bar is one sentence; each row is one sentence, with `Show in Finder` and `Copy path` as its actions. With the arrows and with Tab, VoiceOver goes along, also after `Show … more` |
| In Disk, press `Rescan`, look at Load and come back while it runs; then close the window and open it again | The view shows the scan further on, or done: it never stopped. |
| Press `Open System Settings`, allow the folder there and come back to Lantern, also after first coming back without allowing it (needs a place that a real scan was refused: iteration 8) | The row loses its lock and gets its size, without `Rescan` |
| Open Health with the window as small as it goes; Tab from the sidebar on, and use Up, Down, Page Up and Page Down | The ring is round the view, only for the keyboard, and the view scrolls to both ends; in a wider window nothing moves |
| Widen and narrow the window on Health | A unit goes under its figure only where the two do not fit beside each other; no words stand over each other, and no panel is cut |
| Look at the edges of a panel at *watch* and at *warn* in dark and in light | Both are told from the plain edge, and the mark and the word stand on the panel as well |
| With VoiceOver on, go through Health | Each row is one element, with name, state, value and line; its trend is the next, read as one sentence; the crashes have no state |
| Open the settings from the sidebar, the popover, Command-comma and Disk's empty list, in dark and in light; also with the window closed | The sheet comes down over the window, which is dimmed; its corners, outline and shadow are the system's, and its ground goes up to the edge |
| Look at the switches, `Add folder` and `Done` in the sheet | Tests 6 and 7: the switches and `Done` in `control.fill`, with a white knob and label |
| In the sheet, Tab and Shift-Tab; use Space; press Return, and in another opening Escape | No ring at first; then it goes round the switches, the control of `Appearance` after `Start at login`, the minus buttons, `Add folder` and `Done`, and only for the keyboard; Space presses; Return and Escape close |
| With VoiceOver on, go through the sheet | The title and the two headings are headings; each switch has its label; the control of the appearance is named `Appearance` and says what is chosen; each minus says `Remove` and its folder |
| Press `Add folder`; choose two folders, then open it again and cancel; quit Lantern while it is there | The chooser of macOS comes down over the sheet and takes its first click; the folders are in the list, and Disk says that they are not read yet; the app ends |
| Quit Lantern with the sheet open, by Command-Q, the icon's menu and a logout | It ends each time |
| Close and minimise the window while the sheet is open | macOS refuses the close by the button; nothing is left over |
| Make the window as small as it goes, with many folders | The list scrolls, and `Done` stays in sight |
| Turn Lantern's notifications off in System Settings, and come back to the open sheet; then on again (needs a first real notification: iteration 8) | Both switches are dimmed with `Turned off in System Settings` below them, and then work again |
| In System Settings, take Lantern out of the login items with the minus; then start it again by hand (iteration 8) | `Start at login` shows off, and Lantern adds itself again at that start (plan 07, D1). To keep it out, turn it off in System Settings instead of taking it out, or press `Start at login` in Lantern on and off again. Which state macOS gives after the minus is not known |
| Press `Start at login` where macOS refuses it (seen only if a signature ad hoc is refused: iteration 8) | The switch stays as things are, and standard error says why |
| With macOS in dark, open the settings and choose `Light`, `Dark` and `Auto` in turn, with the popover opened after each; then set macOS to light and do the same (plan 09) | With `Light` the window, the sheet and the popover are light, and with `Dark` dark, at once and whatever macOS is set to. With `Auto` they follow macOS, also when macOS changes while Lantern runs |
| Choose `Light` under a dark macOS, quit Lantern and start it again; then the same with `Dark` under a light macOS | The choice holds from the first look of the popover and of the window, with no moment in the appearance of macOS |
| In each of the three choices, under macOS in light and in dark, look at the icon in the menu bar with the three looks of the load and with the mark, and right-click it | The icon is coloured for the bar as that of any other app, and never for Lantern's choice: under `Light` on a dark bar it stays light. Whether its menu follows macOS or the app is not known, and either is good (plan 09, *Open*) |
| Look at the control of `Appearance` in dark and in light; click a segment with another app in front; Tab to it, and use Left, Right and Space | Test 6: the control on the ground of the sheet, with the chosen part told from the other two. It takes its first click, and the keyboard goes along without a ring; with Tab the ring is round it; Left and Right choose and stay at `Auto` and at `Dark`; Space changes nothing |
| With `Light` chosen, and then with `Dark`, turn *Increase contrast* on in System Settings and off again while the window is open | The hairlines and the edges of the panels grow stronger and go back, and light stays light and dark dark. No test shows these colours: while *Increase contrast* is off, macOS gives the plain appearance to whoever asks for one of high contrast |
| With `Light` chosen under a dark macOS, press `Add folder`; let a notification come | Whether the folder chooser comes down light as the sheet or dark as macOS: either is good. The notification is drawn by macOS, in its own appearance |
| Turn Lantern out of the login items in System Settings and open the sheet (iteration 8) | `Start at login` is off and dimmed, with `Turned off in System Settings` and 6 points under it before the hairline over `Appearance`: the words do not stand on the line. The keyboard is on the control of `Appearance` at first, without a ring |
| Open the window from a row of the popover, from the icon's menu and by a second start; close it by its red button and by Command-W; open it again (plan 09, D9) | The app icon, the lantern alone, comes to the Dock as the window opens and goes as it closes, each time. After a start, and with the popover opened and put away, there is none |
| With the window open, press Command-Tab; minimise the window; move it to another space and leave that space | Lantern is among the apps of Command-Tab while its icon is in the Dock, and not after the window is closed. The icon stays for a minimised window and for one on another space |
| With the window behind another app, and then minimised, click the app icon in the Dock | The window comes to the front each time, also out of the Dock |
| Minimise the window, type in another app, click the lantern and press Escape | The keys reach the other app again, and the app icon stays in the Dock with the window |
| Open the window and look at the menu bar; choose `Settings…`, a view, `Close` and `Minimize` there; then leave Lantern and come back | The menu bar of the app, `Lantern`, `View` and `Window`, as it has been since iteration 2, and each entry does its work. Whether macOS draws it at once when the icon comes to the Dock, or only after the app was left and entered again, is not known (plan 09, *Open*): a fault there is a finding |
| Type in another app, click the lantern, open the window from a row and close it again; type on. Then type in another app and close Lantern's window behind it by its red button, without bringing it forward; type on | Whether the app in front loses the keys when the icon comes to the Dock or goes: not known. After the first, which app has the keyboard, and whose menu bar is shown; after the second, the keys still reach the other app |
| Right-click the app icon in the Dock and choose `Quit`; start again, open the settings and do the same | The menu is the system's, and Lantern ends as with `Quit Lantern`. With the sheet open macOS may not ask the app at all: a Lantern that stays is a finding |
| Run `make trial`, and watch the Dock | No icon comes: the window of a trial is not seen (plan 09, D12) |
