import LanternKit
import LanternPretend
import Testing

@Test(arguments: [
    (LoadLevel.calm, Status.ok), (.busy, .ok), (.overloaded, .watch),
])
func theLoadIsNeverWorseThanWatch(level: LoadLevel, status: Status) {
    #expect(level.status == status)
}

@Test(arguments: [
    (100, Status.ok), (50, .ok), (49, .watch), (25, .watch), (24, .warn), (0, .warn),
])
func theDiskGoesByThePartThatIsFree(free: Int, status: Status) {
    #expect(Disk(bytes: 500, freeBytes: free).status == status)
}

/// System Information says `Normal` where the tool's JSON says `Good`. What the battery still holds is no state
/// (plan 06, D1): it has no *watch*.
@Test(arguments: [
    (81, "Good", Status.ok), (80, "Good", .ok), (79, "Normal", .ok), (12, "Normal", .ok),
    (99, "Service Recommended", .warn), (60, "Fair", .warn),
])
func theBatteryGoesByItsCondition(percent: Int, condition: String, status: Status) {
    let battery = Battery(cycles: 900, capacityPercent: percent, condition: condition)
    #expect(battery.status == status)
}

@Test(
    arguments: [
        ("Verified", nil, Status.ok), ("Verified", 79, .ok), ("Verified", 80, .watch),
        ("Verified", 100, .warn), ("Verified", 130, .warn), ("Failing", 2, .warn),
        ("Failing", nil, .warn),
        // Without the self-test nobody can say that all is well, but the wear can still be bad.
        (nil, 79, nil), (nil, 80, .watch), (nil, 100, .warn), (nil, nil, nil),
    ] as [(String?, Int?, Status?)])
func theDriveGoesByItsSelfTestAndItsWear(selfTest: String?, wear: Int?, status: Status?) {
    let log = wear.map { DriveLog(criticalWarning: 0, percentageUsed: $0, bytesWritten: 0) }
    #expect(Drive(selfTest: selfTest, log: log).status == status)
}

@Test(arguments: [
    (HeatState.nominal, Status.ok), (.fair, .ok), (.serious, .watch), (.critical, .warn),
])
func theHeatGoesByTheThermalState(state: HeatState, status: Status) {
    #expect(state.status == status)
}

@Test(arguments: [
    (MemoryPressure.normal, Status.ok), (.warning, .watch), (.critical, .warn),
])
func theMemoryGoesByThePressure(pressure: MemoryPressure, status: Status) {
    #expect(pressure.status == status)
}

@Test(arguments: [
    (ServiceState.running, Status.ok), (.idle, .ok), (.failing, .watch), (.crashLooping, .warn),
])
func aServiceGoesByWhatItDoes(state: ServiceState, status: Status) {
    #expect(state.status == status)
}

@Test(
    arguments: [
        (412, LastExit.code(1), 0, ServiceState.running), (412, .code(1), 4, .running),
        (nil, .never, 0, .idle), (nil, .code(0), 0, .idle), (nil, .code(1), 0, .failing),
        (nil, .signal(11), 4, .failing),
        // macOS ends an idle service with 9, and asks one to end with 15.
        (nil, .signal(9), 0, .idle), (nil, .signal(15), 0, .idle),
        // Five in ten minutes, whether it runs at the moment or not.
        (nil, .code(1), 5, .crashLooping), (412, .code(1), 5, .crashLooping),
    ] as [(Int32?, LastExit, Int, ServiceState)])
func theStateOfAServiceComesFromItsProcessItsLastExitAndItsFailedStarts(
    id: Int32?, lastExit: LastExit, failedStarts: Int, state: ServiceState
) {
    #expect(
        ServiceState(
            processID: id, lastExit: lastExit, failedStarts: failedStarts, isApples: false)
            == state)
}

/// One of Apple's that ended with an error is idle: nobody but Apple can mend it, and its runs are not counted. A
/// crash loop is one for any service.
@Test(
    arguments: [
        (nil, LastExit.code(1), 0, ServiceState.idle), (nil, .signal(11), 4, .idle),
        (nil, .code(0), 0, .idle), (412, .code(1), 0, .running),
        (nil, .code(1), 5, .crashLooping), (412, .code(1), 5, .crashLooping),
    ] as [(Int32?, LastExit, Int, ServiceState)])
func aServiceOfApplesIsNotFailingByItsLastExit(
    id: Int32?, lastExit: LastExit, failedStarts: Int, state: ServiceState
) {
    #expect(
        ServiceState(processID: id, lastExit: lastExit, failedStarts: failedStarts, isApples: true)
            == state)
}
