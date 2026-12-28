import LanternKit

/// Drives that answer as a test tells them to. Without an answer, the Mac has no such drive.
public struct PretendDriveLog: DriveLogSource {
    private let given: [DriveAnswer]

    public init(_ answers: [DriveAnswer] = []) {
        given = answers
    }

    public func answers() -> [DriveAnswer] {
        given
    }
}
