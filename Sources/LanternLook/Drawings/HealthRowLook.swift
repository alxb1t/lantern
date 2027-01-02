import LanternKit

extension HealthRow {
    /// What VoiceOver says of it, but for its trend, which is an element of its own.
    var spoken: String {
        let value = [figure.text, unit].compactMap(\.self).joined(separator: " ")
        return [name, status.map { "\($0)" }, value, line].compactMap(\.self)
            .joined(separator: ", ")
    }
}
