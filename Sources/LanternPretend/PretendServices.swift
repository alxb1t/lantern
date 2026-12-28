import LanternKit

/// Jobs of launchd that a test makes up. A domain it says nothing about gives nothing.
public struct PretendJobs: JobSource {
    private let jobs: [ServiceDomain: [[String: any Sendable]]]

    public init(_ jobs: [ServiceDomain: [[String: any Sendable]]]) {
        self.jobs = jobs
    }

    public func jobs(of domain: ServiceDomain) -> [[String: Any]]? {
        jobs[domain]
    }
}

/// Gives each service the detail that a test fills in. The others give nothing.
public struct PretendServiceDetailReader: ServiceDetailReader {
    private let detail: @Sendable (String, ServiceDomain) -> ServiceDetail?

    /// By its label.
    public init(_ details: [String: ServiceDetail]) {
        self.init { label, _ in details[label] }
    }

    /// Asks for the detail at each reading, so that it can change.
    public init(_ detail: @escaping @Sendable (String, ServiceDomain) -> ServiceDetail?) {
        self.detail = detail
    }

    public func read(_ label: String, in domain: ServiceDomain) -> Reading<ServiceDetail> {
        Reading(detail(label, domain), how: "pretended")
    }
}
