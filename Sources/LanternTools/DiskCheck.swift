import Foundation
import LanternKit

/// `make disk` (plan 05, D3): the known places that macOS does not guard, scanned at the lowest priority, and their
/// sizes set against those of `du -sk`. It starts no process: who calls it runs `du`, after the scan.
public struct DiskCheck {
    /// The places that are read. Of the others macOS may ask the user, and no session answers such a question.
    static let places: [KnownPlace] = [.toolCaches, .npmCache, .goModules, .ollamaModels]
    private static let furthestApart = 5.0
    /// Stands for the size of a place that was not allowed, from `scan` to `compare`.
    private static let refused = "refused"

    /// What a scan has to say.
    public struct Scanned {
        public let report: String
        /// A line for each place that is there: its size in bytes, or why it has none, a tab, and its path.
        public let toCompare: String
    }

    /// How the sizes and those of `du` are apart.
    public struct Compared {
        public let report: String
        /// Whether each is within 5% of what `du` gave.
        public let isWithin: Bool
    }

    private let home: String
    private let folders: any FolderScanner
    private let lowerPriority: () -> Void
    private let cpuTime: () -> Duration

    public init(_ mac: Mac) {
        self.init(mac, lowerPriority: ScanThread.lowerPriority, cpuTime: { ScanThread.cpuTime })
    }

    init(_ mac: Mac, lowerPriority: @escaping () -> Void, cpuTime: @escaping () -> Duration) {
        home = mac.home
        folders = mac.folders
        self.lowerPriority = lowerPriority
        self.cpuTime = cpuTime
    }

    /// Scans on the calling thread, which keeps the lowest priority.
    public func scan(timedBy timer: some Clock<Duration> = ContinuousClock()) -> Scanned {
        lowerPriority()
        var lines = ["The places that macOS does not guard, read at the lowest priority", ""]
        var toCompare = ""
        var bytes = 0
        var (time, cpu) = (Duration.zero, Duration.zero)
        for place in Self.places {
            let path = place.path(in: home)
            let (start, cpuStart) = (timer.now, cpuTime())
            let answer = folders.measure(path, goesOn: { true })
            let (took, used) = (start.duration(to: timer.now), cpuTime() - cpuStart)
            time += took
            cpu += used
            let words =
                switch answer {
                case .read(let use):
                    "\(size(use.bytes)), last used \(day(use.lastUsed)), \(use.refused) refused; "
                        + cost(took, used)
                case .notFound: "not found"
                case .notAllowed: "not allowed"
                case .notOnThisMac: FolderAnswer.notOnThisMacWords
                case .notRead, nil: "not measured to its end"
                }
            lines.append(line(path, words))
            switch answer {
            case .read(let use):
                bytes += use.bytes
                toCompare += "\(use.bytes)\t\(path)\n"
            // A walk that an error has cut off is no size, and no success.
            case .notRead, nil: toCompare += "-\t\(path)\n"
            case .notAllowed: toCompare += "\(Self.refused)\t\(path)\n"
            // What is not there, or not here, has no size to compare.
            case .notFound, .notOnThisMac: break
            }
        }
        lines.append("In all".padded(to: 16) + "  \(size(bytes)); \(cost(time, cpu))")
        return Scanned(report: lines.joined(separator: "\n"), toCompare: toCompare)
    }

    /// `du` is what `du -sk` has printed for the paths of `scanned`.
    public func compare(scanned: String, du: String) -> Compared {
        var kilobytes: [Substring: Int] = [:]
        for line in du.split(separator: "\n") {
            let parts = line.split(separator: "\t", maxSplits: 1)
            if parts.count == 2 { kilobytes[parts[1]] = Int(parts[0]) }
        }
        var isWithin = true
        let lines = scanned.split(separator: "\n").map { row in
            let parts = row.split(separator: "\t", maxSplits: 1)
            let path = parts.last ?? ""
            guard parts.count == 2, let ours = Int(parts[0]) else {
                isWithin = false
                let why = parts.first ?? ""
                return line(
                    String(path), why == Self.refused ? "not allowed" : "not measured to its end")
            }
            guard let theirs = kilobytes[path].map({ $0 * 1024 }) else {
                isWithin = false
                return line(String(path), "\(ours) bytes, du gave no size")
            }
            let apart =
                theirs == 0
                ? (ours == 0 ? 0 : 100) : Double(abs(ours - theirs)) * 100 / Double(theirs)
            let isNear = apart <= Self.furthestApart
            isWithin = isWithin && isNear
            return line(
                String(path),
                "\(ours) bytes, du \(theirs) bytes, \(String(format: "%.1f", apart))% apart"
                    + (isNear ? "" : ": above 5%"))
        }
        return Compared(
            report: lines.isEmpty ? "No place to set against du" : lines.joined(separator: "\n"),
            isWithin: isWithin)
    }

    private func line(_ path: String, _ words: String) -> String {
        let short = path.hasPrefix(home + "/") ? "~" + path.dropFirst(home.count) : path
        return "\(short.padded(to: 16))  \(words)"
    }

    private func size(_ bytes: Int) -> String {
        "\(BytesInWords.onDisk(bytes)), \(bytes) bytes"
    }

    private func day(_ date: Date?) -> String {
        date?.formatted(.iso8601.year().month().day()) ?? "never"
    }

    private func cost(_ time: Duration, _ cpu: Duration) -> String {
        "\(seconds(time)), CPU \(seconds(cpu))"
    }

    private func seconds(_ time: Duration) -> String {
        String(format: "%.1f s", time / .seconds(1))
    }
}
