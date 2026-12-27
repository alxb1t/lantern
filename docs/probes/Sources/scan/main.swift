import Darwin
import Foundation

// The scan of plan 05 on one folder: `scan <folder> …`. It reads names, sizes and dates, and opens no file.
// A size is the space taken on disk, as `du -sk` counts it: a file with several hard links once, links not
// followed, and nothing beyond the volume it started on.

setpriority(PRIO_DARWIN_PROCESS, 0, PRIO_DARWIN_BG)  // the lowest priority, for the disk as well

for path in CommandLine.arguments.dropFirst() {
    let start = Date()
    var usageStart = rusage()
    getrusage(RUSAGE_SELF, &usageStart)
    var blocks: Int64 = 0
    var files = 0, folders = 0, refused = 0, newest = 0
    var seen = Set<UInt64>()
    let name = strdup(path)
    var roots: [UnsafeMutablePointer<CChar>?] = [name, nil]
    guard let tree = fts_open(&roots, FTS_PHYSICAL | FTS_XDEV | FTS_NOCHDIR, nil) else {
        print("\(path): cannot be opened")
        continue
    }
    while let entry = fts_read(tree) {
        let kind = Int32(entry.pointee.fts_info)
        if kind == FTS_DP { continue }  // a folder is counted when it is entered
        if kind == FTS_DNR || kind == FTS_ERR || kind == FTS_NS { refused += 1; continue }
        guard let status = entry.pointee.fts_statp?.pointee else { continue }
        if kind == FTS_D {
            folders += 1
        } else {
            files += 1
            if status.st_nlink > 1, !seen.insert(UInt64(status.st_ino)).inserted { continue }
        }
        blocks += Int64(status.st_blocks)
        newest = max(newest, status.st_mtimespec.tv_sec, status.st_atimespec.tv_sec)
    }
    fts_close(tree)
    free(name)
    var usageEnd = rusage()
    getrusage(RUSAGE_SELF, &usageEnd)
    func seconds(_ u: rusage) -> Double {
        Double(u.ru_utime.tv_sec + u.ru_stime.tv_sec) + Double(u.ru_utime.tv_usec + u.ru_stime.tv_usec) / 1e6
    }
    let used = Date(timeIntervalSince1970: TimeInterval(newest))
    print(String(format: "%@: %lld KB, %d files, %d folders, %d refused; %.1f s, CPU %.1f s; last used %@", path, blocks / 2, files, folders, refused, Date().timeIntervalSince(start), seconds(usageEnd) - seconds(usageStart), ISO8601DateFormatter().string(from: used)))
}
