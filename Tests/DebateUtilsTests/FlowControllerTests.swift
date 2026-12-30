import DebateFormats
import EvidenceIndex
import Foundation
import RoundStore
import Testing

@testable import DebateUtils

@MainActor func makeFlow(_ event: DebateEvent = .lincolnDouglas, ourTeam: Team = .first) -> FlowController {
    let round = Round.new(format: .standard(event), ourTeam: ourTeam, sideName: "Aff", now: .now)
    let autosaver = Autosaver(interval: .seconds(60), save: { _ in }, onError: { _ in })
    return FlowController(round: round, autosaver: autosaver)
}

extension FlowController {
    /// Text of each argument with its column, in order.
    var outline: [String] { sheet.arguments.map { "\($0.column):\($0.text)" } }

    func enter(_ text: String, _ command: FlowCommand) {
        typed(text)
        perform(command)
    }
}

@MainActor @Test func emptySheetIsReadyForTyping() {
    let flow = makeFlow()
    flow.typed("C1")
    #expect(flow.outline == ["0:C1"])
}

@MainActor @Test func returnAddsBelow() {
    let flow = makeFlow()
    flow.enter("C1", .newBelow)
    flow.typed("C2")
    #expect(flow.outline == ["0:C1", "0:C2"])
}

@MainActor @Test func returnOnEmptyArgumentDoesNothing() {
    let flow = makeFlow()
    flow.perform(.newBelow)
    flow.perform(.newBelow)
    #expect(flow.outline == ["0:"])
}

@MainActor @Test func tabCreatesAnswer() {
    let flow = makeFlow()
    flow.enter("C1", .answer)
    flow.typed("No link")
    #expect(flow.outline == ["0:C1", "1:No link"])
    #expect(flow.sheet.arguments[1].parent == flow.sheet.arguments[0].id)
}

@MainActor @Test func tabOnEmptyAnswerMovesFurtherRight() {
    let flow = makeFlow()
    flow.enter("C1", .answer)
    flow.perform(.answer)
    flow.typed("Extend")
    #expect(flow.outline == ["0:C1", "2:Extend"])
    #expect(flow.sheet.arguments[1].parent == flow.sheet.arguments[0].id)
}

@MainActor @Test func tabOnEmptyFirstArgumentStartsInALaterColumn() {
    let flow = makeFlow()
    flow.perform(.answer)
    flow.typed("New in NC")
    #expect(flow.outline == ["1:New in NC"])
}

@MainActor @Test func tabStopsAtTheLastColumn() {
    let flow = makeFlow()
    for text in ["a", "b", "c", "d", "e"] { flow.enter(text, .answer) }
    #expect(flow.outline.last == "4:e")
    #expect(flow.outline.count == 5)
}

@MainActor @Test func shiftTabReturnsToTheArgument() {
    let flow = makeFlow()
    flow.enter("C1", .answer)
    flow.perform(.back)
    #expect(flow.selection == flow.sheet.arguments[0].id)
    #expect(flow.outline == ["0:C1"])
}

@MainActor @Test func leavingAnEmptyArgumentRemovesIt() {
    let flow = makeFlow()
    flow.enter("C1", .newBelow)
    flow.select(flow.sheet.arguments[0].id)
    #expect(flow.outline == ["0:C1"])
}

@MainActor @Test func emptiedArgumentWithAnswersIsKept() {
    let flow = makeFlow()
    flow.enter("C1", .answer)
    flow.enter("A1", .back)
    flow.typed("")
    flow.select(flow.sheet.arguments[1].id)
    #expect(flow.outline == ["0:", "1:A1"])
}

@MainActor @Test func typingIsOneUndoStep() {
    let flow = makeFlow()
    flow.enter("C1", .newBelow)
    for text in ["C", "C2", "C2 warming"] { flow.typed(text) }
    flow.endEditing()
    flow.perform(.undo)
    #expect(flow.outline == ["0:C1"])
    flow.perform(.redo)
    #expect(flow.outline == ["0:C1", "0:C2 warming"])
}

