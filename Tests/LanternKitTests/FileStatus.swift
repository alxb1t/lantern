import Darwin
import Foundation

/// What the system says of one entry, and not of what a link leads to.
func status(ofPath path: String) throws -> stat {
    var status = stat()
    guard lstat(path, &status) == 0 else { throw POSIXError(.init(rawValue: errno) ?? .EIO) }
    return status
}
