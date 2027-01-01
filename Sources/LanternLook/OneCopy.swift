import Foundation
import LanternKit

/// One copy of the app runs at a time (plan 02, D13; plan 11, D7). A running copy holds the lock of its data folder,
/// and has a port under its bundle identifier, through which a second asks it to open its window. The lock says that a
/// copy runs: a name in the session is had by whoever asks first. It does not hold against a program that goes for the
/// lock itself (`CopyLock`). macOS takes both back however a process ends.
/// A trial has an identifier and a folder of its own, and so never meets the app of the operator.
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

    private var lock: CopyLock?
    private var port: CFMessagePort?
    fileprivate private(set) var answer: () -> CopyAnswer = { .ends }

    /// Without a port.
    private init() {}

    /// With the port under this name, or nothing when somebody has it.
    private init?(_ name: String) {
        var context = CFMessagePortContext()
        context.info = Unmanaged.passUnretained(self).toOpaque()
        guard let made = CFMessagePortCreateLocal(nil, name as CFString, isAsked, &context, nil)
        else { return nil }
        // A name that this process has already is answered with the port that it has, which is another's.
        var has = CFMessagePortContext()
        CFMessagePortGetContext(made, &has)
        guard has.info == context.info else { return nil }
        port = made
    }

    isolated deinit {
        if let port { CFMessagePortInvalidate(port) }
    }

    /// Whether the port is this copy's. Else somebody else has the name, and it cannot be asked for its window.
    public var canBeAsked: Bool { port != nil }

    /// Called before anything of the data `folder` is read or written. It waits when it has to, and no longer than it
    /// has patience. Where there is no folder, or no lock can be had in it, the port alone says whether a copy runs:
    /// the app then starts, and shows what is the matter with its folder.
    public static func start(
        as name: String, in folder: URL?, patience: Duration = .seconds(10),
        say: @escaping @MainActor (String) -> Void
    ) -> Start {
        let noLock = { (error: any Error) in
            say("The lock of \(Lantern.name) cannot be had: \(error)")
        }
        var lock: CopyLock?
        if let folder {
            do { lock = try CopyLock(in: folder) } catch { noLock(error) }
        }
        let port = Port(name: name)
        switch CopyStart.of(lock: lock, port: port, patience: patience, trouble: noLock) {
        case .first(let held):
            let copy = held ?? OneCopy()
            copy.lock = lock
            return .first(copy)
        case .second: return .second
        case .noAnswer: return .noAnswer
        }
    }

    /// The port of the system, as the steps of a start use it.
    private struct Port: CopyPort {
        let name: String

        func take() -> OneCopy? { OneCopy(name) }

        /// Nothing when nobody has the name, or it says nothing for so long, or has gone.
        func ask(for time: Duration) -> CopyAnswer? {
            guard let other = CFMessagePortCreateRemote(nil, name as CFString) else { return nil }
            var said: Unmanaged<CFData>?
            let seconds = max(time / .seconds(1), 0.1)
            let result = CFMessagePortSendRequest(
                other, 0, nil, seconds, seconds, CFRunLoopMode.defaultMode.rawValue, &said)
            guard result == kCFMessagePortSuccess, let said else { return nil }
            return (said.takeRetainedValue() as Data).first.flatMap(CopyAnswer.init)
        }
    }

    /// From now on it answers, also those that have asked before.
    func listen(_ answer: @escaping () -> CopyAnswer) {
        self.answer = answer
        guard let port else { return }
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
