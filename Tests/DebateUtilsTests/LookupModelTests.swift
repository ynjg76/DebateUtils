import EvidenceIndex
import Foundation
import Testing

@testable import DebateUtils

private func hit(_ id: String) -> SearchHit {
    SearchHit(id: id, tag: id, sections: [], fileName: "File", preview: "")
}

/// Cards identified by position, as in a real file.
private actor Source {
    private var tags: [String]
    init(_ tags: [String]) { self.tags = tags }
    func set(_ new: [String]) { tags = new }
    var hits: [SearchHit] {
        tags.enumerated().map {
            SearchHit(id: "f#\($0.offset)", tag: $0.element, sections: [], fileName: "f", preview: "")
        }
    }
    func card(_ id: String) -> Card? {
        hits.first { $0.id == id }.map {
            Card(id: id, tag: $0.tag, sections: [], filePath: "/f.docx", paragraphs: [])
        }
    }
}

@MainActor private func model(_ search: @escaping @Sendable (String) async throws -> [SearchHit]) -> LookupModel {
    LookupModel(search: search, card: { _ in nil })
}

@MainActor @Test func selectionStaysInRange() async {
    let lookup = model { _ in [hit("a"), hit("b"), hit("c")] }
    lookup.query = "x"
    await lookup.refresh()
    lookup.moveSelection(by: -1)
    #expect(lookup.selection == 0)
    lookup.moveSelection(by: 10)
    #expect(lookup.selection == 2)
}

@MainActor @Test func newlyIndexedCardsDoNotMoveTheSelection() async {
    let source = Source(["a", "b", "c"])
    let lookup = model { _ in await source.hits }
    lookup.query = "war"
    await lookup.refresh()
    lookup.moveSelection(by: 1)
    await source.set(["new", "a", "b", "c"])
    await lookup.refresh()
    #expect(lookup.hits[lookup.selection].tag == "b")
}

/// Card ids are positions in a file, so editing the file can give one card's
/// id to another before the results refresh.
@MainActor @Test func neverReturnsACardOtherThanTheOneShown() async {
    let source = Source(["a", "b"])
    let lookup = LookupModel(search: { _ in await source.hits }, card: { await source.card($0) })
    lookup.query = "war"
    await lookup.refresh()
    lookup.moveSelection(by: 1)
    await source.set(["new", "a", "b"])
    #expect(await lookup.selectedCard()?.tag == "b")
}

@MainActor @Test func newQueryResetsSelection() async {
    let lookup = model { _ in [hit("a"), hit("b")] }
    lookup.query = "x"
    await lookup.refresh()
    lookup.moveSelection(by: 1)
    await lookup.refresh()
    #expect(lookup.selection == 1)
    lookup.query = "y"
    await lookup.refresh()
    #expect(lookup.selection == 0)
}

@MainActor @Test func staleResultsAreDropped() async {
    let lookup = model { query in
        if query == "slow" { try await Task.sleep(for: .milliseconds(200)) }
        return [hit(query)]
    }
    lookup.query = "slow"
    let slow = Task { await lookup.refresh() }
    try? await Task.sleep(for: .milliseconds(30))
    lookup.query = "fast"
    await lookup.refresh()
    await slow.value
    #expect(lookup.hits.map(\.id) == ["fast"])
}

@MainActor @Test func searchErrorsAreShown() async {
    let lookup = model { _ in throw CocoaError(.fileReadCorruptFile) }
    lookup.query = "x"
    await lookup.refresh()
    #expect(lookup.hits.isEmpty)
    #expect(lookup.errorMessage != nil)
}
