import Foundation
import Synchronization

/// What tells one service from all others: a label can be in more than one domain.
public struct ServiceID: Hashable, Sendable {
    /// The label as it is shown: it is a name from outside. Whoever asks launchd for the service takes `label`.
    var name: String { label.cleanedName }

    public let label: String
    public let domain: ServiceDomain

    public init(label: String, domain: ServiceDomain) {
        self.label = label
        self.domain = domain
    }
}

extension Service {
    var id: ServiceID { ServiceID(label: label, domain: domain) }

    /// No proof that it is Apple's: anybody can give a service such a label. Only the file that defines it tells.
    var hasLabelOfApples: Bool { label.hasPrefix("com.apple.") }

    var isPrinted: Bool { Self.isPrinted([label, program ?? ""] + arguments) }

    /// A service with a line break in its label, its program or an argument is not printed at all: launchd would write
    /// it as it is, and the print would hold lines that are the service's own.
    static func isPrinted(_ words: [String]) -> Bool {
        !words.contains { $0.unicodeScalars.contains(where: CharacterSet.newlines.contains) }
    }
}

/// All services, at one reading.
struct ServiceList {
    struct Entry {
        let service: Service
        let owner: ServiceOwner
        /// Nothing for most of Apple's, and for one that could not be printed or waits for its turn. Apple's with
        /// another label have their file and their program here, and nothing of their runs.
        let detail: ServiceDetail?

        var isApples: Bool { owner == .apple }
    }
    /// Nothing when macOS did not give them.
    let user: [Entry]?
    let system: [Entry]?
}

/// Reads all services, and prints those that are not Apple's, one after the other: only a print has the run count.
/// It tells who installed each.
///
/// Apple's are those that a file of the system defines, and no others. Which file that is only a print tells, so each
/// service is printed at least once, and Apple's no second time. Most of Apple's have a label of Apple's: a service
/// with one is expected to be Apple's and stands with them until it has been printed, a few of them at each reading, or
/// until its print has failed too often. Then it stands with the others, and is asked again by turns until a print
/// succeeds.
final class ServiceListReader: Reader {
    /// What the prints have told, kept for the life of the app.
    private struct Checks {
        /// Those that were found to be Apple's.
        var apples: [ServiceID: ServiceDetail] = [:]
        /// Those with a label of Apple's that are services as any other: they were found not to be Apple's, or are
        /// never printed. Such a one is still Apple's when a print of it says so.
        var others: Set<ServiceID> = []
        /// How often the print of one that is not checked yet gave nothing, up to `Limits.failedChecks`. There it
        /// stands with the others, and is not checked yet all the same.
        var failed: [ServiceID: Int] = [:]
        /// The reading at which one of those was last asked again.
        var askedAt: [ServiceID: Int] = [:]
        var readings = 0

        func hasFailedTooOften(_ id: ServiceID) -> Bool {
            failed[id, default: 0] >= Limits.failedChecks
        }
    }

    private let user: any Reader<[Service]>
    private let system: any Reader<[Service]>
    private let detail: any ServiceDetailReader
    private let checks = Mutex(Checks())
    private let checksAtAReading: Int
    private let signature: any SignatureReader
    private let rule: OwnerRule
    /// Whether a developer has signed a program: each is asked for until there is an answer.
    private let signed = Mutex<[String: Bool]>([:])
    /// Who installed each service, as its last print told: a print that fails changes nothing.
    private let owners = Mutex<[ServiceID: ServiceOwner]>([:])

    init(_ mac: Mac, checksAtAReading: Int = Limits.checksAtAReading) {
        user = mac.userServices
        system = mac.systemServices
        detail = mac.serviceDetail
        self.checksAtAReading = checksAtAReading
        signature = mac.signature
        rule = OwnerRule(home: mac.home)
    }

    func read() -> Reading<ServiceList> {
        let (user, system) = (user.read(), system.read())
        let due = dueChecks(of: (user.value ?? []) + (system.value ?? []))
        let entry = { self.entry(of: $0, isDue: due.contains($0.id)) }
        let list = ServiceList(
            user: user.value.map { $0.map(entry) }, system: system.value.map { $0.map(entry) })
        return Reading(list.user == nil && list.system == nil ? nil : list, how: user.how)
    }

