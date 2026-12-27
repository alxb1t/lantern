import Foundation
import Synchronization

/// The System Management Controller of a Mac, which answers one message with another of the same size.
protocol Controller: Sendable {
    /// Nothing when the call fails.
    func answer(to question: [UInt8]) -> [UInt8]?
}

/// The temperature sensors of the System Management Controller. Apple does not document it.
///
/// It has some thousands of keys, each of four letters and with a value of its own type. There is no list of
/// them but one key after the other, so the list is made once and kept.
public final class ControllerSensors: SensorSource {
    private let connect: @Sendable () -> (any Controller)?
    /// The keys that hold a temperature. None until the controller has listed them.
    private let keys = Mutex<[UInt32]>([])

    /// Asks the controller of this Mac.
    public convenience init() {
        self.init { AppleSMC() }
    }

    /// Asks the controller that this connects to, for each reading anew.
    init(connect: @escaping @Sendable () -> (any Controller)?) {
        self.connect = connect
    }

    public func sensors() -> [Sensor] {
        usleep(500_000)
        guard let controller = connect() else { return [] }
        let known = keys.withLock { keys in
            if keys.isEmpty { keys = temperatureKeys(of: controller) }
            return keys
        }
        return known.compactMap { key in
            let question = ControllerMessage(.value, key: key, valueSize: 4)
            // The chip writes a number with its lowest byte first.
            return controller.ask(question).map {
                Sensor(
                    key: String(letters: key),
                    degrees: Double(Float(bitPattern: number(from: $0.value.prefix(4).reversed()))))
            }
        }
    }

    private func temperatureKeys(of controller: any Controller) -> [UInt32] {
        // The controller itself is older than the chip, and writes the highest byte first.
        let count = controller.ask(
            ControllerMessage(.value, key: UInt32(letters: "#KEY"), valueSize: 4)
        ).map { number(from: $0.value.prefix(4)) }
        // A Mac has some thousands. Any more, and the number is not what it is taken for.
        guard let count, count <= 20_000 else { return [] }
        return (0..<count).compactMap { index in
            guard let key = controller.ask(ControllerMessage(.keyAtIndex, index: index))?.key,
                String(letters: key).hasPrefix("T"),
                let kind = controller.ask(ControllerMessage(.kindOfKey, key: key)),
                kind.type == UInt32(letters: "flt "), kind.valueSize == 4
            else { return nil }
            return key
        }
    }
}

extension Controller {
    /// The answer, or nothing when the call fails or the controller does not know the key.
    fileprivate func ask(_ question: ControllerMessage) -> ControllerMessage? {
        answer(to: question.bytes).flatMap(ControllerMessage.init(answer:))
    }
}

/// A message to the controller or from it: 80 bytes, in which each part has its place.
private struct ControllerMessage {
    /// What is asked. The controller knows more questions, and one of them sets a value: it is not here.
    enum Question: UInt8 {
        case value = 5
        case keyAtIndex = 8
        case kindOfKey = 9
    }

    private(set) var bytes = [UInt8](repeating: 0, count: 80)

    init(_ question: Question, key: UInt32 = 0, valueSize: UInt32 = 0, index: UInt32 = 0) {
        bytes[42] = question.rawValue
        write(key, at: 0)
        write(valueSize, at: 28)
        write(index, at: 44)
    }

    init?(answer: [UInt8]) {
        // The byte at 40 is 0 when the question had an answer.
        guard answer.count == bytes.count, answer[40] == 0 else { return nil }
        bytes = answer
    }

    var key: UInt32 { read(at: 0) }
    var valueSize: UInt32 { read(at: 28) }
    /// Four letters, such as `flt ` for a number with a fraction.
    var type: UInt32 { read(at: 32) }
    var value: ArraySlice<UInt8> { bytes[48...] }

    private func read(at place: Int) -> UInt32 {
        number(from: bytes[place..<(place + 4)].reversed())
    }

    private mutating func write(_ number: UInt32, at place: Int) {
        for step in 0..<4 {
            bytes[place + step] = UInt8(truncatingIfNeeded: number >> (8 * step))
        }
    }
}

/// The number that these bytes make, the highest first.
private func number(from bytes: some Sequence<UInt8>) -> UInt32 {
    bytes.reduce(0) { $0 << 8 | UInt32($1) }
}

extension UInt32 {
    /// The controller names its keys and types by four letters in one number.
    fileprivate init(letters: String) {
        self = number(from: letters.utf8)
    }
}

extension String {
    fileprivate init(letters number: UInt32) {
        self.init(
            decoding: [24, 16, 8, 0].map { UInt8(truncatingIfNeeded: number >> $0) },
            as: UTF8.self)
    }
}
