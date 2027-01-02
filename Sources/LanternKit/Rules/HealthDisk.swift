import Foundation

// What is said of the disk: its state, its name and its words in the popover. It has no row in the Health view, for it
// has a view of its own, and no warning.

extension Disk {
    static var name: String { Topic.disk.name }

    public var status: Status {
        let free = Double(freeBytes) / Double(max(bytes, 1))
        return free < Limits.warnFreeDisk ? .warn : free < Limits.watchFreeDisk ? .watch : .ok
    }

    var popoverWords: [PopoverRow.Words] {
        let free = BytesInWords.onDisk(freeBytes)
        let all = BytesInWords.onDisk(bytes)
        // `86 GB free of 460`: a unit that is that of the first number is not said twice.
        let unit = free.drop { $0 != " " }
        return [
            .strong(free),
            .soft("free of " + (all.hasSuffix(unit) ? String(all.dropLast(unit.count)) : all)),
        ]
    }
}
