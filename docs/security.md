# Security

**Lantern reads the Mac, writes in one folder of its own, starts three system tools and opens no network connection.**
Each claim below names a test or a file that shows it, in the column *shown by*. The tests that read the sources look
for the usual names of a thing: they are nets against a slip, not proof against a call that is hidden on purpose.

## The promise

| claim | shown by |
|---|---|
| no network connection: the sources name none of the usual ways to one | `nothingOpensAConnection` |
| no code from others is linked; SQLite and the frameworks are the system's | `Package.swift` |
| what is written goes into the data folder, and nowhere else | `nothingButTheRecordWrites`, `theEngineWritesInItsOwnFolderAlone`, `theRealWalkOfAScanChangesNothingOutsideItsOwnFolder` |
| no control deletes a file or clears anything away | `nothingButTheRecordWrites` |
| no control quits another program or stops a service; `Quit Lantern` ends Lantern itself | `nothingEndsAnotherProgram`, `eachToolIsRunWithFixedArguments` |
| a code folder that is removed in Settings leaves the list and the record; the folder stays as it was | `aCodeFolderThatIsRemovedStaysOnTheDiskAsItWas` |
| no password is asked for, and Lantern asks for no rights of an administrator | `nothingButTheRunnerStartsAProcess` |

`ps` is the system's own and runs as root by itself; Lantern gives it no more than its fixed arguments.

## What is read

Each value, its reader and what stands in its place are in [readings.md](readings.md).

| what | how | shown by |
|---|---|---|
| the load, the memory, the heat, the power, the disk | the system's own interfaces | `Sources/LanternKit/Mac/Mac.swift` |
| the battery, the SSD | `system_profiler`, the IOKit registry, the drive's page on health | `Sources/LanternKit/Mac/Battery.swift`, `Sources/LanternKit/Mac/Drive.swift` |
| the degrees | the System Management Controller, which Apple does not document; it is only read | `Sources/LanternKit/Mac/AppleSMC.swift` |
| every process: name, path, CPU time, memory | `ps` | `Sources/LanternKit/Mac/Processes.swift` |
| the services | launchd's job dictionaries, `launchctl print` | `Sources/LanternKit/Mac/Services.swift`, `Sources/LanternKit/Mac/ServiceDetail.swift` |
| the files that define services, and who signed their programs | as property lists; the code-signing interface | `Sources/LanternKit/Mac/ServiceDefinitionReader.swift`, `Sources/LanternKit/Mac/SecuritySignatureReader.swift` |
| crash reports | the first line of each `.ips` file of the last 30 days | `aReportThatWasLastChangedMoreThan30DaysAgoIsNotOpened` |
| folders, by a scan | names, sizes and dates; no file is opened | `aFileIsCountedWithoutBeingOpened` |
| programs and definitions in folders that macOS guards | they are not opened | `aDefinitionInAGuardedFolderIsNotOpened`, `aLinkIntoAGuardedFolderIsNotFollowed` |

## What is written

The data folder is `~/Library/Application Support/io.github.alxb1t.lantern/`. The folder and the files that Lantern
makes are for the user alone. Nothing is encrypted.

| file | what is in it | how long | shown by |
|---|---|---|---|
| `lantern.db` | the record: load, names of processes and apps, services and their states, health, the last scan with its paths, sent notifications | see below | `Sources/LanternKit/Record/Record.swift` |
| `lantern.db-wal` | what is new in the record and not yet moved into it | until it is moved | `Sources/LanternKit/Record/Record.swift` |
| `lantern.db-journal` | only while a record is made, or gets the tables of a new version | a moment | `Sources/LanternKit/Record/Record.swift` |
| `settings.json` | start at login, the appearance, the two kinds of notifications, the paths of the code folders | until changed | `Sources/LanternKit/Record/Settings.swift` |
| `window.json` | where the window stood, its size and its view | until changed | `Sources/LanternKit/Record/WindowMemory.swift` |
| `lock` | nothing; a running Lantern holds a lock on it | stays | `theLockIsAFileInTheDataFolderForTheUserAlone` |

There is no `lantern.db-shm`: the record is opened with an exclusive lock.

| claim about the files | shown by |
|---|---|
| the folder has the rights `700`, the record and the settings `600` | `theEngineWritesInItsOwnFolderAlone`, `Sources/LanternKit/Record/DataFolder.swift` |
| rows of load and processes, sleeps and changes of state are kept 30 days; the health is kept for good | `Sources/LanternKit/Record/Record.swift` |
| the name of a crashed program is taken out after 30 days; the count stays | `aCrashOfMoreThan30DaysAgoHasItsCountAndNoName` |
| what is deleted from the record is overwritten | `whatTheRecordDeletesIsOverwritten` |
| a folder given for a trial that holds somebody else's files is refused, and nothing is written there | `aFolderWithSomebodyElsesFilesIsRefused` |
| the released app ignores the variables that name another folder or hide the window | `theReleasedAppIgnoresTheVariablesOfTheTrials` |

