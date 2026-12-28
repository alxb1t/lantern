import Foundation
import LanternKit
import LanternPretend
import Testing

/// A trial whose Mac runs one process. In a folder with a record, it goes on with that.
private func trial(
    in folder: TemporaryFolder? = nil, time: PretendTime = PretendTime()
) async throws -> EngineTrial {
    try await EngineTrial(
        in: folder, time: time, load: { $0 / .seconds(60) },
        processes: {
            [PretendProgram(id: 20, path: "/opt/acme/bin/loom", cores: 0.5)].running(at: $0)
        })
}

/// The files of a folder with what is in them.
private func contents(of folder: URL) throws -> [String: Data] {
    let files = FileManager.default
    var contents: [String: Data] = [:]
    for name in try files.contentsOfDirectory(atPath: folder.path) {
        contents[name] = try Data(contentsOf: folder.appending(path: name))
    }
    return contents
}

/// A folder with these files.
private func folder(with contents: [String: Data]) throws -> TemporaryFolder {
    let folder = try TemporaryFolder()
    for (name, data) in contents { try folder.write(data, to: folder.url.appending(path: name)) }
    return folder
}

@Test func stoppedAndStartedAgainTheEngineGoesOnWithTheSameFile() async throws {
    let folder = try TemporaryFolder()
    let time = PretendTime()
    do {
        let first = try await trial(in: folder, time: time)
        await first.run(for: .seconds(150))
    }
    let second = try await trial(in: folder, time: time)
    await second.run(for: .seconds(60))

    // The minute that was not over is lost, and nothing is counted twice.
    #expect(try await second.minutes().map(second.seconds) == [0...60, 60...120, 150...210])
    #expect(try await second.minutes().map(\.load) == [1, 2, 3.5])
    #expect(try await second.engine.cpuTime(over: .hour).map(\.cpuTime) == [.seconds(90)])
}

/// A loss of power or a `kill -9` leaves the files as they are at that moment, in the middle of a write too: of what
/// was being added to the second file, a part is there.
@Test func stoppedInTheMiddleOfAWriteTheRecordHasTheRowsBeforeIt() async throws {
    let running = try await trial()
    await running.run(for: .seconds(300))
    let left = try contents(of: running.folder.url)
    let name = try #require(left.keys.first { $0.hasSuffix("-wal") })
    let added = try #require(left[name])
    let rows = try await running.minutes()
    #expect(rows.count == 5)

    var counts: [Int] = []
    for length in Array(stride(from: 0, to: added.count, by: 1_000)) + [added.count] {
        var cut = left
        cut[name] = added.prefix(length)
        let folder = try folder(with: cut)
        let next = try await trial(in: folder, time: running.time)
        let found = try await next.minutes()
        #expect(found == Array(rows.prefix(found.count)))
        counts.append(found.count)
        await next.run(for: .seconds(60))
        #expect(try await next.minutes().count == found.count + 1)
    }
    #expect(counts == counts.sorted())
    #expect(Set(counts) == [0, 1, 2, 3, 4, 5])
}

/// SQLite moves what is in the second file over one page at a time, and the first page says how many there are. Stopped
/// right after that one, the record is shorter than it says, and the rest is still in the second file.
@Test func stoppedWhenOnlyTheFirstPageWasMovedOverTheRecordHasAllItsRows() async throws {
    // Three hours, so that the record has grown.
    let running = try await trial()
    await running.run(for: .seconds(3 * 3_600))
    var left = try contents(of: running.folder.url)
    let added = try #require(left["lantern.db-wal"])
    var record = try #require(left["lantern.db"])
    let rows = try await running.minutes()
    #expect(rows.count == 180)

    // The second file has a head of 32 bytes. Then comes each page behind 24 bytes, the first four of them its number.
    let page = number(in: record, at: 16, bytes: 2)
    let places = stride(from: 32, to: added.count, by: 24 + page)
    let first = try #require(places.filter { number(in: added, at: $0, bytes: 4) == 1 }.last)
    record.replaceSubrange(0..<page, with: added[(first + 24)..<(first + 24 + page)])
    #expect(number(in: record, at: 28, bytes: 4) * page > record.count)
    left["lantern.db"] = record

    let next = try await trial(in: folder(with: left), time: running.time)
    #expect(try await next.minutes() == rows)
}

/// The waiting for an engine must not look into a folder that a test made itself: to look is to repair it.
@Test func theFilesThatACrashLeftAreAsTheyWereWhenTheNextEngineOpensThem() async throws {
    let running = try await trial()
    await running.run(for: .seconds(120))
    let left = try contents(of: running.folder.url)
    #expect(left.keys.contains("lantern.db-wal"))
    let copy = try folder(with: left)

    try await copy.engineIsGone()

    #expect(try contents(of: copy.url) == left)
}

/// A number as SQLite writes it, the highest byte first.
private func number(in data: Data, at start: Int, bytes: Int) -> Int {
    data[start..<(start + bytes)].reduce(0) { $0 << 8 | Int($1) }
}

@Test func aRecordOfANewerVersionIsRefusedAndLeftAsItIs() async throws {
    let folder = try TemporaryFolder()
    do {
        let trial = try await trial(in: folder)
        await trial.run(for: .seconds(120))
    }
    try await folder.engineIsGone()
    // The version stands in the bytes 60 to 63 of an SQLite file.
    var record = try Data(contentsOf: folder.url.appending(path: "lantern.db"))
    #expect(record[60..<64] == Data([0, 0, 0, 1]))
    record[63] = 2
    try folder.write(record, to: folder.url.appending(path: "lantern.db"))
    let before = try contents(of: folder.url)

    await #expect(throws: RecordError.newer(version: 2)) { try await trial(in: folder) }

    #expect(try contents(of: folder.url) == before)
}

@Test(arguments: ["A letter, and no record.", String(repeating: "A long letter. ", count: 100)])
func aFileThatIsNoRecordIsRefusedAndLeftAsItIs(text: String) async throws {
    let folder = try folder(with: ["lantern.db": Data(text.utf8)])

    await #expect(throws: RecordError.notARecord) { try await trial(in: folder) }

    #expect(try contents(of: folder.url) == ["lantern.db": Data(text.utf8)])
}

/// Two engines would write each minute twice.
@Test func aRecordHasOneEngineAtATime() async throws {
    let folder = try TemporaryFolder()
    let time = PretendTime()
    do {
        let first = try await trial(in: folder, time: time)
        await first.run(for: .seconds(60))
        // By itself: a trial would wait for the first to be gone.
        #expect(throws: RecordError.inUse) {
            try Engine(mac: .pretend(), folder: folder.url, time: time)
        }
        await first.run(for: .seconds(60))
        #expect(try await first.minutes().count == 2)
    }
    #expect(try await trial(in: folder, time: time).minutes().count == 2)
}

/// Somebody sets the clock back to the start: the time that comes again takes the place of what was there.
@Test func aTimeThatComesTwiceIsKeptOnce() async throws {
    let folder = try TemporaryFolder()
    for (load, name) in [(2.0, "loom"), (3.0, "weaver")] {
        let program = PretendProgram(id: 20, path: "/opt/acme/bin/\(name)", cores: 1)
        let trial = try await EngineTrial(
            in: folder, load: { _ in load }, processes: { [program].running(at: $0) })
        await trial.run(for: .seconds(120))
        #expect(try await trial.minutes().map(\.load) == [load, load])
        #expect(try await trial.processes().map(\.name) == [name])
    }
}
