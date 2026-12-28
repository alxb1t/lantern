import Darwin
import Foundation
import Testing

@testable import LanternKit

/// Works on the calling thread until its CPU time has grown by so much.
private func work(for share: Duration) {
    let start = ScanThread.cpuTime
    let end = ContinuousClock.now + .seconds(60)
    var sum = 0
    while ScanThread.cpuTime - start < share, ContinuousClock.now < end {
        for number in 0..<1000 { sum &+= number }
    }
    precondition(sum > 0)
}

/// Runs this on a thread of its own, and waits until it is done.
private func onAThreadOfItsOwn<Value: Sendable>(
    _ run: @escaping @Sendable () -> Value
) async -> Value {
    await withCheckedContinuation { continuation in
        Thread { continuation.resume(returning: run()) }.start()
    }
}

@Test func theCPUTimeIsThatOfTheCallingThread() async {
    let (idle, busy) = await onAThreadOfItsOwn {
        let start = ScanThread.cpuTime
        // What another thread works is not counted here.
        let done = DispatchSemaphore(value: 0)
        Thread {
            work(for: .milliseconds(200))
            done.signal()
        }.start()
        done.wait()
        let idle = ScanThread.cpuTime - start
        work(for: .milliseconds(20))
        return (idle, ScanThread.cpuTime - start - idle)
    }
    #expect(idle < .milliseconds(100))
    #expect(busy >= .milliseconds(20))
}

/// A thread in this state is the last to get the processor and the disk. The thread of the test keeps its own.
@Test func aThreadCanGiveWayToAllOthers() async {
    let background = await onAThreadOfItsOwn {
        ScanThread.lowerPriority()
        return getpriority(PRIO_DARWIN_THREAD, 0)
    }
    #expect(background == 1)
}