The app also says lines on its standard error, such as what the icon shows and why a file could not be written
(`Sources/app/main.swift`). It uses no system log and no preferences of its own (`nothingButTheRecordWrites`).

### What macOS writes on the app's behalf

| what | where | shown by |
|---|---|---|
| the place of the icon in the menu bar | the app's preferences, `io.github.alxb1t.lantern` | `Sources/LanternLook/MenuBar/StatusIcon.swift` |
| what the system's folder panel remembers, such as the folder it was in last | the app's preferences | `Sources/LanternOutside/MacFolderChooser.swift` |
| the login item | the login items of macOS | `Sources/LanternOutside/MacLoginItems.swift` |
| whether Lantern may notify, and which folders it may read | the settings of macOS, under Notifications and under Privacy & Security | `Sources/LanternOutside/MacNoticeCenter.swift` |

## What is started

Three system tools, read-only, each by its full path with fixed arguments.

| command | shown by |
|---|---|
| `/bin/ps -axww -o pid=,ppid=,uid=,rss=,time=,comm=` | `eachToolIsRunWithFixedArguments` |
| `/bin/launchctl print <domain>` and `print <domain>/<label>` | `eachToolIsRunWithFixedArguments` |
| `/usr/sbin/system_profiler SPPowerDataType -json` and `SPNVMeDataType -json` | `eachToolIsRunWithFixedArguments` |

| claim | shown by |
|---|---|
| the three are a closed set; a caller chooses a question, never a program or its arguments | `theThreeToolsAreAClosedSet`, `Sources/LanternKit/Mac/SystemTool.swift` |
| one place starts a process; `make peak`, no part of the app, starts its own busy loops | `nothingButTheRunnerStartsAProcess` |
| no shell: a tool gets its arguments as they are | `aToolGetsItsArgumentsAsTheyAreWithoutAShell` |
| one language, so that a figure is read as it was written | `aToolWritesInOneLanguageWhateverTheMacIsSetTo` |
| a late tool is stopped, with all that it started | `aLateToolIsStoppedWithAllThatItStarted` |
| a tool that writes more than 4 MB is stopped | `aToolMayWriteSoMuchAndNotMore` |

## What acts outside the app

All of it is in `Sources/LanternOutside/`, but for the watch for a click in another app, which is the popover's, and
none of it changes a file of the user's. A test holds the names of Finder, the clipboard, the login items,
notifications, the folder panel and the Dock to that folder (`whatActsOutsideIsNamedInItsLibraryAlone`).

| what | what it does | shown by |
|---|---|---|
| the login item | Lantern's own entry, and only for an app that runs from an Applications folder | `theFirstStartFromAnApplicationsFolderAddsTheApp`, `fromABuildFolderNothingIsRegistered` |
| notifications | a title and a text, which can name the heaviest process; no sound, no button | `Sources/LanternOutside/MacNoticeCenter.swift`, `aLongNameIsCutInTheNotificationOfAnOverload` |
| `Show in Finder` | opens a Finder window on a file or folder | `Sources/LanternOutside/MacFileActions.swift` |
| `Copy path` | puts a path on the clipboard | `Sources/LanternOutside/MacFileActions.swift` |
| `Open System Settings` | opens Privacy & Security | `Sources/LanternOutside/MacFileActions.swift` |
| the port of the one copy | a second start asks the running app to open its window; the question carries no data | `Sources/LanternOutside/OneCopy.swift`, `aSecondStartHasTheFirstOpenItsWindow` |
| a click in another app, while the popover is open | macOS says that there was one; the app takes nothing else of it, and closes the popover | `Sources/LanternLook/MenuBar/IconPopover.swift` |
| `Add folder` | the system's own panel, which may make no folder from here | `Sources/LanternOutside/MacFolderChooser.swift` |
| announcements | a few fixed words for VoiceOver, with no data of the Mac | `Sources/LanternKit/Outside/Announcer.swift` |
| the Dock, the appearance, app activities | the app's own icon and look, and what macOS is told the app does | `Sources/LanternOutside/MacDock.swift`, `Sources/LanternOutside/MacAppAppearance.swift`, `Sources/LanternOutside/MacAppActivities.swift` |

## Permissions

| macOS may ask for | when | without it | shown by |
|---|---|---|---|
| notifications | at the first moment that one would be sent | both switches are disabled in Settings, with the line `Turned off in System Settings` | `theUserIsAskedAtTheFirstMomentAndThenItIsSent`, `refusedNothingIsSentAndNobodyIsAskedAgain` |
| folders it guards, such as `Downloads` or a code folder in `Documents` | at a scan | the place reads `not allowed`; one may look empty | `aFolderThatCannotBeOpenedIsNotAllowed` |

Full Disk Access is not asked for. A folder that is not on this Mac, in a cloud or on a share, is not read, and the
scan has macOS fetch nothing (`aFolderThatIsNotOnThisMacHasARowInDiskWhichSaysSo`, `theThreadOfAScanHasNothingFetched`).

## The signature

