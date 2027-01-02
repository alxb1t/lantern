/// The limits that Lantern goes by, each with one name: those of the design (`design/SPEC.md`, sections 2, 5.1
/// and 8) and those of the plans. One of these is changed here and nowhere else; what one reader, screen or file alone
/// goes by stands beside its code.
package enum Limits {
    // The load, in times the cores: 60 and 130 on 10 cores (plan 10, D1).

    /// From here on the load is busy.
    public static let busyLoad = 6.0
    /// Above this it is overloaded: the Mac is then in real trouble.
    public static let overloadedLoad = 13.0

    /// A peak is over when the load was not seen above the limit of the overload for so long.
    package static let peakIsOver = Duration.seconds(300)
    /// A shorter peak is not marked.
    package static let shortestPeak = Duration.seconds(120)

    // The notifications.

    /// An overload is told when the load was above that limit without a break for so long.
    static let overloadIsTold = Duration.seconds(300)
    /// And no sooner than this after the one that was told before it (plan 07, D2).
    static let betweenOverloadNotices = Duration.seconds(3_600)

    // The states *watch* and *warn* of the rest.

    /// The free part of the disk: below this.
    static let watchFreeDisk = 0.1
    static let warnFreeDisk = 0.05
    /// The wear of the SSD: from here on.
    static let watchWearPercent = 80
    static let warnWearPercent = 100
    /// So many failed starts of a service within this time are a crash loop.
    static let crashLoop = 5
    static let crashLoopTime = Duration.seconds(600)

    // How often the Mac is read, and a row is written.

    /// A row of the record, with a reading of the load and the processes at its end.
    static let minuteOnMains = Duration.seconds(60)
    static let minuteOnBattery = Duration.seconds(300)
    /// The load and the processes, with the popover or the window open, on mains.
    static let screenOpen = Duration.seconds(5)
    /// The same while the load is busy (plan 01, D1).
    static let busy = Duration.seconds(10)
    /// The services, with the run counts of those that are not Apple's.
    static let servicesOnMains = Duration.seconds(60)
    static let servicesOnBattery = Duration.seconds(300)
    /// So many services with a label of Apple's are printed at one reading to see which file defines them, until all of
    /// them are (plan 11, D4). A real Mac has about 960: on mains all are checked within the 60 readings of an hour, also
    /// when some readings are missed, some prints fail and an update of macOS brings more of them.
    static let checksAtAReading = 20
    /// So many failed prints of such a one, and it stands with the others, not with Apple's: what makes its print fail,
    /// such as a print that is longer than a tool may write, may be its own definition.
    static let failedChecks = 3
    /// So many of those are asked again at one reading, by turns, of the `checksAtAReading`, and after those that are
    /// not checked yet: on a real Mac some tens may have no print.
    static let failedPrintsAtAReading = 4
    /// The health. The battery and the SSD are asked at the first of these readings of a day, and at no other once
    /// their tool has answered.
    static let healthOnMains = Duration.seconds(3_600)
    static let healthOnBattery = Duration.seconds(6 * 3_600)
    /// So long after its first tick the engine first reads it: not in the seconds in which the app starts (plan 12,
    /// R3-10).
    static let healthAfterStart = Duration.seconds(10)
    /// So many times in a day at the most they are asked while the tool gives no answer (plan 12, D3).
    static let triesOfADay = 3
    /// So long after a sleep, or a time in which the engine was held up, the services are read, and on battery the
    /// processes too (plan 12, D8), and the health no sooner: a wake that is over before then starts no tool.
    static let afterAWake = Duration.seconds(15)
    /// How much later than its time a reading may come, as a part of the time between two: macOS then wakes the
    /// processor once for many.
    static let lateness = 0.1

    /// So many readings in a row are missed before what was read last is too old: too old to show, and too old for a
    /// row to go on from.
    static let missedReadings = 3
    /// A system tool that has not ended by then is stopped: `ps` and `launchctl print`.
    static let tool = Duration.seconds(2)
    /// The same for `system_profiler`, which may need far longer, above all just after a login (plan 12, D3). The
    /// readers that use it are those of the health, with their patience below.
    static let profiler = Duration.seconds(10)

    /// A reading that has not come by then is a missed one. A `ps` or a `launchctl print` has 2 seconds of these.
    static let patience = Duration.seconds(3)
    /// The same for the services, which are some thirty tools, one after the other. Nothing else waits for them.
    static let patienceWithServices = Duration.seconds(120)
    /// The same for each value of the health.
    static let patienceWithHealth = Duration.seconds(30)

    /// The most that one tool may write before it is stopped, as one that is late: 4 MB. What a print of a service
    /// holds, the service's own definition decides.
    static let mostToolOutput = 4 * 1_024 * 1_024

    /// The largest file that is read as the definition of a service: 1 MB. A definition is a few hundred bytes.
    static let mostDefinition = 1_024 * 1_024

    // What Lantern itself may cost (plan 01, D3).

    /// The CPU, as a part of one core, on average over a day.
    package static let cost = 0.01
    /// The memory, as Activity Monitor shows it: 60 MB. No schedule makes it less, so it is measured alone.
    package static let memoryBytes = 60 * 1_024 * 1_024
    /// The memory with the window open: 90 MB, until the Mac pass has a figure (plan 12, D16). It is red only above this
    /// in `make cost-app WINDOW=1`, which judges nothing else.
    package static let memoryWithAWindowBytes = 90 * 1_024 * 1_024
    /// The time of that average, while the Mac is awake.
    static let costDay = Duration.seconds(86_400)
    /// What it costs is known after so much time without a screen, or after so much in all. It is also the least time
    /// between two steps of giving way.
    package static let costIsKnown = Duration.seconds(600)
    static let costIsKnownWithScreen = Duration.seconds(3_600)
    /// Above the limit the schedule gives way, one of these after the other. The services stay well under the ten
    /// minutes of a crash loop. The processes are read at the end of each row all the same. The load never gives way.
    static let givingWay = [
        GivingWay(services: .seconds(120)),
        GivingWay(services: .seconds(300)),
        GivingWay(services: .seconds(300), processes: .seconds(20)),
        GivingWay(services: .seconds(300), processes: .seconds(60)),
    ]
    /// Below this part of the limit there is room to go one of them back, so much time after the last step.
    static let costWithRoom = 0.5
    static let wayBack = Duration.seconds(3_600)

    // The screens.

    /// Before so much is recorded, a chart of the last hour says that there is no history yet.
    static let shortestHistory = Duration.seconds(600)

    /// The most files with several links of which a scan keeps in mind that they are counted: some MB (plan 12, D11).
    static let mostLinkedFiles = 250_000
    /// A scan reads what it has used of the processor once in so many questions whether it is to go on.
    static let entriesToAClockReading = 256

    // Sleep.

    /// macOS has a clock that goes on while the Mac sleeps and one that stands still. They are read one after the
    /// other, so they are a little apart also when it is awake. Less than this between two readings is no sleep.
    /// It is no more: between two wakes in the background a Mac sleeps for a few seconds only, and that is a sleep.
    static let noSleep = Duration.seconds(1)
    /// At night macOS wakes up now and then, for less than this. That is no end of the sleep.
    static let shortWake = Duration.seconds(60)

    // The trends of the health.

    /// Where the dotted line stands in the battery's trend, in percent of its design. It is no state (plan 06, D1).
    static let batteryTrendLine = 80

    // The disk.

    /// A scan of the disk starts by itself so long after the start of the last one (plan 05, D9).
    static let betweenDailyScans = Duration.seconds(86_400)

    // The end.

    /// So long after its end was asked for the app ends, whatever has not returned (plan 12, D5).
    static let longestEnd = Duration.seconds(5)

    // The record.

    /// So long the record waits for a lock before it says that another has it (plan 12, D4).
    static let waitForTheRecord = Duration.seconds(2)

    /// macOS sets its clock by the time of a server. When that puts it back by no more than this, no row makes room for
    /// the next one.
    static let clockIsPutRight = Duration.seconds(5)

    /// The most scalars of a name that stands in a notification or in the line of Health, before its `…`: four to each
    /// of its 40 characters, which a name in any language stays under.
    static let mostScalarsOfAShortName = 160

    /// No Mac has more cores: a row of the record that says so, or says none, was damaged, and is left out.
    static let mostCores = 100_000

    /// The processes of a row: those with the most CPU time.
    static let processesOfAMinute = 15
    /// How long a row is kept, with its processes, and a sleep.
    package static let rowsAreKept = Duration.seconds(30 * 86_400)
    /// How often the older ones are deleted. It is also how far the date is believed to have moved since the last time:
    /// a date that was set wrong for less than this takes no row away.
    static let cleaning = Duration.seconds(86_400)
}
