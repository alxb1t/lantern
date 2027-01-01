import Foundation
import LanternPretend
import Testing

@testable import LanternKit

// What the app says when it cannot do its work (plan 12, row 19 and D14).

private let clock = ClockStyle(has24Hours: true, timeZone: .gmt)
private let lost = "The last minute was not recorded."

/// A way in which a record is refused.
enum Refusal: CaseIterable, Sendable {
    case inUse, newer, notARecord, notWritable

    var words: String {
        switch self {
        case .inUse: "Another Lantern is using the record."
        case .newer: "The record is from a newer Lantern."
        case .notARecord, .notWritable: "Lantern cannot open its record."
        }
    }

    /// An engine on a folder that is so. `held` keeps what has to stay for that.
    func engine(in folder: TemporaryFolder, held: inout [AnyObject]) throws -> AppEngine {
        var data = folder.url
        switch self {
        case .inUse: held.append(try Record(folder: data))
        case .newer:
            let record = try Record(folder: data)
            // Into the file itself, where its number is read.
            try record.database.run("PRAGMA journal_mode = DELETE")
            try record.database.run("PRAGMA user_version = \(Record.version + 1)")
        case .notARecord:
            try folder.write(
                Data("no record".utf8), to: data.appending(path: Record.fileName))
        case .notWritable:
            // A file where the folder should be: nothing can be written in it.
            data = data.appending(path: "taken")
            try folder.write(Data(), to: data)
        }
        return AppEngine { try Engine(mac: .pretend(), folder: data) }
    }
}

@MainActor
@Test(.timeLimit(.minutes(2)), arguments: Refusal.allCases)
func aRecordThatIsRefusedIsSaidInThePopoverAndTheHeaderOfLoadAndHealth(refusal: Refusal)
    async throws
{
    let folder = try TemporaryFolder()
    var held: [AnyObject] = []
    let app = try refusal.engine(in: folder, held: &held)
    var popover: PopoverContent?
    var window: WindowContent?
    var load: LoadContent?
    var health: HealthContent?

    // Each screen is open until its task is cancelled.
    let screens = [
        Task { await app.followPopover(clock: { clock }, show: { popover = $0 }) },
        Task { await app.followWindow(clock: { clock }, show: { window = $0 }) },
    ]
    while popover == nil || window == nil { try await Task.sleep(for: .milliseconds(5)) }
    for screen in screens {
        screen.cancel()
        await screen.value
    }
    await LoadSession(app, clock: { clock }) { load = $0 }.follow()
    await HealthSession(app, clock: { clock }) { health = $0 }.follow()

    #expect(app.engine == nil)
    // The layout of no data, with these words.
    #expect(popover?.line == refusal.words)
    #expect(popover?.sign == .out)
    #expect(popover?.readTime == nil)
    #expect(popover?.rows.map(\.value) == Array(repeating: [.soft("reading")], count: 4))
    #expect(popover?.rows.compactMap(\.status) == [])
    // The header of both views is that of the window.
    #expect(window?.readTime == refusal.words)
    #expect(window?.sign == .out)
    #expect(Topic.allCases.compactMap { window?.mark(of: $0) } == [])
    #expect(load != nil && load?.figure == nil)
    #expect(health?.rows.map(\.figure) == Array(repeating: .missing("reading"), count: 5))
    withExtendedLifetime(held) {}
}

extension Engine {
    /// The table is gone for the engine, and with it every write into it, until it has its name again.
    fileprivate func rename(table: String, to name: String) throws {
        try record.database.run("ALTER TABLE \(table) RENAME TO \(name)")
    }
}

/// What the popover says while it is open.
@MainActor
private final class OpenPopover {
    private(set) var content: PopoverContent?
    private var following: Task<Void, Never>?

    init(_ engine: Engine) {
        let app = AppEngine { engine }
        following = Task { [weak self] in
            await app.followPopover(clock: { clock }, show: { self?.content = $0 })
        }
    }

    /// Waits until it says this line, and says what it said when that does not come.
    func wait(for line: String) async {
        let end = ContinuousClock.now + .seconds(60)
        while content?.line != line {
            guard ContinuousClock.now < end else {
                Issue.record("The line stayed \(content?.line ?? "empty"), not \(line)")
                return
            }
            try? await Task.sleep(for: .milliseconds(5))
        }
    }

    func close() async {
        following?.cancel()
        await following?.value
    }
}

private func withLittleRoom() async throws -> EngineTrial {
    try await EngineTrial(changing: {
        $0.disk = PretendReader(Disk(bytes: 100_000, freeBytes: 4_000))
    })
}

@MainActor
@Test(.timeLimit(.minutes(5)))
func aRowThatIsNotWrittenIsSaidUntilOneIsWritten() async throws {
    // A disk with little room: a warning, which the line would else count.
    let trial = try await withLittleRoom()
    await trial.run(for: .seconds(120))
    let popover = OpenPopover(trial.engine)
    await popover.wait(for: "One warning.")
    let window = WindowContent(await trial.engine.overview, clock: clock)

    try await trial.engine.rename(table: "minute", to: "gone")
    await trial.run(for: .seconds(90))

    await popover.wait(for: lost)
    // The rows and the views stay as they are.
    #expect(popover.content?.rows.compactMap(\.status).contains(.warn) == true)
    #expect(popover.content?.readTime != nil)
    let now = WindowContent(await trial.engine.overview, clock: clock)
    #expect(now.readTime.hasPrefix("Read "))
    #expect(Topic.allCases.map(now.mark) == Topic.allCases.map(window.mark))
    // One that is opened later says it too.
    let later = OpenPopover(trial.engine)
    await later.wait(for: lost)
    await later.close()

    try await trial.engine.rename(table: "gone", to: "minute")
    await trial.run(for: .seconds(90))

    await popover.wait(for: "One warning.")
    await popover.close()
}

/// Only a row of the minute counts: other things that cannot be written leave no hole in the history.
@Test(.timeLimit(.minutes(2))) func anotherThingThatCannotBeWrittenLeavesTheLineAsItIs()
    async throws
{
    let trial = try await EngineTrial()
    // The first row has cleaned the record: the health is then written at its next reading, and by no row.
    await trial.run(for: .seconds(120))
    try await trial.engine.rename(table: "health", to: "gone")

    let told = await trial.told(in: .seconds(3_600))

    #expect(told.contains { if case .notRecorded = $0 { true } else { false } })
    #expect(PopoverContent(await trial.engine.overview, clock: clock).line == "All quiet.")
}

/// With no data the lantern is out, and that comes first.
@Test func withNoDataALostMinuteIsNotSaid() {
    let content = PopoverContent(Overview(trouble: .minuteNotRecorded), clock: clock)

    #expect(content.line == "No reading yet.")
    #expect(WindowContent(Overview(trouble: .minuteNotRecorded)).readTime == "No reading yet")
}
