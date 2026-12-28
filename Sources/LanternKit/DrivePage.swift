import CoreFoundation

/// The functions that every interface of a plug-in begins with: `IUNKNOWN_C_GUTS` of `CFPlugInCOM.h`.
///
/// The first argument of each is the interface itself. Any of them may be missing in a table that is not what
/// it is taken for, so each is looked at before it is called.
struct UnknownTable {
    let reserved: UnsafeRawPointer?
    /// Finds the interface with this id, and gives 0 when there is one.
    let queryInterface:
        (
            @convention(c) (
                UnsafeMutableRawPointer?, CFUUIDBytes,
                UnsafeMutablePointer<UnsafeMutableRawPointer?>?
            ) -> Int32
        )?
    let addReference: (@convention(c) (UnsafeMutableRawPointer?) -> UInt32)?
    let release: (@convention(c) (UnsafeMutableRawPointer?) -> UInt32)?
}

/// The beginning of `IONVMeSMARTInterface`, of Apple's `NVMeSMARTLibExternal.h`. Swift does not see that header:
/// no module of IOKit has it. What follows in the table is not used, and stands after this.
struct SMARTTable {
    let unknown: UnknownTable
    let version: UInt16
    let revision: UInt16
    /// Has the drive write its page on health into 512 bytes, and gives 0 when it did.
    let readData: (@convention(c) (UnsafeMutableRawPointer?, UnsafeMutableRawPointer?) -> Int32)?
}

/// The page on health of a drive, through a plug-in that the system has made for it.
func smartPage(from plugIn: UnsafeMutableRawPointer) -> DriveAnswer {
    guard let query = table(UnknownTable.self, of: plugIn)?.queryInterface
    else { return .nothing(why: "an empty plug-in") }
    var found: UnsafeMutableRawPointer?
    let queried = query(plugIn, smartInterfaceID, &found)
    guard queried == 0, let drive = found, let functions = table(SMARTTable.self, of: drive)
    else { return .nothing(why: "no interface, \(hexadecimal(queried))") }
    defer { _ = functions.unknown.release?(drive) }

    // The page has 512 bytes. The rest is for a macOS on which it has grown.
    var page = [UInt8](repeating: 0, count: 4096)
    guard let readData = functions.readData else { return .nothing(why: "an empty interface") }
    let given = page.withUnsafeMutableBytes { readData(drive, $0.baseAddress) }
    guard given == 0 else { return .nothing(why: "no page, \(hexadecimal(given))") }
    return .page(Array(page.prefix(512)))
}

/// A code of IOKit as its headers write it: `0xe00002c1` is "not privileged".
func hexadecimal(_ code: Int32) -> String {
    "0x" + String(UInt32(bitPattern: code), radix: 16)
}

/// `kIONVMeSMARTInterfaceID`: CCD1DB19-FD9A-4DAF-BF95-12454B230AB6.
private let smartInterfaceID = CFUUIDBytes(
    byte0: 0xCC, byte1: 0xD1, byte2: 0xDB, byte3: 0x19, byte4: 0xFD, byte5: 0x9A, byte6: 0x4D,
    byte7: 0xAF, byte8: 0xBF, byte9: 0x95, byte10: 0x12, byte11: 0x45, byte12: 0x4B, byte13: 0x23,
    byte14: 0x0A, byte15: 0xB6)

/// An interface is a place in memory, and the address of its table stands first there.
private func table<Table>(_ kind: Table.Type, of interface: UnsafeMutableRawPointer) -> Table? {
    interface.load(as: UnsafeRawPointer?.self)?.load(as: kind)
}
