import Foundation
import LanternKit

/// The states of the Hogs view that the design has a frame of, each with the figures of its frame.
public enum HogsScene: String, CaseIterable, Sendable {
    case processes
    case sevenDays = "7-days"
    case firstDay = "first-day"
    case services

    /// That of the file, without the appearance.
    public var frame: String { "hogs-\(rawValue)" }

    /// The state of the frame of the window round the view.
    public var overview: Overview { PopoverScene.normal.overview }

    public var content: HogsContent {
        guard self == .services else {
            return HogsContent(
                list: .processes, period: period, day: day, isLit: true, clock: PopoverScene.clock)
        }
        return Self.content(of: Self.listing)
    }

    /// The window of the list of services with this of it.
    public static func content(of listing: ServiceListing) -> HogsContent {
        let clock = PopoverScene.clock
        return HogsContent(
            list: .services, services: HogsContent.Services(listing, clock: clock), clock: clock)
    }

    private var period: HogsPeriod { self == .sevenDays ? .week : .day }

    /// What the record says. On the first day it began at 13:44, and only the last bar has a row.
    private var day: HogsDay {
        // The last whole minute.
        let end = PopoverScene.date((14, 32, 0))
        let hogs =
            switch self {
            case .processes: Self.ofTheDay
            case .sevenDays: Self.ofTheWeek
            case .firstDay: Self.ofTheFirstDay
            // It has no list of processes.
            case .services: [Hog]()
            }
        let stretches = period == .week ? 21 : 24
        let isFirstDay = self == .firstDay
        return HogsDay(
            period: period, end: end,
            historyBegan: isFirstDay ? PopoverScene.date((13, 44, 0)) : end - 30 * 86_400,
            hasRows: (0..<stretches).map { !isFirstDay || $0 == stretches - 1 },
            processes: hogs.map { hog in
                // The heights of the frame's bars, as CPU time: only their shares count.
                let without = [Int](repeating: 0, count: stretches - hog.bars.count)
                return HogsDay.Hog(
                    name: hog.name, app: hog.app, cpuTime: .seconds(hog.minutes * 60),
                    residentBytes: hog.residentBytes,
                    byStretch: (without + hog.bars).map { .seconds($0) })
            })
    }

    private typealias Hog = (
        name: String, app: String, minutes: Int, residentBytes: Int, bars: [Int]
    )

