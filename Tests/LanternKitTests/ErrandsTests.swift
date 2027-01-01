import Testing

@testable import LanternKit

/// An errand that lasts until the test lets it end.
private struct Held {
    let stream: AsyncStream<Void>
    let end: AsyncStream<Void>.Continuation

    init() {
        (stream, end) = AsyncStream.makeStream()
    }

    func wait() async {
        for await _ in stream {}
    }
}

@MainActor
private final class Log {
    var lines: [String] = []
}

@MainActor @Test func theErrandsAreSettledWhenEachOfThemIsOver() async {
    let errands = Errands()
    let log = Log()
    let first = Held()
    let second = Held()
    await errands.settled()

    errands.run {
        await first.wait()
        log.lines.append("first")
    }
    errands.run {
        await second.wait()
        log.lines.append("second")
    }
    let waiting = Task {
        await errands.settled()
        log.lines.append("settled")
    }
    second.end.finish()
    first.end.finish()
    await waiting.value

    #expect(log.lines.last == "settled")
    #expect(log.lines.sorted() == ["first", "second", "settled"])
}
