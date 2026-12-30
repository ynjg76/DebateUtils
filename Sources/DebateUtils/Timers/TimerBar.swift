import DebateFormats
import RoundStore
import SwiftUI

/// The round's name, the current speech, and both prep clocks.
struct TimerBar: View {
    let round: Round
    let clock: ClockController
    let editSetup: () -> Void

    var body: some View {
        // Nothing changes while the clocks are stopped, so rarely redraw then.
        TimelineView(.periodic(from: .now, by: clock.isRunning ? 0.2 : 60)) { _ in
            HStack(spacing: 20) {
                Button(action: editSetup) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(round.format.event.title).font(.headline)
                        Text(side).font(.caption).foregroundStyle(.secondary)
                    }
                }
                .buttonStyle(.plain).help("Change the round setup")
                .frame(maxWidth: .infinity, alignment: .leading)
                speech
                HStack(spacing: 8) {
                    PrepButton(
                        name: "Our prep", remaining: clock.ourPrepRemaining,
                        isRunning: clock.isOurPrepRunning, ink: ink(round.ourTeam), action: clock.toggleOurPrep)
                    PrepButton(
                        name: "Their prep", remaining: clock.theirPrepRemaining,
                        isRunning: clock.isTheirPrepRunning, ink: ink(round.ourTeam.other),
                        action: clock.toggleTheirPrep)
                }
                .frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 10)
    }

    private var side: String {
        guard round.format.event == .publicForum else { return round.sideName }
        return "\(round.sideName), speaking \(round.ourTeam == .first ? "1st" : "2nd")"
    }

    @ViewBuilder private var speech: some View {
        if let current = clock.currentSpeech {
            HStack(spacing: 12) {
                previousButton
                Text(current.name).fontWeight(.semibold)
                    .foregroundStyle(current.team.map(ink) ?? Color.primary)
                    .lineLimit(1).minimumScaleFactor(0.8)
                    // A fixed width keeps the buttons still between speeches.
                    .frame(width: 140, alignment: .trailing)
                Text(ClockController.label(clock.speechRemaining))
                    .font(.system(size: 30, weight: .medium)).monospacedDigit().frame(minWidth: 88)
                    .foregroundStyle(clock.speechRemaining <= 0 ? Theme.alert : Color.primary)
                    .accessibilityLabel("Time left in \(current.name)")
                    .accessibilityValue(ClockController.label(clock.speechRemaining))
                Button(action: clock.toggleSpeech) {
                    Image(systemName: speechSymbol).frame(width: 16)
                }
                .help("Start or pause (\u{2318}T)").accessibilityLabel("Start or pause speech")
                Button(action: clock.finishSpeech) { Image(systemName: "forward.end.fill").frame(width: 16) }
                    .help("Finish this speech (\u{21E7}\u{2318}T)").accessibilityLabel("Finish speech")
            }
        } else {
            HStack(spacing: 12) {
                previousButton
                Text("Round over").foregroundStyle(.secondary)
            }
        }
    }

    private var previousButton: some View {
        Button(action: clock.returnToPreviousSpeech) { Image(systemName: "backward.end.fill").frame(width: 16) }
            .help("Back to the previous speech (\u{2325}\u{2318}T)").accessibilityLabel("Previous speech")
            .disabled(!clock.hasPreviousSpeech)
    }

    private var speechSymbol: String {
        if clock.speechRemaining <= 0 { return "forward.fill" }
        return clock.isSpeechRunning ? "pause.fill" : "play.fill"
    }

    private func ink(_ team: Team) -> Color { Color(nsColor: Theme.ink(team)) }
}

private struct PrepButton: View {
    let name: String
    let remaining: TimeInterval
    let isRunning: Bool
    let ink: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 1) {
                Text(name).font(.caption).foregroundStyle(.secondary)
                HStack(spacing: 4) {
                    Image(systemName: isRunning ? "pause.fill" : "play.fill").font(.caption2)
                    Text(ClockController.label(remaining)).monospacedDigit().fontWeight(.medium)
                }
                .foregroundStyle(remaining <= 0 ? Theme.alert : ink)
            }
            .padding(.horizontal, 10).padding(.vertical, 4)
            .background(isRunning ? ink.opacity(0.14) : .clear, in: RoundedRectangle(cornerRadius: 6))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(name).accessibilityValue(ClockController.label(remaining))
        .accessibilityHint(isRunning ? "Pauses the clock" : "Starts the clock")
    }
}
