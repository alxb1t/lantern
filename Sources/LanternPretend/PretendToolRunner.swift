import LanternKit

/// System tools that give what a test tells them to. A tool it was told nothing about does not start.
public struct PretendToolRunner: ToolRunner {
    private let outcomes: [SystemTool: ToolOutcome]

    public init(_ outcomes: [SystemTool: ToolOutcome]) {
        self.outcomes = outcomes
    }

    public func run(_ tool: SystemTool) -> ToolOutcome {
        outcomes[tool] ?? .notStarted
    }
}
