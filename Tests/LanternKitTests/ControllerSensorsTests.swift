import Synchronization
import Testing

@testable import LanternKit

/// A System Management Controller with keys that a test makes up. It takes a message apart byte by byte, by the
/// places that the real one is known to read from.
private final class PretendController: Controller {
    struct Key {
        let name: String
        let type: String
        let value: [UInt8]
    }

    private let keys: [Key]
    private let silent: Mutex<Set<String>>
    private let asked = Mutex<[[UInt8]]>([])

    init(_ keys: [Key], count: [UInt8]? = nil, silent: Set<String> = []) {
        let count = count ?? [0, 0, 0, UInt8(keys.count + 1)]
        self.keys = [Key(name: "#KEY", type: "ui32", value: count)] + keys
        self.silent = Mutex(silent)
    }

    /// The questions so far, by their kind.
    func count(of kind: UInt8) -> Int { asked.withLock { $0.count { $0[42] == kind } } }

    func wakeAll() { silent.withLock { $0 = [] } }

    func answer(to question: [UInt8]) -> [UInt8]? {
        asked.withLock { $0.append(question) }
        guard question.count == 80 else { return nil }
        var answer = [UInt8](repeating: 0, count: 80)
        func write(_ text: String, at place: Int) {
            // A number of four letters, with its lowest byte first.
            answer.replaceSubrange(place..<(place + 4), with: text.utf8.reversed())
        }
        switch question[42] {
        case 8:
            let index = Int(question[44]) + Int(question[45]) << 8
            guard keys.indices.contains(index) else { return failed(answer) }
            write(keys[index].name, at: 0)
        case let kind:
            let name = String(decoding: question[0..<4].reversed(), as: UTF8.self)
            guard let key = keys.first(where: { $0.name == name }) else { return failed(answer) }
            if kind == 9 {
                answer[28] = UInt8(key.value.count)
                write(key.type, at: 32)
            } else if kind == 5, Int(question[28]) == key.value.count,
                !silent.withLock({ $0.contains(name) })
            {
                answer.replaceSubrange(48..<(48 + key.value.count), with: key.value)
            } else {
                return failed(answer)
            }
        }
        return answer
    }

    /// The call succeeds also when the controller has no such key: a byte of the answer says so.
    private func failed(_ answer: [UInt8]) -> [UInt8] {
        var answer = answer
        answer[40] = 0x84
        return answer
    }
}

private func key(_ name: String, _ degrees: Float) -> PretendController.Key {
    PretendController.Key(
        name: name, type: "flt ",
        value: withUnsafeBytes(of: degrees.bitPattern.littleEndian, Array.init))
}

@Test func aKeyOfATemperatureIsASensor() {
    let controller = PretendController([key("Tp01", 41.5), key("Te0a", 38.25)])

    #expect(
        ControllerSensors { controller }.sensors() == [
            Sensor(key: "Tp01", degrees: 41.5), Sensor(key: "Te0a", degrees: 38.25),
        ])
}

@Test func whatIsNoTemperatureIsNotAsked() {
    let controller = PretendController([
        key("F0Ac", 1_200), key("Tp01", 41.5),
        .init(name: "TCnt", type: "ui8 ", value: [7]),
        .init(name: "Tdbl", type: "flt ", value: [0, 0, 0, 0, 0, 0, 0, 0]),
    ])

    #expect(ControllerSensors { controller }.sensors().map(\.key) == ["Tp01"])
    // The count of the keys, and one temperature.
    #expect(controller.count(of: 5) == 2)
}

@Test func theKeysAreListedOnce() {
    let controller = PretendController([key("Tp01", 41.5), key("F0Ac", 1_200)])
    let sensors = ControllerSensors { controller }

    let first = sensors.sensors()
    let listed = controller.count(of: 8)

    #expect(listed == 3)
    #expect(sensors.sensors() == first)
    #expect(controller.count(of: 8) == listed)
}

@Test func aSensorThatDoesNotAnswerIsAskedAgainTheNextTime() {
    let controller = PretendController([key("Tp01", 41.5), key("Tp05", 47)], silent: ["Tp01"])
    let sensors = ControllerSensors { controller }

    #expect(sensors.sensors().map(\.key) == ["Tp05"])
    controller.wakeAll()
    #expect(sensors.sensors().map(\.key) == ["Tp01", "Tp05"])
}

/// The controller of a Mac has more keys than one byte can count.
@Test func aKeyThatStandsFarDownIsFound() {
    let fans = (0..<700).map { _ in key("F0Ac", 1_200) }
    let controller = PretendController(fans + [key("Tp01", 41.5)], count: [0, 0, 0x02, 0xBE])

    #expect(ControllerSensors { controller }.sensors().map(\.key) == ["Tp01"])
    #expect(controller.count(of: 8) == 702)
}

@Test func withoutAControllerThereIsNoSensor() {
    #expect(ControllerSensors { nil }.sensors().isEmpty)
}

@Test func aControllerThatIsSilentAtFirstIsListedLater() {
    let controller = PretendController([key("Tp01", 41.5)], silent: ["#KEY"])
    let sensors = ControllerSensors { controller }

    #expect(sensors.sensors().isEmpty)
    controller.wakeAll()
    #expect(sensors.sensors().map(\.key) == ["Tp01"])
}

/// Else a count that is read wrongly would keep the app asking for hours.
@Test func aCountThatCannotBeRightIsNotFollowed() {
    let controller = PretendController([key("Tp01", 41.5)], count: [0xFF, 0xFF, 0xFF, 0xFF])

    #expect(ControllerSensors { controller }.sensors().isEmpty)
    #expect(controller.count(of: 8) == 0)
}
