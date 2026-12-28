import LanternKit
import LanternPretend
import Testing

/// The power, when the system describes its sources so.
private func power(from sources: [[String: any Sendable]]?) -> Power? {
    PowerReader(sources: PretendPowerSources(sources)).read().value
}

/// A battery of the Mac's own, as the system describes it.
private func battery(_ state: String, charge: Int, of full: Int = 100) -> [String: any Sendable] {
    [
        "Name": "loom", "Type": "InternalBattery", "Is Present": true, "Power Source State": state,
        "Current Capacity": charge, "Max Capacity": full,
    ]
}

@Test func onMainsTheBatteryHasACharge() {
    #expect(power(from: [battery("AC Power", charge: 80)]) == Power(isOnMains: true, charge: 80))
}

@Test func withoutMainsTheMacRunsOnItsBattery() {
    #expect(
        power(from: [battery("Battery Power", charge: 57)]) == Power(isOnMains: false, charge: 57))
}

@Test func theChargeIsAPartOfWhatTheBatteryHolds() {
    #expect(power(from: [battery("AC Power", charge: 3_001, of: 6_000)])?.charge == 50)
}

@Test func withoutABatteryTheMacIsOnMains() {
    #expect(power(from: []) == Power(isOnMains: true, charge: nil))
}

/// Neither a battery beside the Mac, which powers a whole desk, nor a slot without one is the Mac's own.
@Test func anotherBatteryIsNotTheMacs() {
    var other = battery("Battery Power", charge: 40)
    other["Type"] = "UPS"
    var none = battery("Battery Power", charge: 0)
    none["Is Present"] = false

    #expect(power(from: [other, none]) == Power(isOnMains: true, charge: nil))
    #expect(
        power(from: [other, battery("AC Power", charge: 80)]) == Power(isOnMains: true, charge: 80))
}

@Test func aBatteryThatDoesNotSayItsChargeIsStillInUse() {
    var silent = battery("Battery Power", charge: 57)
    silent["Current Capacity"] = nil

    #expect(power(from: [silent]) == Power(isOnMains: false, charge: nil))
    #expect(
        power(from: [battery("Battery Power", charge: 57, of: 0)])
            == Power(isOnMains: false, charge: nil))
}

@Test func whenTheSystemDoesNotAnswerThePowerIsNotKnown() {
    let reading = PowerReader(sources: PretendPowerSources(nil)).read()

    #expect(reading.value == nil)
    #expect(reading.how == "IOPSCopyPowerSourcesInfo")
}
