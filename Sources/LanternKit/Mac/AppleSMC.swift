@preconcurrency import Darwin
import IOKit

/// The connection to the controller of this Mac. It needs no password for what is read here.
final class AppleSMC: Controller {
    private let connection: io_connect_t

    /// Nothing when the Mac has no such controller, or lets nobody in.
    init?() {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSMC"))
        guard service != 0 else { return nil }
        defer { IOObjectRelease(service) }
        var connection: io_connect_t = 0
        guard IOServiceOpen(service, mach_task_self_, 0, &connection) == KERN_SUCCESS
        else { return nil }
        self.connection = connection
    }

    deinit {
        IOServiceClose(connection)
    }

    func answer(to question: [UInt8]) -> [UInt8]? {
        var answer = [UInt8](repeating: 0, count: question.count)
        var size = answer.count
        // The controller has one function for all messages, and 2 is its number.
        guard
            IOConnectCallStructMethod(
                connection, 2, question, question.count, &answer, &size) == KERN_SUCCESS,
            size == answer.count
        else { return nil }
        return answer
    }
}
