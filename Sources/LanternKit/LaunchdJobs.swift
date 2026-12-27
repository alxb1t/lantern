import Foundation

/// The jobs of launchd, from the ServiceManagement framework.
///
/// Apple has deprecated `SMCopyAllJobDictionaries` and offers nothing in its place, so it is looked up at run
/// time: the build has no warning, and on a macOS without it the jobs are not available.
public struct LaunchdJobs: JobSource {
    private typealias CopyJobs = @convention(c) (CFString) -> Unmanaged<CFArray>?

    public init() {}

    public func jobs(of domain: ServiceDomain) -> [[String: Any]]? {
        usleep(500_000)
        let path = "/System/Library/Frameworks/ServiceManagement.framework/ServiceManagement"
        guard let framework = dlopen(path, RTLD_LAZY),
            let function = dlsym(framework, "SMCopyAllJobDictionaries"),
            let name = name(of: domain, in: framework)
        else { return nil }
        let copyJobs = unsafeBitCast(function, to: CopyJobs.self)
        return copyJobs(name)?.takeRetainedValue() as? [[String: Any]]
    }

    /// The framework's own name for a domain. It has one for the session of who asks, and none for another's.
    private func name(of domain: ServiceDomain, in framework: UnsafeMutableRawPointer) -> CFString?
    {
        let constant: UnsafeMutableRawPointer? =
            switch domain {
            case .system: dlsym(framework, "kSMDomainSystemLaunchd")
            case .user(getuid()): dlsym(framework, "kSMDomainUserLaunchd")
            case .user, .background: nil
            }
        return constant?.load(as: CFString?.self)
    }
}
