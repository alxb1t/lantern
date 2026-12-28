import Testing

@testable import LanternKit

@Test func theAveragesAreThoseOf1And5And15Minutes() {
    let reading = SystemLoadReader(averages: { [4.5, 13.25, 18.75] }, cores: { 10 }).read()

    #expect(
        reading.value
            == Load(oneMinute: 4.5, fiveMinutes: 13.25, fifteenMinutes: 18.75, cores: 10))
}

@Test func withoutTheAveragesThereIsNoLoad() {
    let reading = SystemLoadReader(averages: { nil }, cores: { 10 }).read()

    #expect(reading.value == nil)
    #expect(reading.how == "getloadavg, ProcessInfo")
}
