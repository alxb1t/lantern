import LanternKit
import LanternPretend
import Testing

@testable import LanternLook

private func row(
    _ name: String, status: Status? = nil, figure: HealthRow.Figure, unit: String? = nil,
    line: String? = nil
) -> HealthRow {
    HealthRow(
        value: .battery, name: name, status: status, figure: figure, unit: unit, line: line,
        trend: nil)
}

/// VoiceOver says a row as one element: its name, its state, the figure with its unit, and the line.
@Test func aRowOfHealthIsSaidAsOne() {
    let worn = row(
        "Battery", status: .warn, figure: .value("78%"), unit: "of design capacity",
        line: "Condition: Service recommended.")
    #expect(
        worn.spoken == "Battery, warn, 78% of design capacity, Condition: Service recommended.")
    #expect(row("SSD", figure: .missing("not available")).spoken == "SSD, not available")
}

/// The panel of a row is given the state of the row, and shows it at its edge.
@Test func theRowOfAWornBatteryHasTheEdgeOfAWarning() throws {
    let rows = HealthScene.warnAndNotAvailable.content.rows
    let battery = try #require(rows.first { $0.value == .battery })
    #expect(PanelKind.inWindow.edge(battery.status) == .panelEdgeWarn)
}
