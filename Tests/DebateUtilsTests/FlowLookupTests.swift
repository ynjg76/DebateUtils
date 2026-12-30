import DebateFormats
import EvidenceIndex
import Foundation
import RoundStore
import Testing

@testable import DebateUtils

private func card(tag: String, body: String = "Body text", id: String = "card-1") -> Card {
    Card(
        id: id, tag: tag, sections: ["Econ"], filePath: "/tmp/Econ.docx",
        paragraphs: [[CardRun(text: body, bold: false, underline: false, highlight: nil, pointSize: nil)]])
}

@MainActor @Test func placesTagAsLinkedAnswer() {
    let flow = makeFlow()
    flow.typed("Decline causes war")
    #expect(flow.lookupQuery == "Decline causes war")
    #expect(flow.place(card(tag: "No war")))
    #expect(flow.outline == ["0:Decline causes war", "1:No war"])
    #expect(flow.selected?.cardID == "card-1")
    #expect(flow.selected?.parent == flow.sheet.arguments[0].id)
}

@MainActor @Test func fillsEmptyAnswer() {
    let flow = makeFlow()
    flow.enter("C1", .answer)
    #expect(flow.lookupQuery == "C1")
    #expect(flow.place(card(tag: "No war")))
    #expect(flow.outline == ["0:C1", "1:No war"])
}

@MainActor @Test func untaggedCardUsesFirstWords() {
    let flow = makeFlow()
    flow.typed("C1")
    let words = (1...20).map { "w\($0)" }
    #expect(flow.place(card(tag: "", body: words.joined(separator: " "))))
    #expect(flow.selected?.text == words.prefix(12).joined(separator: " "))
}

@MainActor @Test func lastColumnDoesNothing() {
    let flow = makeFlow()
    for text in ["a", "b", "c", "d"] { flow.enter(text, .answer) }
    flow.typed("e")
    let before = flow.round
    #expect(!flow.place(card(tag: "No war")))
    #expect(flow.round == before)
}

@MainActor @Test func linkedCardSurvivesFileDeletion() {
    let flow = makeFlow()
    flow.typed("C1")
    let original = card(tag: "No war")
    #expect(flow.place(original))
    #expect(flow.selectedCard == original)
    flow.perform(.back)
    #expect(flow.selectedCard == nil)
}

@MainActor @Test func placingIsOneUndoStep() {
    let flow = makeFlow()
    flow.typed("C1")
    #expect(flow.place(card(tag: "No war")))
    flow.perform(.undo)
    #expect(flow.outline == ["0:C1"])
    flow.perform(.redo)
    #expect(flow.outline == ["0:C1", "1:No war"])
    #expect(flow.round.cards["card-1"] != nil)
}
