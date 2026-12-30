import DebateFormats
import Foundation

/// Speech and prep timing. Times come from dates, not ticks, so they stay
/// correct if the app stalls or the Mac sleeps. Only one clock runs at a time.
public struct RoundClock: Codable, Hashable, Sendable {
    private enum Running: Codable, Hashable, Sendable {
        case speech(since: Date)
        case prep(Team, since: Date)
    }

    public let speeches: [Speech]
    private let prepSeconds: Int
    private let index: Int
    /// Seconds used by each speech, kept so a debater can go back to one.
    private let speechUsed: [String: TimeInterval]
    private let firstPrepUsed: TimeInterval
    private let secondPrepUsed: TimeInterval
    private let running: Running?

    public init(speeches: [Speech], prepSeconds: Int) {
        self.init(
            speeches: speeches, prepSeconds: prepSeconds, index: 0,
            speechUsed: [:], firstPrepUsed: 0, secondPrepUsed: 0, running: nil)
    }

    private init(
        speeches: [Speech], prepSeconds: Int, index: Int, speechUsed: [String: TimeInterval],
        firstPrepUsed: TimeInterval, secondPrepUsed: TimeInterval, running: Running?
    ) {
        self.speeches = speeches
        self.prepSeconds = prepSeconds
        self.index = index
        self.speechUsed = speechUsed
        self.firstPrepUsed = firstPrepUsed
        self.secondPrepUsed = secondPrepUsed
        self.running = running
    }

    /// Nil after the last speech.
    public var currentSpeech: Speech? {
        speeches.indices.contains(index) ? speeches[index] : nil
    }

    public var isSpeechRunning: Bool {
        if case .speech = running { true } else { false }
    }

    public var runningPrep: Team? {
        if case .prep(let team, _) = running { team } else { nil }
    }

    /// Starts or pauses the speech. Once its time is up, selects the next one.
    public func togglingSpeech(at now: Date) -> RoundClock {
        guard currentSpeech != nil else { return self }
        if speechRemaining(at: now) <= 0 { return finishingSpeech(at: now) }
        let paused = pausing(at: now)
        return isSpeechRunning ? paused : paused.with(running: .speech(since: now))
    }

    /// Ends the speech early and selects the next one without starting it.
    public func finishingSpeech(at now: Date) -> RoundClock {
        currentSpeech == nil ? self : selecting(index + 1, at: now)
    }

    /// Undoes a speech finished by mistake. It keeps the time it had left.
    public func returningToPreviousSpeech(at now: Date) -> RoundClock {
        index == 0 ? self : selecting(index - 1, at: now)
    }

    public var hasPreviousSpeech: Bool { index > 0 }

    /// Pauses the current speech and selects another. Running prep continues.
    private func selecting(_ index: Int, at now: Date) -> RoundClock {
        let paused = pausing(at: now)
        return RoundClock(
            speeches: speeches, prepSeconds: prepSeconds, index: index, speechUsed: paused.speechUsed,
            firstPrepUsed: paused.firstPrepUsed, secondPrepUsed: paused.secondPrepUsed,
            running: runningPrep.map { .prep($0, since: now) })
    }

    public func togglingPrep(_ team: Team, at now: Date) -> RoundClock {
        let paused = pausing(at: now)
        return runningPrep == team ? paused : paused.with(running: .prep(team, since: now))
    }

    /// Uses new times while keeping the time already spent.
    public func settingTimes(speeches: [Speech], prepSeconds: Int) -> RoundClock {
        RoundClock(
            speeches: speeches, prepSeconds: prepSeconds, index: index, speechUsed: speechUsed,
            firstPrepUsed: firstPrepUsed, secondPrepUsed: secondPrepUsed, running: running)
    }

    /// Gives each team the other's prep, for a round set up on the wrong side.
    public func swappingPrep() -> RoundClock {
        let swapped: Running? = if case .prep(let team, let since) = running {
            .prep(team.other, since: since)
        } else {
            running
        }
        return RoundClock(
            speeches: speeches, prepSeconds: prepSeconds, index: index, speechUsed: speechUsed,
            firstPrepUsed: secondPrepUsed, secondPrepUsed: firstPrepUsed, running: swapped)
    }

    /// Negative in overtime.
    public func speechRemaining(at now: Date) -> TimeInterval {
        guard let speech = currentSpeech else { return 0 }
        return TimeInterval(speech.seconds) - speechUsed(at: now)
    }

    public func prepRemaining(_ team: Team, at now: Date) -> TimeInterval {
        max(0, TimeInterval(prepSeconds) - prepUsed(team, at: now))
    }

    /// Speeches that were finished or have run out of time.
    public func endedSpeechIDs(at now: Date) -> Set<String> {
        let isCurrentOver = currentSpeech != nil && speechRemaining(at: now) <= 0
        return Set(speeches.prefix(isCurrentOver ? index + 1 : index).map(\.id))
    }

    private func speechUsed(at now: Date) -> TimeInterval {
        let used = currentSpeech.flatMap { speechUsed[$0.id] } ?? 0
        guard case .speech(let since) = running else { return used }
        return used + max(0, now.timeIntervalSince(since))
    }

    private func prepUsed(_ team: Team, at now: Date) -> TimeInterval {
        let used = team == .first ? firstPrepUsed : secondPrepUsed
        guard case .prep(team, let since) = running else { return used }
        return used + max(0, now.timeIntervalSince(since))
    }

    private func pausing(at now: Date) -> RoundClock {
        let current = currentSpeech.map { [$0.id: speechUsed(at: now)] } ?? [:]
        return RoundClock(
            speeches: speeches, prepSeconds: prepSeconds, index: index,
            speechUsed: speechUsed.merging(current) { $1 }, firstPrepUsed: prepUsed(.first, at: now),
            secondPrepUsed: prepUsed(.second, at: now), running: nil)
    }

    private func with(running: Running?) -> RoundClock {
        RoundClock(
            speeches: speeches, prepSeconds: prepSeconds, index: index, speechUsed: speechUsed,
            firstPrepUsed: firstPrepUsed, secondPrepUsed: secondPrepUsed, running: running)
    }
}
