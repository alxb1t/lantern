import Foundation

// A program, a service and a crash report name themselves, and such a name is not taken as it is (plan 11, D6).

extension StringProtocol {
    /// A name from outside without its control characters, its line breaks and what turns the direction of text.
    package var cleanedName: String {
        String(String.UnicodeScalarView(unicodeScalars.filter(Self.isOfAName)))
    }

    /// The same for a text of several lines, as a command can be: where a line or a tab ends there is a space.
    var cleanedText: String {
        split { $0.isNewline || $0 == "\t" }.joined(separator: " ").cleanedName
    }

    /// The same as `cleanedName`, cut to 40 characters with `…` at its end: for where Lantern speaks in its own name.
    /// A view cuts a line itself. A letter with all its marks counts as one character, and can be as long as its writer
    /// likes: so the scalars have a limit too.
    var shortName: String {
        let name = cleanedName
        let most = Limits.mostScalarsOfAShortName
        guard name.count > 40 || name.unicodeScalars.count > most else { return name }
        let start = String(String.UnicodeScalarView(name.unicodeScalars.prefix(most)))
        return start.prefix(39) + "…"
    }

    private static func isOfAName(_ scalar: Unicode.Scalar) -> Bool {
        switch scalar.value {
        // The marks, the embeddings, the overrides and the isolates of the direction.
        case 0x061C, 0x200E, 0x200F, 0x202A...0x202E, 0x2066...0x2069: false
        default:
            switch scalar.properties.generalCategory {
            case .control, .lineSeparator, .paragraphSeparator: false
            default: true
            }
        }
    }
}
