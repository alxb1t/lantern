import Darwin
import Testing

@testable import LanternKit

/// The swap as the system keeps it, with another figure in each place.
private func swap() -> xsw_usage {
    var swap = xsw_usage()
    swap.xsu_total = 9_663_676_416
    swap.xsu_avail = 429_916_160
    swap.xsu_used = 9_233_760_256
    swap.xsu_pagesize = 16_384
    return swap
}

@Test func theSwapIsItsWholeAndWhatIsUsedOfIt() {
    let reading = SysctlMemoryReader(size: { 17_179_869_184 }, swap: swap).read()

    #expect(
        reading.value
            == Memory(
                bytes: 17_179_869_184, swapBytes: 9_663_676_416, swapUsedBytes: 9_233_760_256))
}

@Test func withoutEitherValueTheMemoryIsNotAvailable() {
    let withoutSize = SysctlMemoryReader(size: { nil }, swap: swap).read()
    let withoutSwap = SysctlMemoryReader(size: { 17_179_869_184 }, swap: { nil }).read()

    #expect(withoutSize.value == nil)
    #expect(withoutSwap.value == nil)
    #expect(withoutSwap.how == "sysctl hw.memsize, vm.swapusage")
}
