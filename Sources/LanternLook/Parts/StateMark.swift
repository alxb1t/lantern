import LanternKit
import SwiftUI

/// The mark of a state, 12 points wide and high. For *ok* there is none.
public struct StateMark: View {
    private let status: Status

    public init(status: Status) {
        self.status = status
    }

    public var body: some View {
        if let symbol {
            Image(systemName: symbol)
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(Color(status.colour))
                .frame(width: 12, height: 12)
        }
    }

    private var symbol: String? {
        switch status {
        case .ok: nil
        case .watch: "exclamationmark.circle"
        case .warn: "exclamationmark.triangle.fill"
        }
    }
}

extension Status {
    /// That of its mark and of the word beside it.
    var colour: ColourToken {
        switch self {
        case .ok: .textSecondary
        case .watch: .stateWatch
        case .warn: .stateWarn
        }
    }
}
