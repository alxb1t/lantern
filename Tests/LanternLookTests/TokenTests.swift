import Foundation
import Testing

@testable import LanternLook

/// `docs/design/tokens.json`, as far as it holds tokens. What its other parts say of one screen or one drawing is held
/// by the tests of that part.
private struct DesignTokens: Decodable {
    struct Colour: Decodable, Equatable {
        let dark: String
        let light: String
    }
    struct Gradient: Decodable, Equatable {
        let from: String
        let to: String
        let direction: String
    }
    struct TypeStyle: Decodable, Equatable {
        let font: String
        let size: Double
        let line: Double
        let weight: String
    }
    /// A length, or a row of them. A column that takes what is left has a word in place of a length.
    enum Length: Decodable {
        case one(Double)
        case row([Double?])

        init(from decoder: any Decoder) throws {
            let value = try decoder.singleValueContainer()
            if let one = try? value.decode(Double.self) {
                self = .one(one)
            } else {
                self = .row(try value.decode([Part].self).map(\.points))
            }
        }
        private struct Part: Decodable {
            let points: Double?
            init(from decoder: any Decoder) throws {
                let value = try decoder.singleValueContainer()
                points = try? value.decode(Double.self)
                if points == nil { #expect(try value.decode(String.self) == "flexible") }
            }
        }
    }

    let color: [String: Colour]
    let gradient: [String: Gradient]
    let type: [String: TypeStyle]
    let space: [String: Double]
    let dimension: [String: Length]

    static func read() throws -> Self {
        let file = packageFolder.appending(path: "docs/design/tokens.json")
        return try JSONDecoder().decode(Self.self, from: Data(contentsOf: file))
    }

    /// Each length by its name. Those of a row are numbered from 0: `window.default.0`.
    var lengths: [String: Double] {
        var lengths: [String: Double] = [:]
        for (name, length) in dimension {
            switch length {
            case .one(let points): lengths[name] = points
            case .row(let parts):
                for (number, points) in parts.enumerated() { lengths["\(name).\(number)"] = points }
            }
        }
        return lengths
    }
}

/// Two tokens of one name stop the test here.
private func byName<Token, Value>(
    _ tokens: [Token], _ name: (Token) -> String, _ value: (Token) -> Value
) -> [String: Value] {
    Dictionary(uniqueKeysWithValues: tokens.map { (name($0), value($0)) })
}

private func written(_ colour: UInt32) -> String {
    let digits = String(colour, radix: 16, uppercase: true)
    return "#" + String(repeating: "0", count: 6 - digits.count) + digits
}

// Each of these compares all of one kind at once: a token that is missing in the code fails it, and so does one that the
// design does not have.

@Test func eachColourIsThatOfTheDesign() throws {
    let colours = byName(ColourToken.allCases, \.rawValue) {
        DesignTokens.Colour(dark: written($0.dark), light: written($0.light))
    }
    #expect(try colours == DesignTokens.read().color)
}

@Test func eachGradientIsThatOfTheDesign() throws {
    let gradients = byName(GradientToken.allCases, \.rawValue) {
        DesignTokens.Gradient(
            from: $0.top.rawValue, to: $0.bottom.rawValue, direction: "top to bottom")
    }
    #expect(try gradients == DesignTokens.read().gradient)
}

@Test func eachTypeStyleIsThatOfTheDesign() throws {
    let styles = byName(TypeToken.allCases, \.rawValue) {
        DesignTokens.TypeStyle(
            font: $0.isMono ? "SF Mono" : "SF Pro", size: $0.size, line: $0.line,
            weight: $0.weight.rawValue)
    }
    #expect(try styles == DesignTokens.read().type)
}

@Test func eachLengthIsThatOfTheDesign() throws {
    let design = try DesignTokens.read()
    #expect(byName(Space.allCases, \.rawValue, \.points) == design.space)
    #expect(byName(Dimension.allCases, \.rawValue, \.points) == design.lengths)
}

/// With *Increase contrast* on, three hairlines take the colour of the scale (`SPEC.md`, section 9).
@Test func withMoreContrastTheHairlinesAreStronger() {
    let changed = ColourToken.allCases.filter {
        $0.value(isDark: true, isHighContrast: true) != $0.dark
            || $0.value(isDark: false, isHighContrast: true) != $0.light
    }

    #expect(changed == [.panelEdge, .panelPopoverEdge, .lineHair])
    for token in changed {
        #expect(token.value(isDark: true, isHighContrast: true) == ColourToken.lineScale.dark)
        #expect(token.value(isDark: false, isHighContrast: true) == ColourToken.lineScale.light)
    }
}
