import Foundation

/// Every Swift file below a folder, also in its subfolders, by its path from there.
func swiftFiles(below folder: URL) throws -> [String] {
    try FileManager.default.subpathsOfDirectory(atPath: folder.path)
        .filter { $0.hasSuffix(".swift") }.sorted()
}

/// What these patterns find in a source text, in the lines that are no comment.
func matches(of patterns: [String], in source: String) -> [String] {
    let text = source.split(separator: "\n")
        .filter { !$0.drop { $0 == " " }.hasPrefix("//") }.joined(separator: "\n")
    return patterns.flatMap { pattern in
        var found: [String] = []
        var rest = text.startIndex..<text.endIndex
        while let match = text.range(of: pattern, options: .regularExpression, range: rest) {
            found.append(String(text[match]))
            rest = match.upperBound..<text.endIndex
        }
        return found
    }
}
