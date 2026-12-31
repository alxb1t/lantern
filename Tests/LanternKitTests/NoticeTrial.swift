import Foundation
import LanternPretend

@testable import LanternKit

/// When the pretend time begins, `seconds` after it.
func noticeMorning(_ seconds: Double = 0) -> Date {
    Date(timeIntervalSince1970: 1_798_714_800 + seconds)
}

/// An engine that tells a pretend centre of a pretend Mac, on which the load is `high` on 10 cores in these stretches, in
/// seconds since the pretend time began, and `calm` else. One program takes 112% of a core.
struct NoticeTrial {
    let trial: EngineTrial
    let center: PretendNoticeCenter

    var time: PretendTime { trial.time }
    var folder: TemporaryFolder { trial.folder }
    var engine: Engine { trial.engine }

    /// Without a sender nothing is told. With a folder and a time of another trial it is a new start after it.
    init(
        busy: [Range<Double>] = [], high: Double = 189, calm: Double = 2,
        in folder: TemporaryFolder? = nil,
        time: PretendTime = PretendTime(), center: PretendNoticeCenter? = nil,
        onMains: Bool = true, isTold: Bool = true,
        changing: (inout Mac) -> Void = { _ in }
    ) async throws {
        let program = PretendProgram(id: 20, path: "/opt/acme/bin/loom", cores: 1.12)
        trial = try await EngineTrial(
            in: folder, time: time,
            load: { elapsed in busy.contains { $0.contains(elapsed / .seconds(1)) } ? high : calm },
            onMains: { _ in onMains }, processes: { [program].running(at: $0) },
            changing: changing)
        if let center {
            self.center = center
        } else {
            self.center = await PretendNoticeCenter()
        }
        if isTold { await tellThroughTheCenter() }
    }

    func tellThroughTheCenter() async {
        await engine.sendNotices(through: Notifier(center, settings: engine.settings))
    }

    /// Runs the engine to this second of the pretend time.
    func run(until seconds: Double) async {
        await trial.run(for: .seconds(seconds) - time.now.elapsed)
    }

    var sent: [Notice] {
        get async { await center.sent }
    }

    var titles: [String] {
        get async { await sent.map(\.title) }
    }
}
