import EvidenceIndex
import Foundation
import RoundStore
import Testing

@testable import DebateUtils

@MainActor private func makeModel() async -> AppModel {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent("App-\(UUID().uuidString)")
    try! FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    let lookup = LookupModel(
        search: { _ in [SearchHit(id: "f#0", tag: "Tag", sections: [], fileName: "f", preview: "")] },
        card: { id in
            try await Task.sleep(for: .milliseconds(50))
            return Card(id: id, tag: "Tag", sections: [], filePath: "/f.docx", paragraphs: [])
        })
    let model = AppModel(directory: directory, lookup: lookup)
    await model.open(RoundSetup().makeRound())
    return model
}

@MainActor private func openLookup(_ model: AppModel) async {
    model.openLookup()
    await model.lookup.refresh()
}

/// Longer than the made-up search takes to return a card.
private func waitForCard() async { try? await Task.sleep(for: .milliseconds(250)) }

@MainActor @Test func reopeningTheCurrentRoundKeepsIt() async {
    let model = await makeModel()
    let id = model.flow!.round.id
    model.flow!.enter("C1", .newBelow)
    model.flow!.typed("C2")
    await model.reopen(id)
    #expect(model.flow!.outline == ["0:C1", "0:C2"])
}

@MainActor @Test func reopensAnEarlierRoundWithItsLatestChanges() async {
    let model = await makeModel()
    let first = model.flow!.round.id
    model.flow!.typed("C1")
    await model.open(RoundSetup().makeRound())
    #expect(model.recentRounds.map(\.id) == [first])
    await model.reopen(first)
    #expect(model.flow!.round.id == first)
    #expect(model.flow!.outline == ["0:C1"])
}

@MainActor @Test func pressingReturnTwicePlacesOneCard() async {
    let model = await makeModel()
    model.flow!.typed("A")
    await openLookup(model)
    model.placeSelected()
    model.placeSelected()
    await waitForCard()
    model.placeSelected()
    await waitForCard()
    #expect(model.flow!.outline == ["0:A", "1:Tag"])
}

@MainActor @Test func closingLookupCancelsPlacing() async {
    let model = await makeModel()
    model.flow!.typed("A")
    await openLookup(model)
    model.placeSelected()
    model.closeLookup()
    await waitForCard()
    #expect(model.flow!.outline == ["0:A"])
}

@MainActor @Test func aCardAnswersTheArgumentItWasChosenFor() async {
    let model = await makeModel()
    model.flow!.enter("A", .newBelow)
    model.flow!.typed("B")
    let ids = model.flow!.sheet.arguments.map(\.id)
    model.flow!.select(ids[0])
    await openLookup(model)
    model.placeSelected()
    model.flow!.select(ids[1])
    await waitForCard()
    #expect(model.flow!.sheet.arguments.first { $0.text == "Tag" }?.parent == ids[0])
}
