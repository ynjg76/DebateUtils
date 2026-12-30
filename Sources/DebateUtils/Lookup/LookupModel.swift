import EvidenceIndex
import Observation

/// What the lookup panel is searching for and showing.
@MainActor @Observable
final class LookupModel {
    var query = ""
    private(set) var hits: [SearchHit] = []
    private(set) var selection = 0
    private(set) var errorMessage: String?
    private var shownQuery = ""

    @ObservationIgnored private let search: @Sendable (String) async throws -> [SearchHit]
    @ObservationIgnored private let card: @Sendable (String) async throws -> Card?

    convenience init(index: EvidenceIndex) {
        self.init(search: { try await index.search($0) }, card: { try await index.card(id: $0) })
    }

    init(
        search: @escaping @Sendable (String) async throws -> [SearchHit],
        card: @escaping @Sendable (String) async throws -> Card?
    ) {
        self.search = search
        self.card = card
    }

    func refresh() async {
        let asked = query
        let result: Result<[SearchHit], Error>
        do { result = .success(try await search(asked)) } catch { result = .failure(error) }
        // A newer search has started, so these results are out of date.
        guard asked == query else { return }
        switch result {
        case .success(let found):
            hits = found
            errorMessage = nil
        case .failure(let error):
            hits = []
            errorMessage = "Search failed: \(error.localizedDescription)"
        }
        selection = asked == shownQuery ? min(selection, max(0, hits.count - 1)) : 0
        shownQuery = asked
    }

    func moveSelection(by offset: Int) {
        selection = max(0, min(hits.count - 1, selection + offset))
    }

    func select(_ index: Int) {
        guard hits.indices.contains(index) else { return }
        selection = index
    }

    func selectedCard() async -> Card? {
        // Typing and pressing Return at once must not pick an old result.
        if query != shownQuery { await refresh() }
        guard hits.indices.contains(selection) else { return nil }
        do {
            return try await card(hits[selection].id)
        } catch {
            errorMessage = "This card could not be opened: \(error.localizedDescription)"
            return nil
        }
    }
}
