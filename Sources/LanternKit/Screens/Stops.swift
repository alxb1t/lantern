/// The stops of the keyboard in a list that is one stop of Tab, from the top.
extension Array where Element: Equatable {
    /// The stop so far further on, and the first without one before. At the ends it stays.
    public func stop(after stop: Element?, by step: Int) -> Element? {
        guard let stop, let place = firstIndex(of: stop) else { return first }
        return self[Swift.min(Swift.max(place + step, 0), count - 1)]
    }

    /// Where the keyboard is after the list has changed: at the same stop, and when that is gone, at its place.
    public func kept(_ stop: Element?, from old: [Element]) -> Element? {
        guard let stop else { return nil }
        if contains(stop) { return stop }
        guard let place = old.firstIndex(of: stop), !isEmpty else { return nil }
        return self[Swift.min(place, count - 1)]
    }
}
