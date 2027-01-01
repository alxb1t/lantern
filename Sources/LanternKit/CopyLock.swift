import Darwin
import Foundation

/// The proof that a copy of the app runs (plan 11, D7): a lock on the file `lock` in the data folder, which a running
/// Lantern holds. macOS frees it when the process ends, however it ends, or when this is let go of.
///
/// It is a proof against a program that only has the app's name, not against one that goes for the lock: any program
/// of the user can lock the file, and Lantern then takes that one for a copy. Where no lock can be had, as with a
/// folder or a link in the file's place, the port decides again. A program that can write in the data folder or lock
/// its file can keep Lantern from starting in any case, and two copies after a real trouble with the folder are worse.
public final class CopyLock {
    private let file: Int32

    /// Makes the folder and the file when they are not there, and takes nothing yet. Something else than a plain file
    /// in that place is not opened: a link is not followed, and a pipe is not waited for.
    public init(in folder: URL) throws {
        try DataFolder.make(folder)
        let path = folder.appending(path: DataFolder.lockName).path(percentEncoded: false)
        // A program that the app starts does not get it: one that outlives the app would hold the lock.
        let file = open(path, O_RDONLY | O_CREAT | O_CLOEXEC | O_NOFOLLOW | O_NONBLOCK, 0o600)
        guard file >= 0 else { throw Self.error(path) }
        self.file = file
        var status = stat()
        guard fstat(file, &status) == 0, status.st_mode & S_IFMT == S_IFREG else {
            throw CocoaError(.fileWriteUnknown, userInfo: [NSFilePathErrorKey: path])
        }
    }

    deinit { close(file) }

    /// Whether it is this one's now: no when another holds it.
    func take() throws -> Bool {
        if flock(file, LOCK_EX | LOCK_NB) == 0 { return true }
        if errno == EWOULDBLOCK || errno == EINTR { return false }
        throw Self.error(DataFolder.lockName)
    }

    private static func error(_ path: String) -> any Error {
        NSError(
            domain: NSPOSIXErrorDomain, code: Int(errno), userInfo: [NSFilePathErrorKey: path])
    }
}
