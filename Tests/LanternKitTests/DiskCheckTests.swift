import Foundation
import LanternPretend
import Testing

@testable import LanternKit

private let home = Mac.pretendHome
/// 2026-12-27.
private let used = Date(timeIntervalSince1970: 1_798_370_000)

private func use(_ bytes: Int, refused: Int = 0) -> FolderAnswer {
    .read(FolderUse(bytes: bytes, lastUsed: used, refused: refused))
}

/// Notes what is asked of it, and in which order.
private final class Notes: @unchecked Sendable {
    private let lines = NSLock()
    private var noted: [String] = []

    var all: [String] { lines.withLock { noted } }

    func note(_ line: String) {
        lines.withLock { noted.append(line) }
    }
}

private struct NotingScanner: FolderScanner {
    let scanner: PretendFolderScanner
    let notes: Notes

    func measure(_ path: String, goesOn: () -> Bool) -> FolderAnswer? {
        notes.note(path)
        return scanner.measure(path, goesOn: goesOn)
    }

    func projects(in codeFolder: String, goesOn: () -> Bool) -> [DependencyProject]? { [] }
    func isFolder(_ path: String) -> Bool { scanner.isFolder(path) }
}

/// A check of a pretend Mac, on which each look at the CPU time finds it 2 seconds further, and each at the clock 3.
private func check(_ folders: any FolderScanner, lowers: @escaping () -> Void = {}) -> DiskCheck {
    var cpu = Duration.zero
    return DiskCheck(
        .pretend(folders: folders), lowerPriority: lowers,
        cpuTime: {
            cpu += .seconds(2)
            return cpu
        })
}

private func scan(_ folders: [String: FolderAnswer]) -> DiskCheck.Scanned {
    check(PretendFolderScanner(folders)).scan(timedBy: PretendClock(step: .seconds(3)))
}

private let four = [
    "\(home)/.cache": use(21_000_000_000, refused: 2), "\(home)/.npm": use(2_200_000_000),
    "\(home)/go/pkg/mod": use(800_000_000), "\(home)/.ollama/models": use(10_000_000_000),
]

/// A session never answers a question of macOS, so it reads none of the places that raise one (D3).
@Test func onlyThePlacesThatMacOSDoesNotGuardAreRead() {
    let notes = Notes()
    _ = check(NotingScanner(scanner: PretendFolderScanner(), notes: notes)).scan()

    #expect(
        notes.all == [
            "\(home)/.cache", "\(home)/.npm", "\(home)/go/pkg/mod", "\(home)/.ollama/models",
        ])
    let rule = OwnerRule(home: home)
    for path in notes.all {
        #expect(!rule.isGuarded("\(path)/thread"))
        #expect(!path.hasPrefix("\(home)/Library/"))
    }
}

@Test func theScanRunsAtTheLowestPriority() {
    let notes = Notes()
    let scanner = NotingScanner(scanner: PretendFolderScanner(), notes: notes)
    _ = check(scanner, lowers: { notes.note("lowered") }).scan()

    #expect(notes.all.first == "lowered")
}

@Test func eachPlaceIsNamedWithItsSizeItsLastUseAndItsCost() {
    let lines = scan(four).report.split(separator: "\n").map(String.init)

    #expect(
        lines.contains(
            "~/.cache          21 GB, 21000000000 bytes, last used 2026-12-27, 2 refused; 3.0 s, CPU 2.0 s"
        ))
    #expect(
        lines.contains(
            "~/go/pkg/mod      0.8 GB, 800000000 bytes, last used 2026-12-27, 0 refused; 3.0 s, CPU 2.0 s"
        ))
    #expect(lines.last == "In all            34 GB, 34000000000 bytes; 12.0 s, CPU 8.0 s")
}

@Test func aPlaceThatIsNotThereOrNotAllowedIsNamedAndPassedOver() {
    let scanned = scan(["\(home)/.npm": use(5000), "\(home)/go/pkg/mod": .notAllowed])

    #expect(scanned.report.contains("~/.cache          not found\n"))
    #expect(scanned.report.contains("~/go/pkg/mod      not allowed\n"))
    #expect(scanned.toCompare == "5000\t\(home)/.npm\nrefused\t\(home)/go/pkg/mod\n")
}

/// Each of the four is to be within 5%, and one that was refused has no size to set against `du`.
@Test func aPlaceThatIsNotAllowedIsRed() {
    let check = check(PretendFolderScanner(["\(home)/go/pkg/mod": .notAllowed]))
    let scanned = check.scan()

    let compared = check.compare(scanned: scanned.toCompare, du: "")

    #expect(!compared.isWithin)
    #expect(compared.report == "~/go/pkg/mod      not allowed")
}

@Test func theSizesToSetAgainstDuAreThoseOfThePlacesThatWereRead() {
    #expect(
        scan(four).toCompare == """
            21000000000\t\(home)/.cache
            2200000000\t\(home)/.npm
            800000000\t\(home)/go/pkg/mod
            10000000000\t\(home)/.ollama/models

            """)
}

private func compare(_ ours: Int, du kilobytes: Int?) -> DiskCheck.Compared {
    check(PretendFolderScanner()).compare(
        scanned: "\(ours)\t\(home)/.npm\n",
        du: kilobytes.map { "\($0)\t\(home)/.npm\n" } ?? "")
}

/// `du -sk` counts in kilobytes of 1024.
@Test func aSizeWithinFivePercentOfDuIsGreen() {
    #expect(compare(1_024_000, du: 1000).isWithin)
    #expect(compare(1_075_200, du: 1000).isWithin)
    #expect(compare(972_800, du: 1000).isWithin)
    #expect(compare(0, du: 0).isWithin)
    #expect(
        compare(1_034_240, du: 1000).report
            == "~/.npm            1034240 bytes, du 1024000 bytes, 1.0% apart")
}

@Test func aSizeFurtherFromDuIsRed() {
    #expect(!compare(1_076_224, du: 1000).isWithin)
    #expect(!compare(971_776, du: 1000).isWithin)
    #expect(!compare(512, du: 0).isWithin)
    #expect(compare(2_048_000, du: 1000).report.hasSuffix("100.0% apart: above 5%"))
}

@Test func aPlaceOfWhichDuGaveNoSizeIsRed() {
    let compared = compare(5000, du: nil)

    #expect(!compared.isWithin)
    #expect(compared.report == "~/.npm            5000 bytes, du gave no size")
}

@Test func eachPlaceHasItsLineAndOneThatIsApartMakesAllRed() {
    let compared = check(PretendFolderScanner()).compare(
        scanned: "1024\t\(home)/.npm\n9999\t\(home)/.cache\n",
        du: "1\t\(home)/.cache\n1\t\(home)/.npm\n")

    #expect(!compared.isWithin)
    #expect(compared.report.split(separator: "\n").count == 2)
}

@Test func withNoPlaceThereIsNothingToSetAgainstDu() {
    let compared = check(PretendFolderScanner()).compare(scanned: "", du: "")

    #expect(compared.isWithin)
    #expect(compared.report == "No place to set against du")
}
