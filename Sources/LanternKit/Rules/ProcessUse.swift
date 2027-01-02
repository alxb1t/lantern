/// What all processes of one name used over a stretch of time.
public struct ProcessUse: Equatable, Sendable {
    package let name: String
    /// The app they belong to: where they belong to more than one, that of the most CPU time. `macOS` for the
    /// system's own programs, and nothing when it is not known.
    package let app: String?
    public let cpuTime: Duration
    /// The stretch in which they used it.
    public let over: Duration
    /// The resident memory of all of them together, at its highest.
    package let residentBytes: Int

    /// The CPU they used on average, in cores: 1 is all of one core, 100% on screen.
    public var cores: Double { over > .zero ? cpuTime / over : 0 }

    public init(name: String, app: String?, cpuTime: Duration, over: Duration, residentBytes: Int) {
        self.name = name
        self.app = app
        self.cpuTime = cpuTime
        self.over = over
        self.residentBytes = residentBytes
    }
}

/// The CPU time and the memory of the processes over a stretch, added up by name.
struct Usage {
    private struct Row {
        var cpuTimes: [String?: Duration] = [:]
        var residentBytes = 0
    }

    private(set) var over = Duration.zero
    private var rows: [String: Row] = [:]

    /// Nothing used, in no time.
    init() {}

    init(over: Duration) {
        self.over = over
    }

    /// Adds what some of the processes of this name used. Their memory is added to that of the others.
    mutating func add(_ name: String, app: String?, cpuTime: Duration, residentBytes: Int) {
        var row = rows[name] ?? Row()
        if cpuTime > .zero { row.cpuTimes[app, default: .zero] += cpuTime }
        // Figures of a damaged record can each be one that there is, and their sum not.
        let (sum, isTooMuch) = row.residentBytes.addingReportingOverflow(residentBytes)
        row.residentBytes = isTooMuch ? .max : sum
        rows[name] = row
    }

    /// Adds the stretch that comes after this one. The memory is the higher of the two.
    mutating func append(_ next: Usage) {
        over += next.over
        rows.merge(next.rows) { row, next in
            Row(
                cpuTimes: row.cpuTimes.merging(next.cpuTimes, uniquingKeysWith: +),
                residentBytes: max(row.residentBytes, next.residentBytes))
        }
    }

    /// Those that used any CPU time, the heaviest first.
    var heaviest: [ProcessUse] {
        rows.compactMap { name, row in
            let cpuTime = row.cpuTimes.values.reduce(.zero, +)
            guard cpuTime > .zero else { return nil }
            let app = row.cpuTimes.max { ($0.value, $1.key ?? "") < ($1.value, $0.key ?? "") }?.key
            return ProcessUse(
                name: name, app: app ?? nil, cpuTime: cpuTime, over: over,
                residentBytes: row.residentBytes)
        }
        .sorted { ($1.cpuTime, $0.name) < ($0.cpuTime, $1.name) }
    }
}

extension ProcessUse {
    /// The CPU as every list writes it, such as `24%`: of one core.
    package var cpuInWords: String { "\(Int((cores * 100).rounded()))%" }
}
