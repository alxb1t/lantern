import Foundation
import IOKit

// The chip's own temperature sensors, through the System Management Controller. Apple does not document this
// interface; apps such as Stats read it the same way, without a password.

private struct SMCVersion {
    var major: UInt8 = 0, minor: UInt8 = 0, build: UInt8 = 0, reserved: UInt8 = 0
    var release: UInt16 = 0
}

private struct SMCLimits {
    var version: UInt16 = 0, length: UInt16 = 0
    var cpu: UInt32 = 0, gpu: UInt32 = 0, memory: UInt32 = 0
}

private struct SMCKeyInfo {
    var dataSize: UInt32 = 0, dataType: UInt32 = 0
    var attributes: UInt8 = 0
}

private struct SMCParam {
    var key: UInt32 = 0
    var version = SMCVersion()
    var limits = SMCLimits()
    var info = SMCKeyInfo()
    var padding: UInt16 = 0
    var result: UInt8 = 0, status: UInt8 = 0, data8: UInt8 = 0
    var data32: UInt32 = 0
    var bytes: (
        UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8,
        UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8
    ) = (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0)
}

private func code(_ text: String) -> UInt32 { text.utf8.reduce(0) { $0 << 8 | UInt32($1) } }
private func text(_ code: UInt32) -> String {
    String(bytes: [24, 16, 8, 0].map { UInt8(code >> $0 & 0xFF) }, encoding: .ascii) ?? "????"
}

/// Every temperature key that answers, with its degrees. Empty when the controller cannot be opened.
func smcTemperatures() -> (note: String, values: [(key: String, degrees: Double)]) {
    let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSMC"))
    guard service != 0 else { return ("no AppleSMC service", []) }
    var connection: io_connect_t = 0
    let opened = IOServiceOpen(service, mach_task_self_, 0, &connection)
    IOObjectRelease(service)
    guard opened == kIOReturnSuccess else { return ("cannot open: \(opened)", []) }
    defer { IOServiceClose(connection) }
    let size = MemoryLayout<SMCParam>.stride

    func call(_ input: SMCParam) -> SMCParam? {
        var input = input
        var output = SMCParam()
        var outputSize = size
        let result = IOConnectCallStructMethod(connection, 2, &input, size, &output, &outputSize)
        return result == kIOReturnSuccess && output.result == 0 ? output : nil
    }
    func read(_ key: UInt32) -> (type: String, bytes: [UInt8])? {
        var ask = SMCParam()
        ask.key = key
        ask.data8 = 9  // the kind and size of a key
        guard let info = call(ask) else { return nil }
        ask.info.dataSize = info.info.dataSize
        ask.data8 = 5  // its value
        guard let value = call(ask) else { return nil }
        let all = withUnsafeBytes(of: value.bytes) { Array($0) }
        return (text(info.info.dataType), Array(all.prefix(Int(info.info.dataSize))))
    }

    guard let count = read(code("#KEY")), count.bytes.count == 4 else {
        return ("the struct is \(size) bytes; the key count did not answer", [])
    }
    let keys = count.bytes.reduce(UInt32(0)) { $0 << 8 | UInt32($1) }
    var values: [(String, Double)] = []
    for index in 0..<keys {
        var ask = SMCParam()
        ask.data8 = 8  // the key at an index
        ask.data32 = index
        guard let found = call(ask) else { continue }
        let name = text(found.key)
        guard name.hasPrefix("T"), let value = read(found.key), value.type == "flt ", value.bytes.count == 4 else {
            continue
        }
        let degrees = Double(value.bytes.withUnsafeBytes { $0.loadUnaligned(as: Float32.self) })
        if degrees > 0, degrees < 150 { values.append((name, degrees)) }
    }
    return ("\(keys) keys, the struct is \(size) bytes", values)
}
