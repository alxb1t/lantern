import LanternKit
import LanternPretend
import Testing

/// The battery, when `system_profiler` writes this and the registry gives that.
private func battery(from outcome: ToolOutcome, designCycles: Int? = nil) -> Reading<Battery> {
    ProfilerBatteryReader(
        tools: PretendToolRunner([.systemProfiler(.battery): outcome]),
        registry: PretendBatteryRegistry(designCycles: designCycles)
    ).read()
}

/// What the tool writes of a battery, but for all that is not read.
private let healthy = """
    { "SPPowerDataType" : [ { "sppower_battery_health_info" : {
        "sppower_battery_cycle_count" : 312, "sppower_battery_health" : "Good",
        "sppower_battery_health_maximum_capacity" : "91%" } } ] }
    """

@Test func systemInformationGivesTheHealthOfTheBattery() {
    let output = """
        {
          "SPPowerDataType" : [
            {
              "_name" : "spbattery_information",
              "sppower_battery_charge_info" : {
                "sppower_battery_at_warn_level" : "FALSE",
                "sppower_battery_state_of_charge" : 57
              },
              "sppower_battery_health_info" : {
                "sppower_battery_cycle_count" : 312,
                "sppower_battery_health" : "Good",
                "sppower_battery_health_maximum_capacity" : "91%"
              },
              "sppower_battery_model_info" : {
                "sppower_battery_device_name" : "loom"
              }
            },
            {
              "_name" : "sppower_information",
              "AC Power" : { "Display Sleep Timer" : 10 }
            }
          ]
        }
        """

    let reading = battery(from: .output(output))

    #expect(reading.value == Battery(cycles: 312, capacityPercent: 91, condition: "Good"))
    #expect(reading.how == "/usr/sbin/system_profiler SPPowerDataType")
}

/// The tool does not say them.
@Test func theRegistryGivesTheCyclesThatTheBatteryIsMadeFor() {
    let reading = battery(from: .output(healthy), designCycles: 1_000)

    #expect(
        reading.value
            == Battery(cycles: 312, capacityPercent: 91, condition: "Good", designCycles: 1_000))
}

@Test(arguments: [nil, 0, -1])
func withoutThemInTheRegistryTheBatteryReadsAsBefore(designCycles: Int?) {
    let reading = battery(from: .output(healthy), designCycles: designCycles)

    #expect(reading.value == Battery(cycles: 312, capacityPercent: 91, condition: "Good"))
}

/// A Mac that stands on a desk has the settings of its power there, and no battery.
@Test(arguments: [
    ToolOutcome.output(#"{ "SPPowerDataType" : [ { "_name" : "sppower_information" } ] }"#),
    .output(#"{ "SPPowerDataType" : [ ] }"#), .output("{ }"), .output(""), .output("no such type"),
    .failed(1), .late, .notStarted,
])
func withoutABatteryThereIsNoHealth(outcome: ToolOutcome) {
    #expect(battery(from: outcome).value == nil)
}

/// A figure that is missing is no zero.
@Test(arguments: [
    #""sppower_battery_health" : "Good", "sppower_battery_health_maximum_capacity" : "91%""#,
    #""sppower_battery_cycle_count" : 312, "sppower_battery_health" : "Good""#,
    #""sppower_battery_cycle_count" : 312, "sppower_battery_health_maximum_capacity" : "91%""#,
    """
    "sppower_battery_cycle_count" : 312, "sppower_battery_health" : "Good",
    "sppower_battery_health_maximum_capacity" : "unknown"
    """,
])
func aBatteryThatSaysHalfIsNotAvailable(health: String) {
    let output = """
        { "SPPowerDataType" : [ { "sppower_battery_health_info" : { \(health) } } ] }
        """

    #expect(battery(from: .output(output)).value == nil)
}
