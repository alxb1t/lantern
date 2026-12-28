import Darwin
import Foundation
import LanternKit

/// A tree of folders and files that a test builds, and what the system says that each of them takes on disk.
struct FolderTree {
    private let folder: TemporaryFolder
    var path: String { folder.url.path }

    init() throws {
        folder = try TemporaryFolder()
    }

    func write(_ count: Int, bytesTo name: String) throws {
        let file = folder.url.appending(path: name)
        try folder.write(Data(), to: file)
        let handle = try FileHandle(forWritingTo: file)
        try handle.write(contentsOf: Data(repeating: 7, count: count))
        // Before it is on the disk, a file may take no blocks yet.
        try handle.synchronize()
        try handle.close()
    }

    func makeFolder(_ name: String) throws {
        try FileManager.default.createDirectory(
            atPath: "\(path)/\(name)", withIntermediateDirectories: true)
    }

    /// Says when a file or a folder was last used and last changed.
    func date(_ name: String, used: Date, changed: Date) throws {
        let times = [used, changed].map {
            timeval(tv_sec: .init($0.timeIntervalSince1970), tv_usec: 0)
        }
        guard utimes("\(path)/\(name)", times) == 0 else {
            throw POSIXError(.init(rawValue: errno) ?? .EIO)
        }
    }

    func date(_ name: String, _ date: Date) throws {
        try self.date(name, used: date, changed: date)
    }

    func close(_ name: String) throws {
        try folder.close(folder.url.appending(path: name))
    }

    /// What these entries take on disk, each on its own. The tree itself is `.`.
    func bytesOnDisk(of names: String...) throws -> Int {
        try names.reduce(0) { sum, name in
            sum + Int(try status(ofPath: "\(path)/\(name)").st_blocks) * 512
        }
    }

}
