# How it works

**One process: an engine that reads the Mac on a schedule and keeps a record, and screens that ask it while somebody
looks.** The parts are in [architecture.md](architecture.md), each value and its reader in [readings.md](readings.md).
This is one run, from the start to the end; why it is so stands in [decisions.md](decisions.md), what is read, written
and started in [security.md](security.md).

## The start

`Sources/app/main.swift` does these in order.

1. **How the start stands to the user.** `Standing` looks at the bundle identifier and the environment. The released app
   ignores the variables of the trials; a trial's bundle without a folder of its own ends here.
2. **The data folder.** `DataFolder.url` gives the folder of `LANTERN_FOLDER`, where that counts, else
   `~/Library/Application Support/io.github.alxb1t.lantern/`. A folder named that way that holds somebody else's files
   is refused.
3. **One copy.** `OneCopy.start` takes the lock of the folder, a `flock` on its file `lock`, and a port under the bundle
   identifier. When another copy holds the lock, this one asks it through the port to open its window and ends. Without
   a bundle it takes neither.
4. **The engine.** `AppEngine` opens an `Engine` on `Mac.real` and the folder. The engine opens the record and takes
   from it what it goes on with: the level of the load, the last scan, the sent notifications, the health of today and
   the services as they were. When the record is refused, the app runs on without data and says why.
5. **The outside.** The user's own start gets the real `Outside`. A start apart, with a folder of its own or without a
   bundle, gets one that sends no notification and leaves the login items alone.
6. **The app.** `LanternApp`, the delegate, makes the `LanternWindow`. On `applicationDidFinishLaunching` it first
   brings the login item in line with the setting, from an Applications folder alone, then makes the icon, the popover
   and the menu, hands the engine a `Notifier` and starts `AppEngine.run`, which follows the engine to draw the icon.

## A tick

`Engine.run` looks for the code folders, if that was never done, and then goes round: a tick,
and a wait until the next errand is due.

```
 tick
   |
   +-- noticeGap          was nobody there since the last tick?
   +-- Schedule.take      which errands are due?
   +-- services, health   started beside the round: nothing waits for them
   +-- power, load, free space, processes: read side by side
   |        |
   |        +--> Asker --> reader --> macOS
   |        +--> LoadState, then tell(.load), tell(.processes), ...
   +-- if a row is due:   closeMinute --> Record.clean, Record.add
   |                      scanIfDue (on mains), weigh --> Thrift
   +-- data too old?      dropData, tell(.noData)
   +-- noticeOverload
   |
   v
 wait until the next errand is due, or until a screen opens or closes
```

- **Readers.** Each reading goes through an `Asker`, which asks on a queue of its own. When no answer comes in time, the
  tick goes on, and that reader is not asked again until it has answered.
- **A row** holds the highest load since the row before, the time above the limit of the overload, and the processes
  with the most CPU time.
- **Rules** turn readings into states with no clock and no file of their own: the level of the load, a `KnownService`
  with its state, the *watch* and *warn* of the health. Their numbers are in [limits.md](limits.md).
- **`tell`** sends an `Engine.Change` to everybody who listens to `Engine.changes`.

## The schedule

| what | on mains | on battery | while busy | with a screen open |
|---|---|---|---|---|
| load and processes | 60 s | 300 s | 10 s | 5 s on mains; on battery as without |
| on mains or on battery | with the load | with the load | with the load | 5 s |
| a row of the record, with a load and processes reading | 60 s | 300 s | the same | the same |
| the services | 60 s | 300 s | the same | the same |
| the health | 1 hour | 6 hours | the same | the same |
| the daily scan | looked at with each row | never starts | the same | the same |

- **Busy** is a load of 6 times the cores or more. A screen is the popover or the window; each counts by itself.
- The first health reading comes 10 s after the first tick. The battery and the SSD are asked once a calendar day for an
  answer, three tries at the most.
- After a sleep, or a time in which the engine was held up, the load is read at once and the services 15 s later, on
  battery the processes too; the health no sooner.
- **When the engine costs too much**, more than 1% of one core on average over a day, `Thrift` has the schedule give way
  step by step: the services each 2 and then each 5 minutes, then the processes each 20 and each 60 s. The load never
  gives way.
- **The daily scan** starts a day after the last full scan began, on mains. Before the first `Rescan` there is none.

## A screen opened

```
 click on the icon
   |
 IconPopover.toggle --> AppEngine.followPopover
                           |
                           +--> Engine.changes         a stream from now on
                           +--> ScreenActivity         macOS: the user looks
                           +--> Engine.setScreenOpen   new intervals, and the
                           |                           wait is cut short
                           +--> Engine.overview        shown at once: what was
                           |                           read last
                           v
   tick --> tell(change) --> Engine.overview --> PopoverContent --> popover
```

- **The window** does the same with `AppEngine.followWindow` for its frame. The session of the chosen view follows too,
  and asks what its view needs: `loadDay`, `hogs(over:)`, the services, `diskState` or `healthHistory`.
