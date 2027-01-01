import AppKit
import Testing

// A reader of what VoiceOver is given, in this process: it goes from a window or a view down through the accessibility
// children of each object, as a client does. It asks for no permission, as a client of another process would need.
//
// The nodes of SwiftUI are objects of private classes, which need not say that they are of AppKit's protocol. So each
// object is asked by the name of what it answers, and only where it says that it answers.

/// One object of the tree, with what it says.
struct SpokenElement: CustomStringConvertible {
    let object: NSObject
    let className: String
    /// How far under the root it stands.
    let depth: Int
    /// One that says no is walked through, and VoiceOver does not stop at it.
    let isElement: Bool
    let role: String
    let subrole: String
    let label: String
    let title: String
    /// A number as its digits, so that a switch has 0 or 1.
    let value: String
    let help: String
    /// The names of the actions of its own.
    let customActions: [String]
    let canPress: Bool
    let canStep: Bool
    let isFocused: Bool

    /// What it is called: its label, or else its title.
    var name: String { label.isEmpty ? title : label }

    /// The words of its name and of its value, without what separates them. A text has its words in the value.
    var words: [String] {
        Self.words(of: name) + (value == name ? [] : Self.words(of: value))
    }

    static func words(of text: String) -> [String] {
        text.split { $0 == "," || $0.isWhitespace }.map(String.init)
    }

    var description: String {
        var line = "\(String(repeating: ".", count: depth)) \(role)"
        if !subrole.isEmpty { line += "/\(subrole)" }
        line += " label=\"\(label)\""
        if !title.isEmpty { line += " title=\"\(title)\"" }
        if !value.isEmpty { line += " value=\"\(value)\"" }
        if !help.isEmpty { line += " help=\"\(help)\"" }
        if !customActions.isEmpty { line += " actions=\(customActions)" }
        if canPress { line += " press" }
        if canStep { line += " step" }
        if isFocused { line += " focused" }
        if !isElement { line += " (no element)" }
        return line + " [\(className)]"
    }

    @MainActor init(_ object: NSObject, depth: Int) {
        self.object = object
        self.depth = depth
        className = NSStringFromClass(type(of: object))
        isElement = Ask.flag(object, "isAccessibilityElement")
        role = Ask.words(object, "accessibilityRole")
        subrole = Ask.words(object, "accessibilitySubrole")
        label = Ask.words(object, "accessibilityLabel")
        title = Ask.words(object, "accessibilityTitle")
        // An element of SwiftUI of an unknown kind, as a segmented control's, gives its value only under the other name.
        let shown = Ask.words(object, "accessibilityValue")
        value = shown.isEmpty ? Ask.words(object, "accessibilityValueDescription") : shown
        help = Ask.words(object, "accessibilityHelp")
        customActions = (Ask.object(object, "accessibilityCustomActions") as? [AnyObject] ?? [])
            .compactMap { ($0 as? NSAccessibilityCustomAction)?.name }
        canPress = Ask.allows(object, "accessibilityPerformPress")
        canStep =
            Ask.allows(object, "accessibilityPerformIncrement")
            && Ask.allows(object, "accessibilityPerformDecrement")
        isFocused = Ask.flag(object, "isAccessibilityFocused")
    }

    /// Whether it is one that SwiftUI made, and no view, cell or window of AppKit.
    var isOfSwiftUI: Bool {
        isElement && !(object is NSView || object is NSCell || object is NSWindow)
            && !className.hasPrefix("NS") && !className.hasPrefix("_NS")
    }

    /// Does what VoiceOver does on a press. Says what the object says of it.
    @MainActor @discardableResult func press() -> Bool {
        Ask.flag(object, "accessibilityPerformPress")
    }

    /// Does what VoiceOver does on one of the actions of its own, by its name. Says whether there was one to do. SwiftUI
    /// gives one with a block to run, or with an object and a method of it.
    @MainActor @discardableResult func perform(_ name: String) -> Bool {
        let actions = Ask.object(object, "accessibilityCustomActions") as? [AnyObject] ?? []
        guard
            let action = actions.compactMap({ $0 as? NSAccessibilityCustomAction })
                .first(where: { $0.name == name })
        else { return false }
        if let handler = action.handler { return handler() }
        guard let target = action.target, let selector = action.selector else { return false }
        return NSApplication.shared.sendAction(selector, to: target, from: action)
    }

    @MainActor @discardableResult func increment() -> Bool {
        Ask.flag(object, "accessibilityPerformIncrement")
    }
}

/// Asks an object by the name of a method, and only where it answers to that name: an exception of Objective-C would end
/// the program of the tests.
@MainActor
private enum Ask {
    /// What a method that gives an object gives.
    static func object(_ object: NSObject, _ method: String) -> AnyObject? {
        let selector = NSSelectorFromString(method)
        guard object.responds(to: selector) else { return nil }
        return object.perform(selector)?.takeUnretainedValue()
    }

    /// What a method that gives yes or no says. `perform` cannot give that, so the method is called as it is.
    static func flag(_ object: NSObject, _ method: String) -> Bool {
        let selector = NSSelectorFromString(method)
        guard object.responds(to: selector), let code = object.method(for: selector) else {
            return false
        }
        typealias Flag = @convention(c) (AnyObject, Selector) -> Bool
        return unsafeBitCast(code, to: Flag.self)(object, selector)
    }

    /// Whether it answers to this action and does not say that it is not allowed now.
    static func allows(_ object: NSObject, _ action: String) -> Bool {
        let asked = NSSelectorFromString(action)
        guard object.responds(to: asked) else { return false }
        let selector = NSSelectorFromString("isAccessibilitySelectorAllowed:")
        guard object.responds(to: selector), let code = object.method(for: selector) else {
            return true
        }
        typealias Allowed = @convention(c) (AnyObject, Selector, Selector) -> Bool
        return unsafeBitCast(code, to: Allowed.self)(object, selector, asked)
    }

