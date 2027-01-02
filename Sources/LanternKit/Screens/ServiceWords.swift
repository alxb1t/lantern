/// The words of the list of services.
extension ServiceOwner {
    /// The title of its group.
    public var title: String {
        switch self {
        case .mine: "Mine"
        case .otherSoftware: "Other software"
        case .apple: "Apple"
        }
    }
}

extension ServiceState {
    package var words: String {
        switch self {
        case .idle: "idle"
        case .running: "running"
        case .failing: "failing"
        case .crashLooping: "crash-looping"
        }
    }
}

extension LastExit {
    /// As the column *Last exit* has it.
    public var inColumn: String {
        switch self {
        case .never: "none"
        case .code(let code): "\(code)"
        case .signal(let signal): "signal \(signal)"
        }
    }
}

extension [KnownService] {
    /// How many there are, and how many of them are not well: `568 services, 1 failing`.
    public var headline: String {
        let looping = count { $0.state == .crashLooping }
        let failing = count { $0.state == .failing }
        var words = ["\(count) service\(count == 1 ? "" : "s")"]
        if looping > 0 { words.append("\(looping) crash-looping") }
        if failing > 0 { words.append("\(failing) failing") }
        if looping + failing == 0 { words.append("none failing") }
        return words.joined(separator: ", ")
    }
}