- **Only what is seen is followed.** A window that is closed, minimised or covered follows nothing, and the engine reads
  as without a screen. A closed window is let go with its views. A view that is left or closed drops what was chosen in
  it, such as the peak on Load's chart, the opened service of Hogs or the long list of Disk. The list and the period of
  Hogs and the order of Disk stay.
- **A content is shown when it is new.** A session compares it with the last one it showed.
- **Settings** are a sheet over the window with its own session. A change is written at once; one that cannot be written
  is no change.

## A sleep

```
 the Mac sleeps     no tick; the clock that the wait goes by runs on
    ...
 the Mac wakes
    |
 tick --> noticeGap: the clocks differ, or far too long since the last tick
            |
            +--> the stretch becomes a row that ends with its last reading
            +--> LoadState.beginAnew         level, CPU meter and stretch
            +--> KnownServices.noticeGap
            +--> Schedule.beginAfterAGap     load now, services later
            +--> Record.add(asleep:)         only after a sleep
                 tell(.asleep)
```

- `Moment` has two clocks for a stretch of time: `elapsed` goes on in a sleep and `awake` stands still. Their difference
  is the sleep. The waits of the schedule go by these two, not by the date, which somebody can set. What reaches over a
  day or over a restart does go by the date, such as the once a calendar day of the battery and the SSD, the daily scan,
  the daily clean, the 30 days, and the hour since an overload notice that an engine before this one sent.
- Two sleeps with less than a minute awake and no row between them are kept as one.
- A time with neither a row nor a sleep has no record, and the screens say the same of it whatever the cause: Lantern
  did not run, the Mac was off, somebody set the clock, a row could not be written, the readings gave nothing, or the
  engine was held up without a sleep.

## A notice

```
 end of a tick                      after a reading of the health
 noticeOverload                     noticeHealth
        \                              /
         switched on, and something to tell?
                        |
              Notifier.send, beside the round
                        |
              permission --- not asked yet ---> the user is asked once
                        |
              NoticeCenter.send --> MacNoticeCenter --> macOS
                        |
              Record.keepNotice: a new start sends it no second time
                        |
 click --> NoticeTarget --> LanternWindow.open(clicked:)
```

- **Overload:** the load was above 13 times the cores for 5 minutes without a break, an hour or more since the last
  such notice, and it is not the same peak.
- **Health:** a value is at *warn* and was not told. It is told again only after it was *ok* or *watch* in between.
- macOS asks the user at the first moment that something would be sent. A trial says the notice in place of sending it.

## The scan

`Rescan`, or the daily scan, calls `Engine.scan`. `ScanRun` reads on a thread of its own: the known places one after the
other, then the code folders, and gives each answer as it comes. The finished scan goes into the record and replaces the
one before; one that is cut off leaves the last one. The engine tells `.scan` at each step.

## The record

One SQLite file, `lantern.db` in the data folder, with `lantern.db-wal` beside it. Only the engine has it. Its version
is in the file, and one of a newer Lantern is left as it is. What is deleted is overwritten. Old rows are deleted once a
day, before a row is written.

| table | what it keeps | how long |
|---|---|---|
| `minute` | one row: its end and length, the highest load, the cores, the time above the limit of the overload | 30 days |
| `process` | the processes of a row with the most CPU time: name, app, CPU time, memory | with its row |
| `name` | the names of processes and apps, each once | while a row names it |
| `asleep` | each sleep, from and to | 30 days |
| `cleaning` | when old rows were last deleted | one row |
| `service` | each service by domain and label | while it has a state |
| `service_state` | each change of a service's state, with its time | 30 days; the newest of each service stays longer |
| `service_count` | for each service that is not Apple's: its runs, the failed ones, the last one | with its service |
| `health` | the last reading of each value of each day, as JSON | for good; the name of a crashed program, 30 days |
| `crash_day` | how many crash reports each day had | for good |
| `scan` | the last full scan of the disk | until the next |
| `notice` | when each notification was sent | the overload's until the next; a warning's until the value is well |

Of a service that is gone nothing is left, 30 days after it went.

## Beside the record

| file | what it keeps |
|---|---|
| `settings.json` | start at login, the appearance, the two kinds of notifications, the code folders |
| `window.json` | where the window stood, its size and its view |
| `lock` | nothing: a running Lantern holds a lock on it |

A folder and the files that Lantern makes are for the user alone.

## The end

| asked by | way |
|---|---|
| `Quit` in the popover or a menu | `LanternApp.quit` closes the settings sheet and cancels the engine's task |
| macOS, as at a logout | `applicationShouldTerminate` asks `AppEnd`, which cancels the task and answers when it is over |
| `SIGINT` or `SIGTERM` | `AppEnd.follow` cancels the task |

The engine then cuts off what is at work beside the round, a scan among it, and waits for it. `AppEngine.run` waits 5 s
at the most, whatever has not returned. Then the app ends, and `applicationWillTerminate` writes the window's place if
it is not written yet. The record takes each row whole or not at all, so the process may be ended at any moment.
