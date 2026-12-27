import LanternKit
import Testing

@Test func aVolumeThatIsNotThereIsNotAvailable() {
    let reading = StatfsDiskReader(volume: "/no/such/volume").read()

    #expect(reading.value == nil)
    #expect(reading.how == "statfs")
}
