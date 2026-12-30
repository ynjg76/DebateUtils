import EvidenceIndex
import Foundation
import Testing

@testable import DebateUtils

private func hit(_ id: String) -> SearchHit {
    SearchHit(id: id, tag: id, sections: [], fileName: "File", preview: "")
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
