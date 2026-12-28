import LanternKit
import Testing

@Test(arguments: [
    // The operator's disk.
    (494_400_000_000, "494 GB"),
    (91_400_000_000, "91 GB"),
    // 10 765 572 kilobytes, as `du -sk` counts them.
    (10_765_572 * 1024, "11.0 GB"),
    (11_200_000_000, "11.2 GB"),
    (19_940_000_000, "19.9 GB"),
    (19_960_000_000, "20 GB"),
    // As many as it says, and no more.
    (12_000_000_000, "12 GB"),
    (800_000_000, "0.8 GB"),
    (99_600_000, "0.1 GB"),
    (99_400_000, "99 MB"),
    (6_350_000, "6.4 MB"),
    (999_600, "1.0 MB"),
    (999_400, "999 KB"),
    (4_096, "4 KB"),
    (1, "1 KB"),
    (0, "0 GB"),
])
func aSizeOnDiskIsCountedInThousands(bytes: Int, words: String) {
    #expect(BytesInWords.onDisk(bytes) == words)
}

@Test(arguments: [
    (17_179_869_184, "16 GB"),
    (8_589_934_592, "8 GB"),
    // 6 963.2 MB of swap, as `sysctl vm.swapusage` counts them.
    (7_301_444_403, "6.8 GB"),
    (22_011_707_392, "21 GB"),
    (96_468_992, "92 MB"),
    (1_048_576, "1 MB"),
    (16_384, "16 KB"),
    (0, "0 GB"),
])
func memoryIsCountedIn1024s(bytes: Int, words: String) {
    #expect(BytesInWords.inMemory(bytes) == words)
}