    static func words(_ object: NSObject, _ method: String) -> String {
        guard let answer = Self.object(object, method) else { return "" }
        if let words = answer as? String { return words }
        if let words = answer as? NSAttributedString { return words.string }
        if let number = answer as? NSNumber { return number.stringValue }
        // An element as a value, as the chosen part of a group of AppKit.
        if let element = answer as? NSObject, method == "accessibilityValue" {
            return "element \(Self.words(element, "accessibilityLabel"))"
        }
        return String(describing: answer)
    }
}

/// What was read at one moment.
struct SpokenReading {
    /// Every object of the tree, those that VoiceOver walks through too.
    let all: [SpokenElement]
    /// How SwiftUI came to give its elements.
    let way: String

    var elements: [SpokenElement] { all.filter(\.isElement) }
    func named(_ name: String) -> [SpokenElement] { elements.filter { $0.name == name } }
    /// Those that have this word among their own.
    func saying(_ word: String) -> [SpokenElement] {
        elements.filter { $0.words.contains(word) }
    }
    var hasOfSwiftUI: Bool { all.contains(where: \.isOfSwiftUI) }

    /// One object to a line, for a message of a failure. Those that VoiceOver walks through say so.
    var list: String {
        "Read \(way):\n" + all.map(\.description).joined(separator: "\n")
    }
}

/// The reader.
@MainActor
enum Spoken {
    /// What the app had for `AXEnhancedUserInterface` before the reader set it. Nothing while it has not.
    private static var before: NSNumber?
    /// Whether a test has had to set it: the next one that finds no element sets it at once.
    private static var wasNeeded = false
    private static let enhanced = "AXEnhancedUserInterface" as NSString

    /// The tree under this root, as it is now.
    static func now(_ root: NSObject) -> SpokenReading {
        var seen: Set<ObjectIdentifier> = []
        var found: [SpokenElement] = []
        func walk(_ object: NSObject, depth: Int) {
            // `found` keeps each object, so that no other one gets its identifier.
            guard depth < 60, found.count < 5_000, seen.insert(ObjectIdentifier(object)).inserted
            else { return }
            found.append(SpokenElement(object, depth: depth))
            let children = Ask.object(object, "accessibilityChildren") as? [AnyObject] ?? []
            for child in children {
                if let child = child as? NSObject { walk(child, depth: depth + 1) }
            }
        }
        walk(root, depth: 0)
        let way =
            before == nil
            ? "through the children, as it is" : "after AXEnhancedUserInterface was set"
        return SpokenReading(all: found, way: way)
    }

    /// The tree, once SwiftUI has given its elements and what is waited for is among them. It gives what there is after
    /// some seconds all the same: a test says then what is not there. Where the plain way gives no element of SwiftUI,
    /// the app is told what a screen reader tells it.
    static func read(
        _ root: NSObject, until isThere: @MainActor (SpokenReading) -> Bool = { _ in true }
    ) async -> SpokenReading {
        let began = ContinuousClock.now
        while true {
            let reading = now(root)
            if reading.hasOfSwiftUI, isThere(reading) {
                // What comes a turn later.
                try? await Task.sleep(for: .milliseconds(300))
                return now(root)
            }
            let waited = ContinuousClock.now - began
            if waited > .seconds(8) { return reading }
            if !reading.hasOfSwiftUI, before == nil, wasNeeded || waited > .seconds(2) { ask() }
            try? await Task.sleep(for: .milliseconds(100))
        }
    }

    /// Where VoiceOver would be with the keyboard: what the window and the app give as focused.
    static func focused(in window: NSWindow) -> [SpokenElement] {
        [window as NSObject, NSApplication.shared]
            .compactMap { Ask.object($0, "accessibilityFocusedUIElement") as? NSObject }
            .map { SpokenElement($0, depth: 0) }
    }

    /// Tells the app that an assistive program is there, and keeps what it had before.
    private static func ask() {
        wasNeeded = true
        let app = NSApplication.shared
        let selector = NSSelectorFromString("accessibilityAttributeValue:")
        let had =
            app.responds(to: selector)
            ? app.perform(selector, with: enhanced)?.takeUnretainedValue() as? NSNumber : nil
        before = had ?? NSNumber(value: false)
        set(NSNumber(value: true))
    }

    /// Takes back what `ask` told the app.
    static func leave() {
        guard let before else { return }
        set(before)
        Self.before = nil
    }

    /// The old way to set an attribute, which is deprecated and so is not written as a call.
    private static func set(_ value: NSNumber) {
        let app = NSApplication.shared
        let selector = NSSelectorFromString("accessibilitySetValue:forAttribute:")
        guard app.responds(to: selector) else { return }
        _ = app.perform(selector, with: value, with: enhanced)
    }
}

/// For a suite: after each of its tests the app is no longer told that a screen reader is there, so that no test runs
/// as if one were because of a test before it. Within a test it stays so, for all its readings.
struct ScreenReaderLeft: SuiteTrait, TestTrait, TestScoping {
    // A trait of a suite that goes to each test must be one of a test too, or the run of the tests crashes.
    var isRecursive: Bool { true }

    func provideScope(
        for test: Test, testCase: Test.Case?,
        performing function: @Sendable () async throws -> Void
    ) async throws {
        defer { await Spoken.leave() }
        try await function()
    }
}

extension Trait where Self == ScreenReaderLeft {
    static var leavesNoScreenReader: Self { Self() }
}
