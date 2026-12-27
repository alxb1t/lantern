import LanternKit

/// The page that a test has the drive write. Nothing means that the drive does not give it.
public struct PretendDriveLog: DriveLogSource {
    private let written: [UInt8]?

    public init(_ page: [UInt8]?) {
        written = page
    }

    public func page() -> [UInt8]? {
        written
    }
}
