import Foundation
import LanternPretend
import Testing

@testable import LanternKit

// The words of the window's frame, held against those of its frames and against the rules of the design.

/// What a frame of the window has beside the content of its view.
private struct Frame {
    /// What stands in the sidebar for each view: its name, and its state when that has a mark.
    let sidebar: [String]
    /// The sign and the read time.
    let header: [String]

    init(_ name: String) throws {
        let file = packageFolder.appending(path: "docs/design/html/\(name).dark.html")
        let page = try String(contentsOf: file, encoding: .utf8)
        func part(_ tag: String) throws -> Substring {
            let start = try #require(page.range(of: "<\(tag) ")).upperBound
            return page[start..<(try #require(page.range(of: "</\(tag)>")).lowerBound)]
        }
        sidebar = try part("nav").matches(
            of: /<span style="flex: 1">(\w+)<\/span>(<svg role="img" aria-label="(\w+)")?/
        ).map { $0.1 + ($0.3.map { ", \($0)" } ?? "") }
        let header = try part("header")
        self.header = [
            String(try #require(header.firstMatch(of: /aria-label="([^"]*)"/)).1),
            String(try #require(header.firstMatch(of: /font-size: 11px[^>]*>([^<]*)</)).1),
        ]
    }
}

@Test(arguments: [
    ("load-now", PopoverScene.normal), ("load-on-battery", .onBattery), ("load-no-data", .noData),
])
func theWindowSaysTheWordsOfItsFrame(name: String, scene: PopoverScene) throws {
    let content = WindowContent(scene.overviewByPlan06, clock: PopoverScene.clock)
    let frame = try Frame(name)

    #expect(Topic.allCases.map(content.label) == frame.sidebar)
    #expect([content.sign.label, content.readTime] == frame.header)
}

/// The sidebar and the popover tell one state of a view.
@Test(arguments: PopoverScene.allCases)
func theSidebarMarksWhatThePopoverMarks(scene: PopoverScene) {
    let content = WindowContent(scene.overview)
    for row in PopoverContent(scene.overview).rows {
        #expect(content.mark(of: row.view) == (row.status == .ok ? nil : row.status))
    }
}

@Test func voiceOverSaysAViewWithItsState() {
    let content = WindowContent(PopoverScene.warnings.overview)
    #expect(
        Topic.allCases.map(content.label) == [
            "Load, watch", "Hogs, warn", "Disk, warn", "Health, warn",
        ])
}

@Test func withoutDataNoViewHasAMark() {
    // What was read before counts no more.
    var overview = PopoverScene.warnings.overview
    overview.now = nil
    let content = WindowContent(overview)

    #expect(Topic.allCases.allSatisfy { content.mark(of: $0) == nil })
    #expect(content.sign == .out)
    #expect(content.readTime == "No reading yet")
}
