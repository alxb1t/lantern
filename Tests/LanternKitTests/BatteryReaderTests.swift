import LanternKit
import LanternPretend
import Testing

/// The battery, when `system_profiler` writes this.
private func battery(from outcome: ToolOutcome) -> Reading<Battery> {
    ProfilerBatteryReader(tools: PretendToolRunner([.systemProfiler(.battery): outcome])).read()
}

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
