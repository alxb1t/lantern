import Foundation

extension Engine {
    /// A record that cannot be read is told of when a row is written. Here it is as one without a history.
    public var loadDay: LoadDay {
        let moment = time.now.date
        let stretch = DateInterval(start: moment - LoadDay.length - 60, end: moment)
        let load = now?.load
        do {
            let rows = try minutes(in: stretch)
            return LoadDay(
                rows: rows, peaks: try peaks(in: stretch), at: moment, now: load,
                cores: cores ?? rows.last?.cores, historyBegan: try historyBegan(),
                cpuTimes: Dictionary(
                    uniqueKeysWithValues: try cpuTime(over: .day).map { ($0.name, $0.cpuTime) }))
        } catch {
            return LoadDay(at: moment, now: load, cores: cores)
        }
    }
}

extension Engine {
    /// A record that cannot be read is told of when a row is written. Here it says nothing of the choice.
    public func answer(to choice: LoadChoice) -> LoadAnswer {
        LoadAnswer(
            choice: choice, silence: (try? silence(in: choice.stretch)) ?? nil,
            processes: (try? processes(in: choice.stretch)) ?? [],
            load: (try? minutes(in: choice.stretch))?.map(\.load).max())
    }
}
