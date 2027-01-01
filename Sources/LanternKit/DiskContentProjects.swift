import Foundation

extension DiskContent {
    /// The dependency folders by project.
    public struct Dependencies: Equatable, Sendable {
        /// Such as `250 in 19 projects`. Nothing for an empty list.
        public let count: String?
        public let sort: DiskSort
        public let rows: [Project]
        /// The code folders that are not on this Mac, each with a row of its own, at the end of the list.
        public let elsewhere: [Unsized]
        /// The code folders whose search was cut off: they stand after those.
        public let cutOff: [Unsized]
        /// Such as `Show 16 more`, when the list is not whole.
        public let more: String?
        /// Why the list is empty.
        public let message: String?
        /// Whether a button opens the settings, where the code folders are set.
        public let offersSettings: Bool
        /// Says that code folders of the list could not be read, or are not read yet, so that their projects are not
        /// here.
        public let unread: String?

        public static let title = "Dependency folders"
        public static let sortTitle = "Sort by"
        public static let columnTitles = ["Project", "Folders", "Size", "Project last touched"]
        /// How many the short list has.
        static let shortest = 3

        init(
            _ projects: [DependencyProject], codeFolders: [String], unread: [String],
            unreadable: [String], elsewhere: [String], cutOff: [String], home: String,
            sort: DiskSort,
            isLong: Bool,
            now: Date,
            clock: ClockStyle
        ) {
            // One that has its row needs no sentence.
            self.unread = Self.words(
                forUnread: unread.filter { !elsewhere.contains($0) && !cutOff.contains($0) },
                unreadable: unreadable,
                home: home)
            func unsized(_ folders: [String], _ words: String) -> [Unsized] {
                codeFolders.filter(folders.contains).map {
                    Unsized(path: $0, name: CodeFolder.name(of: $0, home: home), words: words)
                }
            }
            self.elsewhere = unsized(elsewhere, FolderAnswer.notOnThisMacWords)
            self.cutOff = unsized(cutOff, FolderAnswer.notReadWords)
            self.sort = sort
            offersSettings = codeFolders.isEmpty
            guard !codeFolders.isEmpty, !projects.isEmpty else {
                // A folder that was not looked into is none in which nothing was found.
                message =
                    codeFolders.isEmpty
                    ? "No code folders are set."
                    : self.elsewhere.isEmpty && self.cutOff.isEmpty
                        ? "No dependency folders found." : nil
                count = nil
                rows = []
                more = nil
                return
            }
            message = nil
            let folders = projects.reduce(0) { $0 + $1.folders }
            count =
                "\(folders) in \(projects.count) \(projects.count == 1 ? "project" : "projects")"
            let ranked = projects.sorted { one, other in
                switch sort {
                case .size:
                    (-one.bytes, one.name, one.path) < (-other.bytes, other.name, other.path)
                // The one untouched the longest first, and those without files of their own last.
                case .untouched:
                    (one.lastTouched ?? .distantFuture, one.name, one.path)
                        < (other.lastTouched ?? .distantFuture, other.name, other.path)
                }
            }
            let shown = isLong ? ranked : Array(ranked.prefix(Self.shortest))
            rows = shown.map { Project($0, home: home, now: now, clock: clock) }
            more = shown.count < ranked.count ? "Show \(ranked.count - shown.count) more" : nil
        }

        /// Of those that are not read: first what the scan could not open, and then what it has not tried.
        private static func words(
            forUnread folders: [String], unreadable: [String], home: String
        ) -> String? {
            func name(_ folder: String) -> String { CodeFolder.name(of: folder, home: home) }
            let shut = folders.filter(unreadable.contains)
            let waiting = folders.filter { !unreadable.contains($0) }
            var sentences: [String] = []
            if let first = shut.first {
                sentences.append(
                    shut.count == 1
                        ? "\(name(first)) could not be read."
                        : "\(shut.count) code folders could not be read.")
            }
            if let first = waiting.first {
                sentences.append(
                    waiting.count == 1
                        ? "\(name(first)) is not read yet. Rescan reads it now."
                        : "\(waiting.count) code folders are not read yet. Rescan reads them now.")
            }
            return sentences.isEmpty ? nil : sentences.joined(separator: " ")
        }
    }

    /// A code folder without a size: one that is not on this Mac, and nothing of it is known, or one whose search an
    /// error cut off, and its projects are not known.
    public struct Unsized: Equatable, Sendable {
        /// Its full path: the tooltip.
        public let path: String
        /// As it is written: `~/Code`.
        public let name: String
        /// What stands for its size.
        public let words: String

        public var spoken: String { "\(name), \(words)" }
    }

    public struct Project: Equatable, Sendable {
        /// Its full path: the tooltip, which tells two of one name apart.
        public let path: String
        public let name: String
        /// As it is shown after the name: from the home folder on, and cut in the middle as that of a known place.
        public let shownPath: String
        /// The same whole, for VoiceOver.
        private let pathFromHome: String
        public let folders: String
        public let size: String
        public let touched: String
        /// Old and large: it stands out by weight.
        public let isOld: Bool

        public var spoken: String {
            [
                name, pathFromHome, "\(folders) \(folders == "1" ? "folder" : "folders")", size,
                "last touched \(touched)",
            ].joined(separator: ", ")
        }

        /// Dependency folders of this size or more, in a project untouched for long, stand out.
        private static let largeBytes = 1_000_000_000

        init(_ project: DependencyProject, home: String, now: Date, clock: ClockStyle) {
            path = project.path
            name = project.name
            pathFromHome = CodeFolder.name(of: project.path, home: home)
            shownPath = DiskContent.Place.shortened(pathFromHome)
            folders = "\(project.folders)"
            size = BytesInWords.onDisk(project.bytes)
            let days = project.lastTouched.map { clock.days(from: $0, to: now) }
            touched = days.map(ClockStyle.age) ?? "not available"
            isOld = project.bytes >= Self.largeBytes && (days ?? 0) >= ClockStyle.oldDays
        }
    }
}
