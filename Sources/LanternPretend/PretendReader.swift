import LanternKit

/// A reader that gives what a test fills it with. Nothing means that the Mac does not give the value.
public struct PretendReader<Value: Sendable>: Reader {
    private let value: Value?

    public init(_ value: Value?) {
        self.value = value
    }

    public func read() -> Reading<Value> {
        Reading(value, how: "pretended")
    }
}
