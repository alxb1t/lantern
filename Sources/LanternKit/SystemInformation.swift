import Foundation

extension ToolRunner {
    /// The entries of one part of System Information, each in the form that the reader needs. Nothing when
    /// the tool gives no answer, or one of another form.
    func entries<Entry: Decodable>(of part: SystemTool.ProfilerData) -> [Entry]? {
        usleep(500_000)
        guard let output = run(.systemProfiler(part)).output,
            let parts = try? JSONDecoder().decode([String: [Entry]].self, from: Data(output.utf8))
        else { return nil }
        return parts[part.rawValue]
    }
}

extension SystemTool.ProfilerData {
    /// How a value of this part was read.
    var how: String { "\(SystemTool.Program.systemProfiler.rawValue) \(rawValue)" }
}
