import Foundation
import LanternPretend
import Synchronization

@testable import LanternKit

/// A pretend scanner that waits at some paths until the test lets it go, and that notes what it was asked for. A deaf one
/// does not ask whether to go on while it waits, as when macOS is asking the user.
final class GateScanner: FolderScanner {
    private let inner: Mutex<any FolderScanner>
    private let gates: Mutex<[String: DispatchSemaphore]>
    private let isDeaf: Bool
    private let notes = Mutex<(asked: [String], cut: [String])>(([], []))
    /// Each path at which it has come to wait, as it comes.
    let arrivals: AsyncStream<String>
    private let arrival: AsyncStream<String>.Continuation

    init(_ inner: any FolderScanner, holding paths: [String] = [], isDeaf: Bool = false) {
        self.inner = Mutex(inner)
        gates = Mutex(
            Dictionary(uniqueKeysWithValues: paths.map { ($0, DispatchSemaphore(value: 0)) }))
        self.isDeaf = isDeaf
        (arrivals, arrival) = AsyncStream.makeStream(of: String.self)
    }

    /// The folders that were measured, and the code folders, in the order in which they were asked for.
    var asked: [String] { notes.withLock(\.asked) }
    /// Those at which it was told to give up.
    var cut: [String] { notes.withLock(\.cut) }

    /// Lets one wait at this path go on, also one that has not begun yet.
    func letGo(_ path: String) { gate(at: path)?.signal() }

    /// Takes a gate away for who comes later. Whoever waits there goes on waiting until the gate that this gives is
    /// signalled.
    func lift(_ path: String) -> DispatchSemaphore? {
        gates.withLock { $0.removeValue(forKey: path) }
    }

    private func gate(at path: String) -> DispatchSemaphore? { gates.withLock { $0[path] } }

    /// Lets all go, for good.
    func open() {
        for gate in gates.withLock({ Array($0.values) }) {
            for _ in 0..<100 { gate.signal() }
        }
    }

    /// From now on the folders are as this one has them.
    func now(_ scanner: any FolderScanner) { inner.withLock { $0 = scanner } }

    private var current: any FolderScanner { inner.withLock(\.self) }

    /// Waits until it has come to a gate, and gives that path.
    func arrival() async -> String? {
        for await path in arrivals { return path }
        return nil
    }

    private func pass(_ path: String, goesOn: () -> Bool) -> Bool {
        notes.withLock { $0.asked.append(path) }
        guard let gate = gate(at: path) else { return goesOn() }
        arrival.yield(path)
        if isDeaf {
            gate.wait()
            return goesOn()
        }
        while gate.wait(timeout: .now() + 0.005) == .timedOut {
            if !goesOn() {
                notes.withLock { $0.cut.append(path) }
                return false
            }
        }
        return goesOn()
    }

    func measure(_ path: String, goesOn: () -> Bool) -> FolderAnswer? {
        pass(path, goesOn: goesOn) ? current.measure(path, goesOn: goesOn) : nil
    }

    func projects(in codeFolder: String, goesOn: () -> Bool) -> [DependencyProject]? {
        pass(codeFolder, goesOn: goesOn)
            ? current.projects(in: codeFolder, goesOn: goesOn) : nil
    }

    func isFolder(_ path: String) -> Bool { current.isFolder(path) }

    func opens(_ path: String) -> Bool { current.opens(path) }

    func isElsewhere(_ path: String) -> Bool { current.isElsewhere(path) }
}
