import LanternKit
import LanternLook
import SwiftUI

/// The frame `component-row`: the row in its states, what it can hold, and the room it keeps. Its names and figures
/// are samples.
struct ComponentRows: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            heading("The row, its states", isFirst: true)
            docker("rest")
            docker("hover", isHovered: true)
            docker("pressed", isHovered: true, isPressed: true)
            docker("selected or opened", isSelected: true)
            docker("focused", isFocused: true)
            labelled("disabled, scan waits") {
                ListRow {
                    named("Docker", "~/Library/…/com.docker.docker", symbol: "circlebadge.fill")
                    figure("12 GB")
                    age("3 days ago")
                }
                .disabled(true)
            }
            heading("The row, what it can hold")
            labelled("old and large") {
                ListRow {
                    named("Ollama models", "~/.ollama/models", weight: .semibold)
                    figure("10 GB").fontWeight(.semibold)
                    age("4 months ago", .textPrimary).fontWeight(.semibold)
                }
            }
            service(
                "failing", "com.acme.notebook-autocommit", .watch, runs: "134 runs", since: "15 Aug"
            )
            service(
                "crash-looping", "com.example.agent", .warn, runs: "2140 runs",
                since: "today 11:20")
            labelled("empty") {
                ListRow {
                    named("npm cache", "~/.npm")
                    figure("0 GB")
                    age("empty")
                }
            }
            labelled("not found") {
                ListRow {
                    named("Go modules", "~/go/pkg/mod")
                        .foregroundStyle(Color(ColourToken.textSecondary))
                    figure("")
                    age("not found")
                }
            }
            labelled("not allowed") {
                ListRow(keepsControls: true) {
                    named("Downloads", "~/Downloads", symbol: "lock")
                    figure("not allowed")
                    age("")
                } controls: {
                    PushButton("Open System Settings")
                }
            }
            labelled("cannot be read") {
                ListRow {
                    named("Heat", nil)
                    figure("not available")
                    age("")
                }
            }
            labelled("being read") {
                ListRow {
                    named(
                        "Ollama models", "~/.ollama/models", symbol: "arrow.triangle.2.circlepath")
                    figure("10 GB").foregroundStyle(Color(ColourToken.textSecondary))
                    age("reading")
                }
            }
            heading("Room for a later version")
            labelled("one line, one control") {
                ListRow(keepsControls: true, line: "reserved line, 16 high, under the name") {
                    named("Docker", "~/Library/…/com.docker.docker")
                    figure("12 GB")
                    age("3 days ago")
                } controls: {
                    Text("reserved, 116 × 20")
                        .font(.token(.caption))
                        .foregroundStyle(Color(ColourToken.textSecondary))
                        .frame(width: 116, height: 20)
                        .overlay {
                            RoundedRectangle(cornerRadius: 5)
                                .strokeBorder(
                                    Color(ColourToken.lineScale),
                                    style: StrokeStyle(lineWidth: 1, dash: [3]))
                        }
                }
            }
        }
        .padding(.horizontal, 28)
        .padding(.vertical, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .foregroundStyle(Color(ColourToken.textPrimary))
        .background(Color(ColourToken.groundSkyBottom))
    }

    private func heading(_ words: String, isFirst: Bool = false) -> some View {
        Text(words)
            .font(.token(.body))
            .fontWeight(.semibold)
            .padding(.top, isFirst ? 0 : 22)
            .padding(.bottom, 10)
    }

    /// A row with the name of its state before it.
    private func labelled<Row: View>(_ name: String, @ViewBuilder _ row: () -> Row) -> some View {
        HStack(spacing: 0) {
            Text(name)
                .font(.token(.caption))
                .foregroundStyle(Color(ColourToken.textSecondary))
                .frame(width: 116, alignment: .leading)
            row().frame(width: 564)
        }
    }

    private func docker(
        _ state: String, isSelected: Bool = false, isHovered: Bool = false,
        isPressed: Bool = false, isFocused: Bool = false
    ) -> some View {
        labelled(state) {
            ListRow(
                isSelected: isSelected, isHovered: isHovered, isPressed: isPressed,
                isFocused: isFocused
            ) {
                named("Docker", "~/Library/…/com.docker.docker")
                figure("12 GB")
                age("3 days ago")
            } controls: {
                SymbolButton(.showInFinder)
                SymbolButton(.copyPath)
            }
        }
    }

    private func service(
        _ state: String, _ name: String, _ status: Status, runs: String, since: String
    ) -> some View {
        labelled(state) {
            ListRow {
                named(name, nil)
                HStack(spacing: 4) {
                    StateMark(status: status)
                    Text(state)
                        .fontWeight(.semibold)
                        .foregroundStyle(
                            Color(
                                status == .warn ? ColourToken.stateWarn : ColourToken.stateWatch))
                }
                figure(runs)
                age(since)
            }
        }
    }

    /// The first column, which takes the room that the others leave.
    private func named(
        _ name: String, _ path: String?, symbol: String? = nil, weight: Font.Weight = .medium
    ) -> some View {
        HStack(spacing: 6) {
            if let symbol {
                Image(systemName: symbol)
                    .font(.system(size: 10))
                    .foregroundStyle(Color(ColourToken.textSecondary))
                    .frame(width: 12, height: 12)
            }
            Text(name).fontWeight(weight)
            if let path {
                Text(path)
                    .font(.token(.path))
                    .foregroundStyle(Color(ColourToken.textSecondary))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func figure(_ words: String) -> some View {
        Text(words).frame(width: 84, alignment: .trailing)
    }

    private func age(_ words: String, _ colour: ColourToken = .textSecondary) -> some View {
        Text(words)
            .foregroundStyle(Color(colour))
            .frame(width: 104, alignment: .trailing)
    }
}
