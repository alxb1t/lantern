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

    /// Rows that stand together, with a hairline between two of them, and the heading over them.
    struct RowGroup: Sendable {
        var heading: String?
        var rows: [SettingsContent.Row]
    }

    /// The rows above the folders, from the top down: the sheet draws this list, and its height is counted from it.
    static let groups = [
        RowGroup(rows: [.startAtLogin, .appearance]),
        RowGroup(heading: SettingsContent.notificationsTitle, rows: [.overload, .health]),
    ]

    /// Whether a hairline comes next below this row and the lines under it: another row of its group follows.
    static func isOverHairline(_ row: SettingsContent.Row) -> Bool {
        groups.contains { $0.rows.dropLast().contains(row) }
    }

    /// The rows of the list, with their hairlines and headings.
    private static func height(of groups: [RowGroup]) -> Double {
        groups.reduce(0) { height, group in
            let rows = Double(group.rows.count) * row + Double(group.rows.count - 1) * hairline
            return height + (group.heading == nil ? 0 : heading) + rows
        }
    }

    /// The list of the folders, when it is whole.
    static func listHeight(folders count: Int) -> Double {
        count == 0 ? 0 : Double(count) * folderRow + Double(count - 1) * hairline
    }

    /// All but the list.
    private static func around(_ content: SettingsContent, _ groups: [RowGroup]) -> Double {
        let notes = SettingsContent.Row.allCases.reduce(0) { height, row in
            let lines = Double(content.notes(under: row).count)
            return height + lines * note + (isOverHairline(row) && lines > 0 ? belowNote : 0)
        }
        let foot = aboveDone + max(Double(LanternDrawing.groundSize.height), doneHeight)
        // The heading that is no part of the list is that of the folders.
        return paddingTop + TypeToken.title.line + belowTitle + height(of: groups) + notes + heading
            + aboveAdd + addHeight + foot + paddingBottom
    }

    /// How high the list is in a window that is so high.
    static func listRoom(
        _ content: SettingsContent, inWindow window: Double, groups: [RowGroup] = groups
    ) -> Double {
        min(
            listHeight(folders: content.folders.count),
            max(folderRow, window - margin - around(content, groups)))
    }

    static func height(
        _ content: SettingsContent, inWindow window: Double, groups: [RowGroup] = groups
    ) -> Double {
        around(content, groups) + listRoom(content, inWindow: window, groups: groups)
    }
}
