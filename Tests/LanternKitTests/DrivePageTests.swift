import CoreFoundation
import Testing

@testable import LanternKit

/// A plug-in as the system hands one out: a place in memory that leads to a table of functions. The tables are
/// laid out by hand here, at the offsets of Apple's `CFPlugInCOM.h` and `NVMeSMARTLibExternal.h`.
///
/// Each function gets the place it was called on. What it is to do stands there, behind the way to the table.
private final class PretendPlugIn {
    typealias Query =
        @convention(c) (
            UnsafeMutableRawPointer?, CFUUIDBytes, UnsafeMutablePointer<UnsafeMutableRawPointer?>?
        ) -> Int32
    typealias Release = @convention(c) (UnsafeMutableRawPointer?) -> UInt32
    typealias Read = @convention(c) (UnsafeMutableRawPointer?, UnsafeMutableRawPointer?) -> Int32

    /// An address, 16 numbers of 8 bytes and a page fit in each.
    private let memory = (0..<4).map { _ in
        let place = UnsafeMutableRawPointer.allocate(byteCount: 1024, alignment: 16)
        place.initializeMemory(as: UInt8.self, repeating: 0, count: 1024)
        return place
    }
    var plugIn: UnsafeMutableRawPointer { memory[0] }
    private var plugInTable: UnsafeMutableRawPointer { memory[1] }
    private var drive: UnsafeMutableRawPointer { memory[2] }
    private var driveTable: UnsafeMutableRawPointer { memory[3] }

    /// How often the interface of the drive was given back.
    var releases: Int { drive.load(fromByteOffset: 16, as: Int.self) }

    init(
        queryGives: Int32 = 0, hasDrive: Bool = true, readGives: Int32 = 0, page: [UInt8] = []
    ) {
        plugIn.storeBytes(of: plugInTable, as: UnsafeMutableRawPointer.self)
        plugIn.storeBytes(
            of: hasDrive ? drive : nil, toByteOffset: 8, as: UnsafeMutableRawPointer?.self)
        plugIn.storeBytes(of: queryGives, toByteOffset: 16, as: Int32.self)
        let query: Query = { this, id, found in
            guard let this, let found else { return -1 }
            // CCD1DB19-FD9A-4DAF-BF95-12454B230AB6
            let asked = withUnsafeBytes(of: id) { Array($0) }
            guard
                asked == [
                    0xCC, 0xD1, 0xDB, 0x19, 0xFD, 0x9A, 0x4D, 0xAF, 0xBF, 0x95, 0x12, 0x45, 0x4B,
                    0x23, 0x0A, 0xB6,
                ]
            else { return -2 }
            found.pointee = this.load(fromByteOffset: 8, as: UnsafeMutableRawPointer?.self)
            return this.load(fromByteOffset: 16, as: Int32.self)
        }
        plugInTable.storeBytes(of: query, toByteOffset: 8, as: Query.self)

        drive.storeBytes(of: driveTable, as: UnsafeMutableRawPointer.self)
        drive.storeBytes(of: readGives, toByteOffset: 8, as: Int32.self)
        (drive + 24).copyMemory(from: page, byteCount: page.count)
        let release: Release = { this in
            guard let this else { return 0 }
            let count = this.load(fromByteOffset: 16, as: Int.self) + 1
            this.storeBytes(of: count, toByteOffset: 16, as: Int.self)
            return 0
        }
        let read: Read = { this, page in
            guard let this, let page else { return -1 }
            page.copyMemory(from: this + 24, byteCount: 512)
            return this.load(fromByteOffset: 8, as: Int32.self)
        }
        driveTable.storeBytes(of: release, toByteOffset: 24, as: Release.self)
        driveTable.storeBytes(of: read, toByteOffset: 40, as: Read.self)
    }

    deinit { for place in memory { place.deallocate() } }

    /// Leaves out what the plug-in should have.
    func lose(_ part: Part) {
        switch part {
        case .plugInTable: plugIn.storeBytes(of: 0, as: Int.self)
        case .query: plugInTable.storeBytes(of: 0, toByteOffset: 8, as: Int.self)
        case .driveTable: drive.storeBytes(of: 0, as: Int.self)
        case .release: driveTable.storeBytes(of: 0, toByteOffset: 24, as: Int.self)
        case .read: driveTable.storeBytes(of: 0, toByteOffset: 40, as: Int.self)
        }
    }

    enum Part: CaseIterable { case plugInTable, query, driveTable, release, read }
}

private let page = (0..<512).map { UInt8(truncatingIfNeeded: $0 * 7 + 1) }

@Test func thePageIsWhatTheDriveWrites() {
    let pretend = PretendPlugIn(page: page)

    #expect(smartPage(from: pretend.plugIn) == .page(page))
    #expect(pretend.releases == 1)
}

@Test func aDriveThatRefusesSaysWithWhichCode() {
    // Not permitted, as IOKit says it.
    let pretend = PretendPlugIn(readGives: Int32(bitPattern: 0xE000_02E2), page: page)

    #expect(smartPage(from: pretend.plugIn) == .nothing(why: "no page, 0xe00002e2"))
    #expect(pretend.releases == 1)
}

@Test func aPlugInWithoutTheInterfaceGivesNoPage() {
    let refusing = PretendPlugIn(queryGives: Int32(bitPattern: 0x8000_0004), page: page)
    let empty = PretendPlugIn(hasDrive: false, page: page)

    #expect(smartPage(from: refusing.plugIn) == .nothing(why: "no interface, 0x80000004"))
    #expect(refusing.releases == 0)
    #expect(smartPage(from: empty.plugIn) == .nothing(why: "no interface, 0x0"))
}

/// None of these may stop the app.
@Test(arguments: PretendPlugIn.Part.allCases)
private func aPlugInThatLacksAPartIsNoHarm(part: PretendPlugIn.Part) {
    let pretend = PretendPlugIn(page: page)
    pretend.lose(part)

    let answer: DriveAnswer =
        switch part {
        case .plugInTable, .query: .nothing(why: "an empty plug-in")
        case .driveTable: .nothing(why: "no interface, 0x0")
        case .read: .nothing(why: "an empty interface")
        // Without a way to give the interface back, the page is still there.
        case .release: .page(page)
        }
    #expect(smartPage(from: pretend.plugIn) == answer)
    #expect(pretend.releases == (part == .read ? 1 : 0))
}

/// The offsets on which Apple's headers and the C compiler of a 64-bit Mac agree.
@Test func theTablesAreLaidOutAsInC() {
    #expect(MemoryLayout<UnknownTable>.offset(of: \.queryInterface) == 8)
    #expect(MemoryLayout<UnknownTable>.offset(of: \.addReference) == 16)
    #expect(MemoryLayout<UnknownTable>.offset(of: \.release) == 24)
    #expect(MemoryLayout<UnknownTable>.size == 32)
    #expect(MemoryLayout<SMARTTable>.offset(of: \.version) == 32)
    #expect(MemoryLayout<SMARTTable>.offset(of: \.revision) == 34)
    #expect(MemoryLayout<SMARTTable>.offset(of: \.readData) == 40)
}
