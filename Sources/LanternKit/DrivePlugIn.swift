import Foundation
import IOKit

/// The page on health of the Mac's own drives, through the plug-in that macOS has for it, `NVMeSMARTLib`.
///
/// It needs no password. It only reads: a page that the drive keeps anyway.
public struct DrivePlugIn: DriveLogSource {
    public init() {}

    public func answers() -> [DriveAnswer] {
        // Apple's header gives this property for finding the drives, whatever their class is called.
        let withPage = ["IOPropertyMatch": ["NVMe SMART Capable": true]] as CFDictionary
        var drives: io_iterator_t = 0
        let listed = IOServiceGetMatchingServices(kIOMainPortDefault, withPage, &drives)
        guard listed == KERN_SUCCESS
        else { return [.nothing(why: "no list of the drives, \(hexadecimal(listed))")] }
        defer { IOObjectRelease(drives) }
        var answers: [DriveAnswer] = []
        while case let drive = IOIteratorNext(drives), drive != 0 {
            defer { IOObjectRelease(drive) }
            if !isExternal(drive) { answers.append(answer(of: drive)) }
        }
        return answers
    }

    /// The property stands at the drive, and what is listed may be the controller above it: so it is looked
    /// for further down too.
    private func isExternal(_ drive: io_service_t) -> Bool {
        let connection =
            IORegistryEntrySearchCFProperty(
                drive, kIOServicePlane, "Protocol Characteristics" as CFString,
                kCFAllocatorDefault, IOOptionBits(kIORegistryIterateRecursively))
            as? [String: Any]
        return connection?["Physical Interconnect Location"] as? String == "External"
    }

    private func answer(of drive: io_service_t) -> DriveAnswer {
        // `kIONVMeSMARTUserClientTypeID`: AA0FA6F9-C2D6-457F-B10B-59A13253292F.
        let kind = CFUUIDGetConstantUUIDWithBytes(
            nil, 0xAA, 0x0F, 0xA6, 0xF9, 0xC2, 0xD6, 0x45, 0x7F, 0xB1, 0x0B, 0x59, 0xA1, 0x32, 0x53,
            0x29, 0x2F)
        // `kIOCFPlugInInterfaceID`: C244E858-109C-11D4-91D4-0050E4C6426F.
        let interface = CFUUIDGetConstantUUIDWithBytes(
            nil, 0xC2, 0x44, 0xE8, 0x58, 0x10, 0x9C, 0x11, 0xD4, 0x91, 0xD4, 0x00, 0x50, 0xE4, 0xC6,
            0x42, 0x6F)
        var plugIn: UnsafeMutablePointer<UnsafeMutablePointer<IOCFPlugInInterface>?>?
        // How well the plug-in fits the drive: of no use here, but the system wants a place for it.
        var score: Int32 = 0
        // When the plug-in cannot start, this gives `0xe00002be` whatever the reason, a refusal too.
        let made = IOCreatePlugInInterfaceForService(drive, kind, interface, &plugIn, &score)
        guard made == KERN_SUCCESS, let plugIn
        else { return .nothing(why: "no plug-in, \(hexadecimal(made))") }
        defer { IODestroyPlugInInterface(plugIn) }
        return smartPage(from: UnsafeMutableRawPointer(plugIn))
    }
}
