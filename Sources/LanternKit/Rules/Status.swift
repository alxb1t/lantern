/// How something stands, by the fixed rules of the design (`docs/design/SPEC.md`, section 2) and the limits in
/// `Limits`. What is not available has none.
public enum Status: Int, Comparable, CaseIterable, Sendable {
    case ok
    case watch
    case warn

    public static func < (one: Status, other: Status) -> Bool { one.rawValue < other.rawValue }
}

extension LoadLevel {
    public var status: Status { isOverloaded ? .watch : .ok }
}
