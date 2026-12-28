import Foundation

/// One copy of the app runs at a time (plan 02, D13). The first has a port under its bundle identifier, through which a second
/// asks it to open its window. No two processes can have one name, and macOS takes the port back however a process ends.
/// A trial has an identifier of its own, and so never meets the app of the operator.
@MainActor
public final class OneCopy {
    public enum Start {
        /// No other runs. It is for the app to keep.
        case first(OneCopy)
        /// Another runs, and opens its window.
        case second
        /// Another runs, and says nothing.
        case noAnswer
    }

    /// What the first says to a second.
    enum Answer: UInt8 {
        case opens = 1
        /// It is about to end: the second waits for that, and is the first then.
        case ends = 2
    }

    private var port: CFMessagePort?
    fileprivate private(set) var answer: () -> Answer = { .ends }

    private init?(_ name: String) {
        var context = CFMessagePortContext()
        context.info = Unmanaged.passUnretained(self).toOpaque()
        port = CFMessagePortCreateLocal(nil, name as CFString, isAsked, &context, nil)
        if port == nil { return nil }
    }

    isolated deinit {
        if let port { CFMessagePortInvalidate(port) }
    }

    /// Called before anything else of the app is there. It waits when it has to, and no longer than it has patience.
    public static func start(as name: String, patience: Duration = .seconds(10)) -> Start {
        let end = ContinuousClock.now + patience
        repeat {
            if let other = CFMessagePortCreateRemote(nil, name as CFString) {
                if ask(other, for: end - ContinuousClock.now) == .opens { return .second }
            } else if let first = OneCopy(name) {
                return .first(first)
            }
            Thread.sleep(forTimeInterval: 0.1)
        } while ContinuousClock.now < end
        return .noAnswer
    }

    /// Nothing when it says nothing for so long, or has gone.
    nonisolated private static func ask(_ other: CFMessagePort, for time: Duration) -> Answer? {
        var said: Unmanaged<CFData>?
        let seconds = max(time / .seconds(1), 0.1)
        let result = CFMessagePortSendRequest(
            other, 0, nil, seconds, seconds, CFRunLoopMode.defaultMode.rawValue, &said)
        guard result == kCFMessagePortSuccess, let said else { return nil }
        return (said.takeRetainedValue() as Data).first.flatMap(Answer.init)
    }

    /// From now on it answers, also those that have asked before.
    func listen(_ answer: @escaping () -> Answer) {
        self.answer = answer
        let source = CFMessagePortCreateRunLoopSource(nil, port, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
    }
}

/// The port calls it on the main thread, whose loop it is a part of.
private func isAsked(
    _: CFMessagePort?, _: Int32, _: CFData?, copy: UnsafeMutableRawPointer?
) -> Unmanaged<CFData>? {
    let address = Int(bitPattern: copy)
    let answer = MainActor.assumeIsolated {
        UnsafeRawPointer(bitPattern: address).map {
            Unmanaged<OneCopy>.fromOpaque($0).takeUnretainedValue().answer()
        }
    }
    return answer.map { Unmanaged.passRetained(Data([$0.rawValue]) as CFData) }
}
