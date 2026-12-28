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
/// them but one key after the other, so the list is made once and kept. Where the controller did not answer, it
/// is asked again at the next reading: a key that is missing may be the hottest.
public final class ControllerSensors: SensorSource {
    private let connect: @Sendable () -> (any Controller)?
    /// None until the controller has said how many keys it has.
    private let list = Mutex<KeyList?>(nil)

    /// Asks the controller of this Mac.
    public convenience init() {
        self.init { AppleSMC() }
    }

    /// Asks the controller that this connects to, for each reading anew.
    init(connect: @escaping @Sendable () -> (any Controller)?) {
        self.connect = connect
    }

    public func sensors() -> [Sensor] {
        guard let controller = connect() else { return [] }
        let keys = list.withLock { list in
            if list == nil { list = KeyList(of: controller) }
            list?.fill(from: controller)
            return list?.temperatures ?? []
        }
        return keys.compactMap { key in
            let question = ControllerMessage(.value, key: key, valueSize: 4)
            // The chip writes a number with its lowest byte first.
            return controller.ask(question).map {
                Sensor(
                    key: String(letters: key),
                    degrees: Double(Float(bitPattern: number(from: $0.value.prefix(4).reversed()))))
            }
        }
    }
}

/// The keys of the controller, as far as it has told them.
private struct KeyList {
    /// The keys that hold a temperature.
    private(set) var temperatures: [UInt32] = []
    /// The places in the controller's list about which it has not answered yet.
    private var open: [UInt32]

    /// Nothing when the controller does not say how many keys it has.
    init?(of controller: any Controller) {
        // The controller itself is older than the chip, and writes the highest byte first.
        let count = controller.ask(
            ControllerMessage(.value, key: UInt32(letters: "#KEY"), valueSize: 4)
        ).map { number(from: $0.value.prefix(4)) }
        // A Mac has some thousands. None or many more, and the number is not what it is taken for.
        guard let count, (1...20_000).contains(count) else { return nil }
        open = Array(0..<count)
    }

    /// Asks about each place that is open. One that gets no answer stays open.
    mutating func fill(from controller: any Controller) {
        var unanswered: [UInt32] = []
        for index in open {
            guard let key = controller.ask(ControllerMessage(.keyAtIndex, index: index))?.key else {
                unanswered.append(index)
                continue
            }
            guard String(letters: key).hasPrefix("T") else { continue }
            guard let kind = controller.ask(ControllerMessage(.kindOfKey, key: key)) else {
                unanswered.append(index)
                continue
            }
            if kind.type == UInt32(letters: "flt "), kind.valueSize == 4 {
                temperatures.append(key)
            }
        }
        open = unanswered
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
