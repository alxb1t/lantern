import LanternKit

/// The lengths of the settings sheet: `docs/design/SPEC.md`, section 7, and the frames `settings`,
/// `settings-off-and-empty` and `settings-refused`. The sheet is as high as it needs; in a window that is too small for
/// that, the list of the folders gives way and scrolls.
enum SettingsLook {
    static let width = Dimension.settingsWidth.points
    static let paddingTop = 18.0
    static let paddingSide = 22.0
    static let paddingBottom = 16.0
    static let belowTitle = 6.0
    static let row = 38.0
    static let folderRow = 32.0
    static let hairline = 1.0
    static let aboveHeading = 16.0
    static let belowHeading = 2.0
    static let aboveAdd = 6.0
    static let addHeight = 22.0
    static let aboveDone = 14.0
    static let doneHeight = 24.0
    /// How much of the height of the window the sheet leaves, for as long as the list of the folders can give way. The
    /// list keeps one row. So in the smallest window, of 440, a sheet with a line that says why a switch is disabled
    /// leaves less: 26 with that of the login, 32 with that of the notifications, 10 with both (plan 09, D17). It stays
    /// inside the window, and in any window from 470 on the 40 hold.
    static let margin = 40.0

    static var heading: Double { aboveHeading + TypeToken.caption.line + belowHeading }
    /// Of a line that says why switches are disabled.
    static var note: Double { TypeToken.caption.line }
    /// Between such a line and a hairline that comes after it: the words would stand on it.
    static let belowNote = 6.0
    /// Whether a hairline comes next below the lines under this row.
    static func isOverHairline(_ row: SettingsContent.Row) -> Bool {
        row == .startAtLogin || row == .overload
    }

    /// The list of the folders, when it is whole.
    static func listHeight(folders count: Int) -> Double {
        count == 0 ? 0 : Double(count) * folderRow + Double(count - 1) * hairline
    }

    /// All but the list.
    private static func around(_ content: SettingsContent) -> Double {
        // The two of the first group and the two of the notifications, each pair with its hairline.
        let rows = 4 * row + 2 * hairline
        let notes = SettingsContent.Row.allCases.reduce(0) { height, row in
            let lines = Double(content.notes(under: row).count)
            return height + lines * note + (isOverHairline(row) && lines > 0 ? belowNote : 0)
        }
        let foot = aboveDone + max(Double(LanternDrawing.groundSize.height), doneHeight)
        return paddingTop + TypeToken.title.line + belowTitle + rows + notes + 2 * heading
            + aboveAdd + addHeight + foot + paddingBottom
    }

    /// How high the list is in a window that is so high.
    static func listRoom(_ content: SettingsContent, inWindow window: Double) -> Double {
        min(
            listHeight(folders: content.folders.count),
            max(folderRow, window - margin - around(content)))
    }

    static func height(_ content: SettingsContent, inWindow window: Double) -> Double {
        around(content) + listRoom(content, inWindow: window)
    }
}