    /// Those with a label of Apple's that are printed at this reading to check them. First those that are not checked
    /// yet, the ones whose print has failed the least often before the others, so that none keeps another waiting.
    /// What they leave, and a few at most, goes to those whose print has failed too often: the one that has waited
    /// longest first. Of equals the user's come before the system's, for a service is added there without a password.
    private func dueChecks(of services: [Service]) -> Set<ServiceID> {
        let checks = checks.withLock {
            $0.readings += 1
            return $0
        }
        // What is looked up comes first: once all are checked, no word of a service is searched for a line break.
        let open = services.enumerated().filter { _, service in
            service.hasLabelOfApples && checks.apples[service.id] == nil
                && !checks.others.contains(service.id) && service.isPrinted
        }
        func first(
            _ count: Int, of those: [(offset: Int, element: Service)], by waits: (ServiceID) -> Int
        ) -> [ServiceID] {
            func turn(_ offset: Int, _ service: Service) -> (Int, Int, Int) {
                (waits(service.id), service.domain == .system ? 1 : 0, offset)
            }
            let inTurn = those.sorted {
                turn($0.offset, $0.element) < turn($1.offset, $1.element)
            }
            return inTurn.prefix(count).map(\.element.id)
        }
        let unchecked = first(
            checksAtAReading, of: open.filter { !checks.hasFailedTooOften($0.element.id) }
        ) { checks.failed[$0, default: 0] }
        let again = first(
            min(Limits.failedPrintsAtAReading, checksAtAReading - unchecked.count),
            of: open.filter { checks.hasFailedTooOften($0.element.id) }
        ) { checks.askedAt[$0, default: 0] }
        self.checks.withLock { for id in again { $0.askedAt[id] = checks.readings } }
        return Set(unchecked + again)
    }

    private func entry(of service: Service, isDue: Bool) -> ServiceList.Entry {
        let (known, isOther, hasFailedTooOften) = checks.withLock {
            (
                $0.apples[service.id], $0.others.contains(service.id),
                $0.hasFailedTooOften(service.id)
            )
        }
        if let known {
            return ServiceList.Entry(service: service, owner: .apple, detail: known)
        }
        let isExpectedToBeApples = service.hasLabelOfApples && !isOther
        let isPrinted = service.isPrinted
        // One that waits for its check or for its turn is not printed at this reading.
        if isExpectedToBeApples, isPrinted, !isDue {
            return ServiceList.Entry(
                service: service, owner: hasFailedTooOften ? .otherSoftware : .apple, detail: nil)
        }
        let detail = isPrinted ? detail.read(service.label, in: service.domain).value : nil
        guard let detail, detail.definition.map(Self.isTheSystems) == true else {
            if isExpectedToBeApples {
                // A print that fails is no check, until it has failed too often. One that is never printed is not
                // Apple's.
                if detail == nil, isPrinted {
                    if !hasFailedTooOften,
                        failures(ofTheCheck: service.id) < Limits.failedChecks
                    {
                        return ServiceList.Entry(service: service, owner: .apple, detail: nil)
                    }
                } else {
                    checks.withLock { _ = $0.others.insert(service.id) }
                }
            }
            return ServiceList.Entry(
                service: service, owner: owner(of: service, detail), detail: detail)
        }
        // There is no second print, and what this one says of the runs soon holds no more.
        let kept = ServiceDetail(
            definition: detail.definition, state: nil, program: detail.program, runs: nil,
            lastExit: nil)
        checks.withLock { $0.apples[service.id] = kept }
        return ServiceList.Entry(service: service, owner: .apple, detail: kept)
    }

    /// How often its check has failed, this time counted.
    private func failures(ofTheCheck id: ServiceID) -> Int {
        checks.withLock {
            let count = $0.failed[id, default: 0] + 1
            $0.failed[id] = count
            return count
        }
    }

    /// Whether a file lies under `/System/Library/`. A path with a `..` in it may begin there and lead anywhere.
    private static func isTheSystems(_ path: String) -> Bool {
        path.hasPrefix("/System/Library/") && !path.split(separator: "/").contains("..")
    }

    /// Of a service that is not Apple's.
    private func owner(of service: Service, _ detail: ServiceDetail?) -> ServiceOwner {
        guard let detail else {
            return owners.withLock { $0[service.id] } ?? .otherSoftware
        }
        let isMine = rule.isMine(
            definition: detail.definition, program: service.program ?? detail.program,
            arguments: service.arguments, isSigned: isSigned)
        let owner: ServiceOwner = isMine ? .mine : .otherSoftware
        owners.withLock { $0[service.id] = owner }
        return owner
    }

    private func isSigned(_ program: String) -> Bool? {
        if let known = signed.withLock({ $0[program] }) { return known }
        // A file that is being replaced cannot be read for a moment.
        guard let signature = signature.read(program).value else { return nil }
        let isSigned = signature.team != nil
        // One that is not there may be back in a moment, as when its updater replaces it.
        guard signature.isThere else { return isSigned }
        signed.withLock { $0[program] = isSigned }
        return isSigned
    }
}
