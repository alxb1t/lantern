import Foundation
import LanternPretend
import Testing

@testable import LanternKit

// The two notifications that are drawn, held against their frame: their words are those that the app would send.

@Test(arguments: ["dark", "light"])
func thePretendNoticesSayTheWordsOfTheirFrame(look: String) throws {
    let scene = NoticeScene.both
    let file = designFolder.appending(path: "html/\(scene.frame).\(look).html")
    let page = try String(contentsOf: file, encoding: .utf8)
    let body = page[try #require(page.range(of: "<body>")).upperBound...]
    let words = body.matches(of: />([^<>\n]+)</).map { String($0.output.1) }

    // `now` is macOS's. At the hyphens of a name no line breaks in the frame, and the picture sets them so too.
    let drawn = scene.notices.flatMap { notice in
        [notice.title, "now", notice.text].map { $0.replacing("-", with: "\u{2011}") }
    }
    #expect(words == drawn)
}
