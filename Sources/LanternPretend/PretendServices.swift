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

/// Gives each service, by its label, the detail that a test fills in. The others give nothing.
public struct PretendServiceDetailReader: ServiceDetailReader {
    private let details: [String: ServiceDetail]

    public init(_ details: [String: ServiceDetail]) {
        self.details = details
    }

    public func read(_ label: String, in domain: ServiceDomain) -> Reading<ServiceDetail> {
        Reading(details[label], how: "pretended")
    }
}
