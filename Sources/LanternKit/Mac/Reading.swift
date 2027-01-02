/// What a reader gives: the value, or nothing when the Mac does not give it, and how it was asked.
public struct Reading<Value: Sendable>: Sendable {
    /// Nothing means that the Mac does not give the value: `not available` on screen.
    package let value: Value?
    /// The interface or the tool the value was read with, also when it gave nothing.
    package let how: String

    public init(_ value: Value?, how: String) {
        self.value = value
        self.how = how
    }
}

/// One kind of value, read from the Mac. Who needs the value takes this interface, never the real form.
///
/// A reading blocks its thread until the Mac answers.
public protocol Reader<Value>: Sendable {
    associatedtype Value: Sendable

    func read() -> Reading<Value>
}