    private static let ofTheDay: [Hog] = [
        (
            "zed", "Zed", 101, 1_288_490_189,
            [
                1061, 768, 706, 1169, 0, 0, 1133, 858, 890, 0, 0, 0, 0, 0, 0, 0, 0, 1237, 776, 1317,
                1191, 647, 1131, 1181,
            ]
        ),
        (
            "Safari Web Content", "Safari", 62, 2_040_109_466,
            [
                826, 0, 194, 615, 0, 0, 253, 974, 1042, 0, 0, 0, 0, 0, 0, 0, 0, 347, 644, 865, 0,
                632, 645, 804,
            ]
        ),
        (
            "WindowServer", "macOS", 58, 644_245_094,
            [
                759, 980, 1140, 1202, 0, 0, 1305, 821, 981, 0, 0, 0, 0, 0, 0, 0, 0, 708, 1195, 890,
                708, 1203, 925, 933,
            ]
        ),
        (
            "com.docker.virtualization", "Docker", 47, 2_254_857_830,
            [
                1202, 1055, 1228, 1187, 1014, 1168, 1184, 1045, 1056, 1043, 1106, 1136, 1081, 1071,
                1017, 1027, 1123, 1145, 1176, 1148, 1081, 1106, 1064, 1070,
            ]
        ),
        (
            "swiftpm-testing-helper", "Swift", 38, 322_122_547,
            [0, 0, 0, 0, 0, 0, 840, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1400, 0, 0, 0]
        ),
        (
            "ecosystemd", "macOS", 25, 96_468_992,
            [
                1033, 1189, 1091, 1033, 1191, 1103, 1105, 1229, 1022, 1104, 1107, 1186, 1065, 1090,
                1032, 1069, 1143, 1142, 1069, 1016, 1133, 1040, 1078, 1188,
            ]
        ),
        (
            "ecosystemanalyticsd", "macOS", 19, 67_108_864,
            [
                1145, 1176, 1148, 1081, 1106, 1064, 1070, 1078, 1114, 1012, 1142, 1112, 1211, 1133,
                1176, 1066, 1203, 1132, 1087, 1209, 1030, 1231, 1158, 1100,
            ]
        ),
        (
            "sourcekit-lsp", "Zed", 16, 858_993_459,
            [
                274, 820, 1116, 562, 0, 0, 388, 136, 470, 0, 0, 0, 0, 0, 0, 0, 0, 134, 493, 825,
                714, 729, 350, 203,
            ]
        ),
        (
            "ollama", "Ollama", 12, 429_496_730,
            [0, 0, 0, 0, 0, 0, 840, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1400, 0, 0, 0]
        ),
        (
            "mds_stores", "macOS", 11, 92_274_688,
            [
                245, 217, 294, 182, 308, 262, 225, 236, 215, 208, 295, 1400, 1400, 250, 186, 174,
                258, 235, 300, 286, 172, 189, 202, 308,
            ]
        ),
        (
            "trustd", "macOS", 9, 42_991_616,
            [
                1035, 1107, 1173, 1151, 1154, 1078, 1049, 1051, 1224, 1066, 1041, 1154, 1185, 1175,
                1099, 1189, 1086, 1201, 1098, 1193, 1047, 1144, 1222, 1073,
            ]
        ),
        (
            "backupd", "macOS", 6, 38_797_312,
            [
                172, 250, 280, 241, 284, 221, 180, 233, 251, 265, 295, 1400, 1400, 293, 304, 229,
                229, 177, 223, 233, 271, 192, 206, 269,
            ]
        ),
    ]
    private static let ofTheWeek: [Hog] = [
        (
            "zed", "Zed", 680, 1_288_490_189,
            [
                0, 1105, 537, 0, 711, 951, 0, 842, 809, 0, 753, 522, 0, 1181, 359, 0, 1055, 421, 0,
                1318, 616,
            ]
        ),
        (
            "Safari Web Content", "Safari", 408, 2_040_109_466,
            [0, 805, 194, 0, 967, 974, 0, 242, 169, 0, 0, 347, 0, 174, 645, 0, 0, 137, 0, 699, 83]
        ),
        (
            "WindowServer", "macOS", 365, 644_245_094,
            [
                0, 935, 602, 0, 750, 896, 0, 717, 801, 0, 1274, 625, 0, 934, 404, 0, 1321, 554, 0,
                861, 648,
            ]
        ),
        (
            "com.docker.virtualization", "Docker", 331, 2_254_857_830,
            [
                1199, 1147, 1120, 1038, 1076, 1141, 1200, 1196, 1228, 1140, 1155, 1011, 1124, 1083,
                998, 1103, 1048, 1082, 986, 1062, 1056,
            ]
        ),
        (
            "swiftpm-testing-helper", "Swift", 182, 322_122_547,
            [
                205, 207, 139, 148, 1260, 0, 209, 115, 163, 185, 156, 115, 130, 1260, 172, 85, 154,
                119, 0, 1260, 109,
            ]
        ),
        (
            "ecosystemd", "macOS", 174, 96_468_992,
            [
                1194, 984, 1039, 1138, 1011, 1059, 1255, 1098, 1190, 1195, 1104, 1057, 1259, 1057,
                1110, 1014, 1136, 1224, 989, 1100, 1259,
            ]
        ),
        (
            "ecosystemanalyticsd", "macOS", 131, 67_108_864,
            [
                1023, 1141, 1206, 991, 1014, 1101, 1155, 1001, 1203, 1067, 1120, 1149, 1234, 1098,
                1020, 1134, 1197, 1075, 1168, 1103, 1200,
            ]
        ),
        (
            "sourcekit-lsp", "Zed", 107, 858_993_459,
            [
                0, 96, 718, 0, 363, 743, 0, 530, 388, 0, 627, 481, 0, 396, 261, 0, 458, 825, 0, 110,
                216,
            ]
        ),
        (
            "ollama", "Ollama", 72, 429_496_730,
            [
                122, 0, 131, 104, 1260, 0, 111, 108, 175, 125, 182, 196, 112, 1260, 138, 159, 0,
                101, 205, 1260, 137,
            ]
        ),
        (
            "mds_stores", "macOS", 58, 92_274_688,
            [
                1189, 242, 155, 1288, 189, 145, 1192, 179, 184, 1147, 178, 278, 1213, 231, 144,
                1285, 176, 193, 1385, 197, 267,
            ]
        ),
        (
            "trustd", "macOS", 54, 42_991_616,
            [
                1057, 1110, 1014, 1136, 1224, 989, 1100, 1259, 1013, 1107, 1061, 1067, 1144, 1017,
                1021, 1003, 1217, 1207, 1109, 1164, 1029,
            ]
        ),
        (
            "backupd", "macOS", 41, 38_797_312,
            [
                1238, 160, 217, 1337, 188, 234, 1243, 250, 267, 1171, 252, 146, 1302, 205, 144,
                1218, 231, 197, 1290, 149, 171,
            ]
        ),
    ]
    private static let ofTheFirstDay: [Hog] = [
        ("zed", "Zed", 9, 1_288_490_189, [1260]),
        ("WindowServer", "macOS", 6, 644_245_094, [1260]),
        ("Safari Web Content", "Safari", 5, 2_040_109_466, [1260]),
        ("ecosystemd", "macOS", 4, 96_468_992, [1260]),
        ("com.docker.virtualization", "Docker", 4, 2_254_857_830, [1260]),
        ("ecosystemanalyticsd", "macOS", 2, 67_108_864, [1260]),
        ("trustd", "macOS", 1, 42_991_616, [1260]),
    ]
}
