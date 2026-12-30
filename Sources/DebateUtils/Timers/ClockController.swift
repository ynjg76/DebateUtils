import DebateFormats
import FlowModel
import Foundation
import Observation
import RoundClock

/// Runs the round's clocks. Changes are saved with the round.
@MainActor @Observable
final class ClockController {
    @ObservationIgnored private let flow: FlowController
    @ObservationIgnored private let now: () -> Date

    init(flow: FlowController, now: @escaping () -> Date = Date.init) {
        self.flow = flow
        self.now = now
    }

    private var clock: RoundClock { flow.round.clock }

    var currentSpeech: Speech? { clock.currentSpeech }
    var isSpeechRunning: Bool { clock.isSpeechRunning }
    var hasPreviousSpeech: Bool { clock.hasPreviousSpeech }
    var isRunning: Bool { clock.isSpeechRunning || clock.runningPrep != nil }
    var isOurPrepRunning: Bool { clock.runningPrep == flow.round.ourTeam }
    var isTheirPrepRunning: Bool { clock.runningPrep == flow.round.ourTeam.other }
    var speechRemaining: TimeInterval { clock.speechRemaining(at: now()) }
    var ourPrepRemaining: TimeInterval { clock.prepRemaining(flow.round.ourTeam, at: now()) }
    var theirPrepRemaining: TimeInterval { clock.prepRemaining(flow.round.ourTeam.other, at: now()) }

    func toggleSpeech() { flow.setClock(clock.togglingSpeech(at: now())) }
    func finishSpeech() { flow.setClock(clock.finishingSpeech(at: now())) }
    func returnToPreviousSpeech() { flow.setClock(clock.returningToPreviousSpeech(at: now())) }
    func toggleOurPrep() { flow.setClock(clock.togglingPrep(flow.round.ourTeam, at: now())) }
    func toggleTheirPrep() { flow.setClock(clock.togglingPrep(flow.round.ourTeam.other, at: now())) }

    func unanswered(in sheet: FlowSheet) -> Set<UUID> {
        sheet.unanswered(ended: clock.endedSpeechIDs(at: now()))
    }

    /// Minutes and seconds, rounded up so that zero means time is up.
    nonisolated static func label(_ seconds: TimeInterval) -> String {
        let whole = Int(seconds.rounded(.up))
        let size = abs(whole)
        return "\(whole < 0 ? "-" : "")\(size / 60):\(String(format: "%02d", size % 60))"
    }
}