| claim | shown by |
|---|---|
| signed ad hoc: no developer's name stands behind it, and the app is not notarised | `Makefile` |
| with the hardened runtime, so that no other program's code is loaded into it with its permissions | `theAppIsSignedWithTheHardenedRuntimeAndNoEntitlement`, `Makefile` |
| with no entitlement, and so not sandboxed | `theAppIsSignedWithTheHardenedRuntimeAndNoEntitlement` |
| the disk image is not signed | `Makefile` |

## What is parsed, and what guards it

What a service, a file or another program hands to Lantern is not taken on trust.

| input | guard | shown by |
|---|---|---|
| names of processes, services and crashed programs | control characters and marks that turn the text are taken out; cut short where Lantern speaks | `theNameOfAProcessIsReadWithoutThem`, `aLetterWithMarksWithoutEndIsCutToo` |
| the lines of `ps` | a line that is no process, or cannot be true, is left out | `aLineThatIsNoProcessIsLeftOut`, `aLineWhoseMemoryCannotBeTrueIsLeftOut` |
| a print of `launchctl` | a service's own text cannot stand in for launchd's lines | `linesOfAServicesOwnCannotStandInForLaunchds`, `aServiceWithALineBreakInItsOwnWordsIsNotPrinted`, `aPrintWithALineTwiceBeforeItsBlocksProvesNothing` |
| the label of a service | a label that begins `com.apple.` is no proof that it is Apple's | `aLabelOfApplesDoesNotMakeAServiceApples` |
| counts of runs | numbers that cannot be summed do not end the app | `noSumOfRunsTraps` |
| the file that defines a service | plain files of up to 1 MB; a pipe is not waited for | `whatIsNoPlainFileIsNoDefinition`, `aDefinitionOfMoreThanAMegabyteGivesNothing`, `aNamedPipeIsNoDefinitionAndHoldsNothingUp` |
| a crash report | its first line, 64 KB at the most; what is no crash is left out | `whatIsNoCrashInItsFirstLineIsLeftOut`, `Sources/LanternKit/Mac/CrashReports.swift` |
| the drive's page and the sensors | a page or a count that cannot be right is not taken | `aPageThatCannotBeRightGivesNoWear`, `aCountThatCannotBeRightIsNotFollowed` |
| folders in a scan | a link is not followed, also one put in a folder's place as the walk enters it | `aLinkIsNotFollowed`, `aFolderSwappedForALinkAsTheWalkEntersItIsNotListed` |
| the record | a file that is no record, or of a newer version, is left as it is; a row that cannot be true is left out | `aFileThatIsNoRecordIsRefusedAndLeftAsItIs`, `aRecordOfANewerVersionIsRefusedAndLeftAsItIs`, `theEngineStartsOnARecordWithRowsThatCannotBeTrue` |
| `settings.json`, `window.json` | a value that is not known, or a broken file, counts as none | `entriesWithValuesThatAreNotKnownReadAsAtAFirstStartAndAreWrittenAsThat`, `aBrokenFileGivesTheDefaults` |
| the entries of a clicked notification | entries that are not known open nothing | `entriesThatThisLanternDoesNotKnowOpenNothing` |
| the file `lock` | a link or a pipe in its place is not opened | `somethingElseInThePlaceOfTheLockIsNotOpened` |

## What it does not defend against

A program that already runs as the same user can read and change all that Lantern keeps. Beyond that:

| what can happen | shown by |
|---|---|
| a program of the user that takes the lock of the data folder keeps Lantern from starting | `Sources/LanternKit/CopyLock.swift` |
| one that takes the port's name leaves Lantern running, but no second start can ask for its window; any program can ask a running Lantern to open it | `aNameThatAnotherHasDoesNotKeepTheAppFromStarting`, `Sources/LanternOutside/OneCopy.swift` |
| with the file `lock` deleted by hand a second copy starts; the record refuses its engine | `aRecordHasOneEngineAtATime` |
| the system's variable `CFFIXED_USER_HOME` moves the home folder, and with it the data folder | `Sources/LanternKit/Record/DataFolder.swift` |
| a line break in a program's path may add a made-up line to what `ps` gives | `Sources/LanternKit/Mac/Processes.swift` |
| another program's database under the record's name, with a version number, passes the first look at a folder | `Sources/LanternKit/Record/DataFolder.swift` |
| a service that writes a second count of runs into its print has none counted, and is not seen to crash-loop | `aCountOrAnExitThatStandsTwiceIsNobodys` |
| a program or a bundle made so that reading its signature never ends: the services are then not read anew until the app starts again; one way, a pipe as `Info.plist`, is tried and does not hang | `Sources/LanternKit/Mac/SecuritySignatureReader.swift` |
| a folder swapped for a link in the moment between the walk's two looks at it | `Sources/LanternKit/Mac/FolderWalk.swift` |
| the signature names nobody: it does not say who built the app | `Makefile` |

## Reporting a fault

Report a security fault in private, not in an issue. On <https://github.com/alxb1t/lantern> open the tab
`Security and quality`, then `Report a vulnerability`: GitHub's private vulnerability reporting.
