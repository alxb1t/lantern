import LanternKit
import LanternPretend
import Testing

/// The temperatures, when the controller has the first sensors and the power unit the second.
private func reading(
    _ controller: KeyValuePairs<String, Double> = [:],
    _ powerUnit: KeyValuePairs<String, Double> = [:]
) -> Reading<Temperatures> {
    TemperatureReader(
        controller: PretendSensors(controller), powerUnit: PretendSensors(powerUnit)
    ).read()
}

@Test func theControllerIsAskedFirst() {
    let reading = reading(["Tp01": 41.5, "Ts0P": 30.25], ["PMU tdie1": 38])

    #expect(
        reading.value
            == Temperatures(
                source: .controller,
                sensors: [
                    Sensor(key: "Tp01", degrees: 41.5), Sensor(key: "Ts0P", degrees: 30.25),
                ]))
    #expect(reading.how == "AppleSMC")
}

@Test(arguments: [[:], ["Tp01": 0, "Te01": -4]] as [KeyValuePairs<String, Double>])
func withoutTheControllerThePowerUnitIsAsked(controller: KeyValuePairs<String, Double>) {
    let reading = reading(controller, ["PMU tdie1": 38])

    #expect(
        reading.value
            == Temperatures(
                source: .powerUnit, sensors: [Sensor(key: "PMU tdie1", degrees: 38)]))
    #expect(reading.how == "IOHIDEventSystemClient")
}

@Test func withoutASensorThereAreNoDegrees() {
    let reading = reading([:], ["PMU tcal": 51.9])

    #expect(reading.value == nil)
    #expect(reading.how == "AppleSMC, IOHIDEventSystemClient")
}

/// A sensor whose part sleeps gives 0, and some give a figure that no chip has.
@Test func whatIsNoTemperatureIsLeftOut() {
    let controller: KeyValuePairs = [
        "Tp01": 0, "Tp05": -20, "Tp09": 150, "Tp0D": .nan, "Tp0H": .infinity, "Tp0L": 0.5,
        "Tp0P": 104.5,
    ]
    // `PMU tcal` is what the others are measured against. It never changes.
    let powerUnit: KeyValuePairs = ["PMU tcal": 51.9, "PMU2 tcal": 51.9, "PMU tdie1": 38]

    #expect(reading(controller).value?.sensors.map(\.key) == ["Tp0L", "Tp0P"])
    #expect(reading([:], powerUnit).value?.sensors.map(\.key) == ["PMU tdie1"])
}

@Test func theHottestCoreIsOfEitherKind() {
    let fast = reading(["Tp01": 41, "Tp05": 47.5, "Te04": 44, "Tg0f": 60]).value
    let thrifty = reading(["Tp01": 41, "Te04": 44, "Tg0f": 60]).value

    #expect(fast?.hottestCore == Sensor(key: "Tp05", degrees: 47.5))
    #expect(thrifty?.hottestCore == Sensor(key: "Te04", degrees: 44))
}

@Test func withoutACoreNoneIsTheHottest() {
    #expect(reading(["Tg0f": 60]).value?.hottestCore == nil)
    // No sensor of the power unit is on a core, whatever it is called.
    #expect(reading([:], ["Tp01": 60]).value?.hottestCore == nil)
}

@Test func sensorsAreOfOneFamilyByTheirNames() {
    let controller = reading(["Tp05": 47.5, "Tg0f": 60, "Tp01": 41]).value
    let powerUnit = reading([:], ["PMU tdie1": 38, "PMU tdev12": 35, "PMU tdie10": 39.5]).value

    #expect(
        controller?.families == [
            Temperatures.Family(name: "Tg", count: 1, hottest: 60),
            Temperatures.Family(name: "Tp", count: 2, hottest: 47.5),
        ])
    #expect(
        powerUnit?.families == [
            Temperatures.Family(name: "PMU tdev", count: 1, hottest: 35),
            Temperatures.Family(name: "PMU tdie", count: 2, hottest: 39.5),
        ])
}
