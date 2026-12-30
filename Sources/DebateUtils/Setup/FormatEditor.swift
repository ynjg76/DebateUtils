import DebateFormats
import SwiftUI

/// Edits speech and prep times, written as minutes or minutes:seconds.
struct FormatEditor: View {
    private nonisolated static let longestInMinutes = 60

    @Binding var format: DebateFormat

    var body: some View {
        Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 6) {
            ForEach(format.speeches) { speech in
                TimeRow(name: speech.name, seconds: speech.seconds) {
                    format = format.settingSeconds($0, forSpeech: speech.id)
                }
            }
            Divider()
            TimeRow(name: "Prep for each team", seconds: format.prepSeconds) { format = format.settingPrep($0) }
        }
    }

    nonisolated static func seconds(from text: String) -> Int? {
        let parts = text.trimmingCharacters(in: .whitespaces)
            .split(separator: ":", omittingEmptySubsequences: false).map { Int($0) }
        guard (1...2).contains(parts.count), let minutes = parts[0], minutes >= 0 else { return nil }
        let extra = parts.count == 2 ? parts[1] : 0
        guard let extra, (0..<60).contains(extra) else { return nil }
        let total = minutes * 60 + extra
        return (1...longestInMinutes * 60).contains(total) ? total : nil
    }

    nonisolated static func text(_ seconds: Int) -> String {
        "\(seconds / 60):\(String(format: "%02d", seconds % 60))"
    }
}

private struct TimeRow: View {
    let name: String
    let seconds: Int
    let onChange: (Int) -> Void
    @State private var text = ""

    private var isValid: Bool { FormatEditor.seconds(from: text) != nil }

    var body: some View {
        GridRow {
            Text(name)
            TextField(name, text: $text)
                .labelsHidden().multilineTextAlignment(.trailing).monospacedDigit().frame(width: 64)
                .foregroundStyle(isValid ? Color.primary : Theme.alert)
                .help(isValid ? "" : "Use minutes, such as 4 or 4:30")
        }
        .onAppear { text = FormatEditor.text(seconds) }
        .onChange(of: seconds) { _, new in
            if FormatEditor.seconds(from: text) != new { text = FormatEditor.text(new) }
        }
        .onChange(of: text) { _, new in
            if let new = FormatEditor.seconds(from: new), new != seconds { onChange(new) }
        }
    }
}
