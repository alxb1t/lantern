/// How far the schedule gives way: how far apart two readings are at the least. Nothing leaves one as it is.
package struct GivingWay: Equatable, Sendable {
    package let services: Duration
    package let processes: Duration?

    init(services: Duration, processes: Duration? = nil) {
        self.services = services
        self.processes = processes
    }
}

/// Follows what the engine costs, and says how far the schedule gives way for it (plan 01, D3).
///
/// The limit is one for the average over a day. A step is taken when that is above it, and when what was used since the
/// last step is so too: else the last one was enough, and the average only has to come down. The way back begins when
/// both are far below it, and waits longer between two steps, so that it does not swing to and fro.
struct Thrift {
    /// The time between two looks at the cost, while the Mac was awake.
    fileprivate struct Stretch {
        let end: Duration
        let length: Duration
        let cpuTime: Duration
        let hadScreen: Bool
    }
    private var stretches: [Stretch] = []
    private var last: (cpuTime: Duration, awake: Duration)?
    private var step = 0
    private var stepTaken = Duration.zero

    var givesWay: GivingWay? { step > 0 ? Limits.givingWay[step - 1] : nil }

    /// Takes the CPU time that was used until this moment, by the time that stands still in a sleep. A screen makes the
    /// engine cost more, on purpose: `hadScreen` says whether one was open since the time before.
    mutating func take(_ cpuTime: Duration, at awake: Duration, hadScreen: Bool) {
        guard let last else {
            last = (cpuTime, awake)
            stepTaken = awake
            return
        }
        guard awake > last.awake else { return }
        self.last = (cpuTime, awake)
        stretches.append(
            Stretch(
                end: awake, length: awake - last.awake, cpuTime: cpuTime - last.cpuTime,
                hadScreen: hadScreen))
        stretches.removeAll { $0.end <= awake - Limits.costDay }
        takeStep(at: awake)
    }

    private mutating func takeStep(at awake: Duration) {
        guard let overADay, let now = rate(of: stretches.filter { $0.end > stepTaken }) else {
            return
        }
        if min(overADay, now) > Limits.cost {
            guard step < Limits.givingWay.count else { return }
            step += 1
        } else if max(overADay, now) < Limits.cost * Limits.costWithRoom {
            guard step > 0, awake - stepTaken >= Limits.wayBack else { return }
            step -= 1
        } else {
            return
        }
        stepTaken = awake
    }

    /// The CPU used on average over the last day, as a part of one core. Before there is a day of it, the rest is taken
    /// to be as the time without a screen was. So a short look counts as what it is in a day, also in the first hour.
    /// Nothing while it is too early to say.
    var overADay: Double? {
        guard let rate = rate(of: stretches) else { return nil }
        let looks = stretches.filter(\.hadScreen)
        let rest = max(.zero, Limits.costDay - looks.length)
        return (rest * rate + looks.cpuTime) / Limits.costDay
    }

    /// The CPU used without a screen, as a part of one core. When there was next to no time without one, of all the
    /// time.
    private func rate(of stretches: [Stretch]) -> Double? {
        let calm = stretches.filter { !$0.hadScreen }
        if calm.length >= Limits.costIsKnown { return calm.cpuTime / calm.length }
        guard stretches.length >= Limits.costIsKnownWithScreen else { return nil }
        return stretches.cpuTime / stretches.length
    }
}

extension [Thrift.Stretch] {
    fileprivate var length: Duration { reduce(.zero) { $0 + $1.length } }
    fileprivate var cpuTime: Duration { reduce(.zero) { $0 + $1.cpuTime } }
}
