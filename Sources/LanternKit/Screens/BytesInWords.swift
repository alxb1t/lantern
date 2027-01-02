/// The one place that turns bytes into words, in two ways: a size on disk is counted in thousands, as Finder
/// counts it, and memory in 1024s, as macOS shows memory. The units have the same names for both.
///
/// How many digits are shown, for both:
/// - `GB` from 0.1 GB on, `MB` from 1 MB on, and `KB` below that. Nothing at all is `0 GB`.
/// - A number of GB or MB below 20 has one decimal: `0.8 GB`, `11.0 GB`. From 20 on it has none, for the
///   decimal then says little: `21 GB`, `494 GB`. Kilobytes have none.
/// - What is a whole number to the byte has no decimal either: `16 GB` of memory, `8 GB` of swap.
///
/// The words are the same in every language that the Mac is set to: a point, and no mark between thousands.
package enum BytesInWords {
    package static func onDisk(_ bytes: Int) -> String {
        words(for: bytes, step: 1000)
    }

    package static func inMemory(_ bytes: Int) -> String {
        words(for: bytes, step: 1024)
    }

    private static func words(for bytes: Int, step: Int) -> String {
        let (kilobyte, megabyte, gigabyte) = (step, step * step, step * step * step)
        // What is rounded decides on the unit, so that no size reads `1000 KB` or `100 MB`.
        if bytes == 0 || rounded(bytes, to: megabyte) >= 100 {
            return number(of: gigabyte, in: bytes) + " GB"
        }
        if rounded(bytes, to: kilobyte) >= 1000 {
            return number(of: megabyte, in: bytes) + " MB"
        }
        return "\(max(1, rounded(bytes, to: kilobyte))) KB"
    }

    private static func number(of unit: Int, in bytes: Int) -> String {
        let tenths = Int((Double(bytes) * 10 / Double(unit)).rounded())
        return bytes.isMultiple(of: unit) || tenths >= 200
            ? "\(rounded(bytes, to: unit))" : "\(tenths / 10).\(tenths % 10)"
    }

    private static func rounded(_ bytes: Int, to unit: Int) -> Int {
        Int((Double(bytes) / Double(unit)).rounded())
    }
}
