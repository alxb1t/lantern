import Synchronization

/// What tells one service from all others: a label can be in more than one domain.
public struct ServiceID: Hashable, Sendable {
    public let label: String
    public let domain: ServiceDomain

    public init(label: String, domain: ServiceDomain) {
        self.label = label
        self.domain = domain
    }
}

extension Service {
    var id: ServiceID { ServiceID(label: label, domain: domain) }

    /// Some of Apple's have another label: only the file that defines them tells.
    var hasLabelOfApples: Bool { label.hasPrefix("com.apple.") }
}

/// All services, at one reading.
struct ServiceList {
    struct Entry {
        let service: Service
        let owner: ServiceOwner
        /// Nothing for most of Apple's, and for one that could not be printed. Apple's with another label have their
        /// file and their program here, and nothing of their runs.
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
/// Apple's are those with a label of Apple's, and those that a file of the system defines. Which file that is only a
/// print tells, so each of the others is printed at least once, and Apple's no second time.
final class ServiceListReader: Reader {
    private let user: any Reader<[Service]>
    private let system: any Reader<[Service]>
    private let detail: any ServiceDetailReader
    /// The services with another label that were found to be Apple's.
    private let apples = Mutex<[ServiceID: ServiceDetail]>([:])
    private let signature: any SignatureReader
    private let rule: OwnerRule
    /// Whether a developer has signed a program: each is asked for until there is an answer.
    private let signed = Mutex<[String: Bool]>([:])
    /// Who installed each service, as its last print told: a print that fails changes nothing.
    private let owners = Mutex<[ServiceID: ServiceOwner]>([:])

    init(_ mac: Mac) {
        user = mac.userServices
        system = mac.systemServices
        detail = mac.serviceDetail
        signature = mac.signature
        rule = OwnerRule(home: mac.home)
    }

    func read() -> Reading<ServiceList> {
        let (user, system) = (user.read(), system.read())
        let list = ServiceList(
            user: user.value.map { $0.map(entry) }, system: system.value.map { $0.map(entry) })
        return Reading(list.user == nil && list.system == nil ? nil : list, how: user.how)
    }

    private func entry(of service: Service) -> ServiceList.Entry {
        if service.hasLabelOfApples {
            return ServiceList.Entry(service: service, owner: .apple, detail: nil)
        }
        if let known = apples.withLock({ $0[service.id] }) {
            return ServiceList.Entry(service: service, owner: .apple, detail: known)
        }
        let detail = detail.read(service.label, in: service.domain).value
        guard let detail, detail.definition?.hasPrefix("/System/Library/") == true else {
            return ServiceList.Entry(
                service: service, owner: owner(of: service, detail), detail: detail)
        }
        // There is no second print, and what this one says of the runs soon holds no more.
        let kept = ServiceDetail(
            definition: detail.definition, state: nil, program: detail.program, runs: nil,
            lastExit: nil)
        apples.withLock { $0[service.id] = kept }
        return ServiceList.Entry(service: service, owner: .apple, detail: kept)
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
