import LanternKit

/// A reader that gives what a test fills it with. Nothing means that the Mac does not give the value.
public struct PretendReader<Value: Sendable>: Reader {
    private let value: @Sendable () -> Value?

    public init(_ value: Value?) {
        self.init { value }
    }

    /// Asks for the value at each reading, so that it can change.
    public init(_ value: @escaping @Sendable () -> Value?) {
        self.value = value
    }

    public func read() -> Reading<Value> {
        Reading(value(), how: "pretended")
    }
}
