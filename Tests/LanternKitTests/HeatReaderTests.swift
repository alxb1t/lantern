import Foundation
import LanternKit
import Testing

@Test(arguments: [
    (ProcessInfo.ThermalState.nominal, HeatState.nominal), (.fair, .fair), (.serious, .serious),
    (.critical, .critical),
])
func theHeatIsTheThermalStateOfTheSystem(given: ProcessInfo.ThermalState, state: HeatState) {
    let reading = ThermalStateReader(state: { given }).read()

    #expect(reading.value == state)
    #expect(reading.how == "ProcessInfo")
}

@Test func theStatesOfTheHeatAreInOrder() {
    #expect(HeatState.allCases.sorted() == [.nominal, .fair, .serious, .critical])
}
