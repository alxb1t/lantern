import LanternKit
import LanternPretend
import Testing

/// The drive, when `system_profiler` writes the first, and the drive the second.
private func drive(_ outcome: ToolOutcome, log page: [UInt8]? = nil) -> Drive? {
    DriveReader(
        tools: PretendToolRunner([.systemProfiler(.drive): outcome]), log: PretendDriveLog(page)
    ).read().value
}

/// The page of a drive that is in order, 512 bytes, with other values at some places.
private func page(_ changes: [Int: UInt8] = [:]) -> [UInt8] {
    var page = [UInt8](repeating: 0, count: 512)
    page[1] = 0x36  // The temperature, 310 K.
    page[2] = 0x01
    page[3] = 100  // The spare room that is left, in percent, and the least there may be.
    page[4] = 99
    for (place, value) in changes { page[place] = value }
    return page
}

@Test func systemInformationGivesTheSelfTest() {
    let output = """
        {
          "SPNVMeDataType" : [
            {
              "_items" : [
                {
                  "_name" : "LOOM SSD 0128",
                  "bsd_name" : "disk0",
                  "detachable_drive" : "no",
                  "size_in_bytes" : 128000000000,
                  "smart_status" : "Verified",
                  "volumes" : [ { "_name" : "Cloth", "bsd_name" : "disk0s2" } ]
                }
              ],
              "_name" : "Loom SSD Controller"
            }
          ]
        }
        """

    #expect(drive(.output(output)) == Drive(selfTest: "Verified", log: nil))
}

@Test func theSelfTestIsThatOfTheMacsOwnDrive() {
    let output = """
        { "SPNVMeDataType" : [
          { "_items" : [ { "detachable_drive" : "yes", "smart_status" : "Verified" } ] },
          { "_name" : "a controller without a drive" },
          { "_items" : [ { "detachable_drive" : "no", "smart_status" : "Failing" } ] }
        ] }
        """

    #expect(drive(.output(output))?.selfTest == "Failing")
}

@Test func thePageOfTheDriveGivesItsWear() {
    // 0x010203 thousands of 512 bytes are written.
    let page = page([0: 0b100, 5: 4, 48: 0x03, 49: 0x02, 50: 0x01])

    #expect(
        drive(.notStarted, log: page)
            == Drive(
                selfTest: nil,
                log: DriveLog(
                    criticalWarning: 0b100, percentageUsed: 4, bytesWritten: 66_051 * 512_000)))
}

/// A drive that has outlived what it was made for counts on.
@Test func theWearGoesPastItsRating() {
    #expect(drive(.notStarted, log: page([5: 130]))?.log?.percentageUsed == 130)
}

@Test(arguments: [
    nil, [], Array(page().prefix(511)),
    // Nothing was filled in.
    [UInt8](repeating: 0, count: 512),
    // More than any drive can have written.
    page([63: 1]), page([55: 0xFF]),
])
func aPageThatCannotBeRightGivesNoWear(page: [UInt8]?) {
    let verified = #"{ "SPNVMeDataType" : [ { "_items" : [ { "smart_status" : "Verified" } ] } ] }"#

    #expect(drive(.output(verified), log: page) == Drive(selfTest: "Verified", log: nil))
}

@Test(arguments: [
    ToolOutcome.output(#"{ "SPNVMeDataType" : [ ] }"#), .output(#"{ "SPNVMeDataType" : [ { } ] }"#),
    .output(""), .failed(1), .late, .notStarted,
])
func withoutADriveThereIsNeither(outcome: ToolOutcome) {
    #expect(drive(outcome) == nil)
}

@Test func bothWaysOfReadingTheDriveAreNamed() {
    let reading = DriveReader(tools: PretendToolRunner([:]), log: PretendDriveLog(nil)).read()

    #expect(reading.how == "/usr/sbin/system_profiler SPNVMeDataType, IONVMeSMARTInterface")
}
