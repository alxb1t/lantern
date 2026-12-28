import Darwin
import Testing

@testable import LanternKit

/// What the system keeps of a volume of 1000 blocks of 4096 bytes, with another figure in each place.
private func volume() -> statfs {
    var volume = statfs()
    volume.f_bsize = 4096
    volume.f_iosize = 1_048_576
    volume.f_blocks = 1000
    volume.f_bfree = 300
    volume.f_bavail = 250
    volume.f_files = 70
    volume.f_ffree = 60
    return volume
}

/// `df` leaves out of the free space what is kept for the system.
@Test func theFreeSpaceIsWhatCanBeWrittenAsDfShowsIt() {
    let reader = StatfsDiskReader(volume: "/Volumes/Loom") { path in
        path == "/Volumes/Loom" ? volume() : nil
    }

    #expect(reader.read().value == Disk(bytes: 4_096_000, freeBytes: 1_024_000))
}

@Test func aVolumeThatIsNotThereIsNotAvailable() {
    let reading = StatfsDiskReader(volume: "/no/such/volume").read()

    #expect(reading.value == nil)
    #expect(reading.how == "statfs")
}