@MainActor @Test func undoRestoresDeletedAnswers() {
    let flow = makeFlow()
    flow.enter("C1", .answer)
    flow.enter("A1", .back)
    flow.perform(.delete)
    #expect(!flow.outline.contains("0:C1"))
    flow.perform(.undo)
    #expect(flow.outline == ["0:C1", "1:A1"])
}

@MainActor @Test func undoShowsTheSheetThatChanged() {
    let flow = makeFlow()
    flow.typed("On case")
    flow.selectSheet(1)
    flow.perform(.undo)
    #expect(flow.sheetIndex == 0)
}

@MainActor @Test func undoLeavesTheClockAlone() {
    let flow = makeFlow()
    flow.typed("C1")
    let running = flow.round.clock.togglingSpeech(at: .now)
    flow.setClock(running)
    flow.perform(.undo)
    #expect(flow.round.clock == running)
}

@MainActor @Test func deleteSelectsNeighbor() {
    let flow = makeFlow()
    flow.enter("C1", .newBelow)
    flow.enter("C2", .newBelow)
    flow.typed("C3")
    flow.select(flow.sheet.arguments[1].id)
    flow.perform(.delete)
    #expect(flow.outline == ["0:C1", "0:C3"])
    #expect(flow.selection == flow.sheet.arguments[0].id)
}

@MainActor @Test func arrowsFollowTheFlow() {
    let flow = makeFlow()
    flow.enter("C1", .answer)
    flow.enter("A1", .back)
    flow.enter("C1", .newBelow)
    flow.typed("C2")
    let ids = Dictionary(uniqueKeysWithValues: flow.sheet.arguments.map { ($0.text, $0.id) })
    flow.perform(.up)
    #expect(flow.selection == ids["C1"])
    flow.perform(.right)
    #expect(flow.selection == ids["A1"])
    flow.perform(.left)
    #expect(flow.selection == ids["C1"])
    flow.perform(.down)
    #expect(flow.selection == ids["C2"])
    flow.perform(.down)
    #expect(flow.selection == ids["C2"])
}

@MainActor @Test func addSheetUsesExtraTemplate() {
    let policy = makeFlow(.policy)
    policy.addSheet(named: "Politics DA")
    #expect(policy.sheet.name == "Politics DA")
    #expect(policy.sheet.columns.first?.title == "1NC")
    let publicForum = makeFlow(.publicForum)
    publicForum.addSheet(named: "Extra")
    #expect(publicForum.round.sheets.count == 2)
}

@MainActor @Test func dismissingTogglesTheMark() {
    let flow = makeFlow()
    flow.typed("C1")
    flow.perform(.dismissMark)
    #expect(flow.sheet.arguments[0].isDismissed)
    flow.perform(.dismissMark)
    #expect(!flow.sheet.arguments[0].isDismissed)
}

@MainActor @Test func everyKeystrokeReachesTheAutosaver() async {
    actor Saved { var text: String?; func set(_ value: String?) { text = value } }
    let saved = Saved()
    let round = Round.new(format: .standard(.policy), ourTeam: .first, sideName: "Aff", now: .now)
    let autosaver = Autosaver(
        interval: .seconds(60), save: { await saved.set($0.sheets[0].arguments.first?.text) }, onError: { _ in })
    let flow = FlowController(round: round, autosaver: autosaver)
    flow.typed("unfinish")
    await autosaver.flush()
    #expect(await saved.text == "unfinish")
}

@MainActor @Test func reopeningDropsLeftoverEmptyArguments() {
    let flow = makeFlow()
    flow.enter("C1", .newBelow)
    #expect(flow.outline == ["0:C1", "0:"])
    let reopened = FlowController(
        round: flow.round, autosaver: Autosaver(save: { _ in }, onError: { _ in }))
    #expect(reopened.outline == ["0:C1"])
    #expect(reopened.selected?.text == "C1")
}

@MainActor @Test func backspaceOnlyRemovesArgumentsWithNothingInThem() {
    let flow = makeFlow()
    flow.enter("C1", .newBelow)
    flow.deleteEmpty()
    #expect(flow.outline == ["0:C1"])
    flow.deleteEmpty()
    #expect(flow.outline == ["0:C1"])
}
