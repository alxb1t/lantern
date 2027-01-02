import Darwin

/// The memory of the Mac, and the swap: the part of it that macOS keeps on the disk for want of room.
public struct Memory: Codable, Equatable, Sendable {
    package let bytes: Int
    /// The room that macOS has made for swap by now. It makes more when it needs it, and may have made none.
    package let swapBytes: Int
    package let swapUsedBytes: Int

    public init(bytes: Int, swapBytes: Int, swapUsedBytes: Int) {
        self.bytes = bytes
        self.swapBytes = swapBytes
        self.swapUsedBytes = swapUsedBytes
    }
}

/// The memory, by the values that the system keeps under a name.
public struct SysctlMemoryReader: Reader {
    private let size: @Sendable () -> UInt64?
    private let swap: @Sendable () -> xsw_usage?

    /// Asks this Mac.
    public init() {
        self.init(
            size: { systemValue("hw.memsize", in: UInt64()) },
            swap: { systemValue("vm.swapusage", in: xsw_usage()) })
    }

    /// Takes the two values, as the system keeps them, from here.
    init(size: @escaping @Sendable () -> UInt64?, swap: @escaping @Sendable () -> xsw_usage?) {
        self.size = size
        self.swap = swap
    }

    public func read() -> Reading<Memory> {
        var memory: Memory?
        if let size = size(), let swap = swap() {
            memory = Memory(
                bytes: Int(size), swapBytes: Int(swap.xsu_total), swapUsedBytes: Int(swap.xsu_used))
        }
        return Reading(memory, how: "sysctl hw.memsize, vm.swapusage")
    }
}

/// How short of memory macOS says it is. The numbers are those of `dispatch/source.h`.
public enum MemoryPressure: UInt32, Codable, Sendable {
    case normal = 1
    case warning = 2
    case critical = 4
}

/// The memory pressure, by the value that the system keeps under a name.
public struct SysctlPressureReader: Reader {
    private static let name = "kern.memorystatus_vm_pressure_level"
    private let level: @Sendable () -> UInt32?

    /// Asks this Mac.
    public init() {
        self.init { systemValue(Self.name, in: UInt32()) }
    }

    /// Takes the level, as the system keeps it, from here.
    init(level: @escaping @Sendable () -> UInt32?) {
        self.level = level
    }

    public func read() -> Reading<MemoryPressure> {
        Reading(level().flatMap(MemoryPressure.init), how: "sysctl \(Self.name)")
    }
}

/// The value that the system keeps under this name, in the form of the empty one that is given. Nothing when
/// it has none, or one of another size.
private func systemValue<Value: BitwiseCopyable>(_ name: String, in empty: Value) -> Value? {
    var value = empty
    var size = MemoryLayout<Value>.size
    guard sysctlbyname(name, &value, &size, nil, 0) == 0, size == MemoryLayout<Value>.size
    else { return nil }
    return value
}
