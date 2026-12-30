import DebateFormats
import Foundation
import RoundClock
import Testing

private func t(_ seconds: TimeInterval) -> Date { Date(timeIntervalSince1970: 1_000_000 + seconds) }
private let clock: RoundClock = {
    let format = DebateFormat.standard(.lincolnDouglas)
    return RoundClock(speeches: format.speeches, prepSeconds: format.prepSeconds)
}()

@Test func pauseKeepsTime() {
    let c = clock.togglingSpeech(at: t(0)).togglingSpeech(at: t(60))
    #expect(c.speechRemaining(at: t(999)) == 300)
    #expect(!c.isSpeechRunning)
}

@Test func sleepStillCounts() {
    let c = clock.togglingSpeech(at: t(0))
    #expect(c.speechRemaining(at: t(400)) == -40)
    #expect(c.endedSpeechIDs(at: t(400)) == ["AC"])
}

@Test func movesOnWithoutStarting() {
    let c = clock.togglingSpeech(at: t(0)).togglingSpeech(at: t(361))
    #expect(c.currentSpeech?.id == "CX1")
    #expect(!c.isSpeechRunning)
    #expect(c.speechRemaining(at: t(361)) == 180)
}

@Test func speechStopsPrep() {
    let c = clock.togglingPrep(.second, at: t(0)).togglingSpeech(at: t(30))
    #expect(c.runningPrep == nil)
    #expect(c.prepRemaining(.second, at: t(90)) == 210)
}

@Test func prepPausesSpeech() {
    let c = clock.togglingSpeech(at: t(0)).togglingPrep(.first, at: t(10))
    #expect(!c.isSpeechRunning)
    #expect(c.runningPrep == .first)
    #expect(c.speechRemaining(at: t(500)) == 350)
}

@Test func onlyOneTeamPrepsAtATime() {
    let c = clock.togglingPrep(.first, at: t(0)).togglingPrep(.second, at: t(20))
    #expect(c.runningPrep == .second)
    #expect(c.prepRemaining(.first, at: t(100)) == 220)
}

@Test func prepStopsAtZero() {
    #expect(clock.togglingPrep(.first, at: t(0)).prepRemaining(.first, at: t(500)) == 0)
}

@Test func finishingEarlyEndsTheSpeech() {
    let c = clock.togglingSpeech(at: t(0)).finishingSpeech(at: t(30))
    #expect(c.endedSpeechIDs(at: t(30)) == ["AC"])
    #expect(c.currentSpeech?.id == "CX1")
}

@Test func selectingTheNextSpeechKeepsPrepRunning() {
    let c = clock.togglingSpeech(at: t(0)).togglingPrep(.second, at: t(365)).togglingSpeech(at: t(370))
    #expect(c.currentSpeech?.id == "CX1")
    #expect(c.runningPrep == .second)
    #expect(c.prepRemaining(.second, at: t(375)) == 230)
}

@Test func goingBackRestoresTheTimeUsed() {
    let finished = clock.togglingSpeech(at: t(0)).finishingSpeech(at: t(30))
    let c = finished.returningToPreviousSpeech(at: t(40))
    #expect(c.currentSpeech?.id == "AC")
    #expect(!c.isSpeechRunning)
    #expect(c.speechRemaining(at: t(99)) == 330)
    #expect(c.endedSpeechIDs(at: t(99)).isEmpty)
    #expect(clock.returningToPreviousSpeech(at: t(0)) == clock)
}

@Test func goingBackAndForwardKeepsBothTimes() {
    let c = clock.togglingSpeech(at: t(0)).finishingSpeech(at: t(30))
        .togglingSpeech(at: t(30)).returningToPreviousSpeech(at: t(50)).finishingSpeech(at: t(60))
    #expect(c.currentSpeech?.id == "CX1")
    #expect(c.speechRemaining(at: t(99)) == 160)
}

@Test func goingBackAfterTheLastSpeechReopensTheRound() {
    let over = clock.speeches.reduce(clock) { c, _ in c.finishingSpeech(at: t(0)) }
    #expect(over.returningToPreviousSpeech(at: t(0)).currentSpeech?.id == "2AR")
}

@Test func finishingLastSpeechEndsRound() {
    let c = clock.speeches.reduce(clock) { c, _ in c.finishingSpeech(at: t(0)) }
    #expect(c.currentSpeech == nil)
    #expect(c.togglingSpeech(at: t(1)) == c)
    #expect(c.endedSpeechIDs(at: t(1)).count == 7)
}

@Test func editedTimesKeepProgress() {
    let running = clock.finishingSpeech(at: t(0)).togglingSpeech(at: t(0))
    let format = DebateFormat.standard(.lincolnDouglas).settingSeconds(60, forSpeech: "CX1").settingPrep(100)
    let c = running.settingTimes(speeches: format.speeches, prepSeconds: format.prepSeconds)
    #expect(c.currentSpeech?.id == "CX1")
    #expect(c.speechRemaining(at: t(10)) == 50)
    #expect(c.prepRemaining(.first, at: t(10)) == 100)
}
