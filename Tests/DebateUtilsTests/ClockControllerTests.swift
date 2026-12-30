import DebateFormats
import FlowModel
import Foundation
import RoundStore
import Testing

@testable import DebateUtils

@MainActor private final class Time {
    var now = Date(timeIntervalSinceReferenceDate: 0)
}

@MainActor @Test func ourPrepUsesOurTeam() {
    let time = Time()
    let flow = makeFlow(.publicForum, ourTeam: .second)
    let clock = ClockController(flow: flow, now: { time.now })
    clock.toggleOurPrep()
    #expect(flow.round.clock.runningPrep == .second)
    clock.toggleTheirPrep()
    #expect(flow.round.clock.runningPrep == .first)
    clock.toggleTheirPrep()
    #expect(flow.round.clock.runningPrep == nil)
}

@MainActor @Test(arguments: [DebateEvent.publicForum, .lincolnDouglas])
func correctingTheSideKeepsEachTeamsPrep(event: DebateEvent) {
    let time = Time()
    let flow = makeFlow(event, ourTeam: .first)
    let clock = ClockController(flow: flow, now: { time.now })
    clock.toggleOurPrep()
    time.now += 60
    #expect(flow.changeSetup(format: flow.round.format, ourTeam: .second, sideName: "Con"))
    #expect(clock.isOurPrepRunning)
    clock.toggleOurPrep()
    let full = Double(flow.round.format.prepSeconds)
    #expect(clock.ourPrepRemaining == full - 60)
    #expect(clock.theirPrepRemaining == full)
}

@MainActor @Test func clockChangesAreSaved() async {
    actor Saved { var isRunning = false; func set(_ value: Bool) { isRunning = value } }
    let saved = Saved()
    let round = Round.new(format: .standard(.policy), ourTeam: .first, sideName: "Aff", now: .now)
    let autosaver = Autosaver(
        interval: .seconds(60), save: { await saved.set($0.clock.isSpeechRunning) }, onError: { _ in })
    let clock = ClockController(flow: FlowController(round: round, autosaver: autosaver))
    clock.toggleSpeech()
    await autosaver.flush()
    #expect(await saved.isRunning)
}

@MainActor @Test func marksAppearWhenTimeRunsOut() {
    let time = Time()
    let flow = makeFlow()
    flow.typed("C1")
    let id = flow.sheet.arguments[0].id
    let clock = ClockController(flow: flow, now: { time.now })
    clock.finishSpeech()
    while flow.round.clock.currentSpeech?.id != "NC" { clock.finishSpeech() }
    clock.toggleSpeech()
    #expect(clock.unanswered(in: flow.sheet).isEmpty)
    time.now += Double(flow.round.clock.currentSpeech!.seconds) + 1
    #expect(clock.unanswered(in: flow.sheet) == [id])
}

@MainActor @Test func marksAppearOnEarlyFinish() {
    let flow = makeFlow()
    flow.typed("C1")
    let id = flow.sheet.arguments[0].id
    let clock = ClockController(flow: flow)
    while flow.round.clock.currentSpeech?.id != "NC" { clock.finishSpeech() }
    #expect(clock.unanswered(in: flow.sheet).isEmpty)
    clock.finishSpeech()
    #expect(clock.unanswered(in: flow.sheet) == [id])
}

@Test(arguments: [(161.0, "2:41"), (160.2, "2:41"), (0, "0:00"), (-5, "-0:05"), (-0.4, "0:00"), (-65.9, "-1:05")])
func labels(seconds: TimeInterval, label: String) { #expect(ClockController.label(seconds) == label) }
