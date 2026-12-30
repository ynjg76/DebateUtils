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
        let chosen = hits.indices.contains(selection) ? hits[selection] : nil
        switch result {
        case .success(let found):
            hits = found
            errorMessage = nil
        case .failure(let error):
            hits = []
            errorMessage = "Search failed: \(error.localizedDescription)"
        }
        if asked == shownQuery {
            // Newly read files can move the chosen card up or down the list.
            let moved = chosen.flatMap { card in hits.firstIndex { $0.showsSameCard(as: card) } }
            selection = moved ?? min(selection, max(0, hits.count - 1))
        } else {
            selection = 0
        }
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
        do {
            guard hits.indices.contains(selection) else { return nil }
            let hit = hits[selection]
            guard let found = try await card(hit.id) else { return nil }
            if hit.shows(found) { return found }
            // The file changed after these results appeared, so find the card again.
            await refresh()
            guard hits.indices.contains(selection), hits[selection].showsSameCard(as: hit) else { return nil }
            return try await card(hits[selection].id)
        } catch {
            errorMessage = "This card could not be opened: \(error.localizedDescription)"
            return nil
        }
    }
}

extension SearchHit {
    /// Compares what the debater sees. Ids are positions, which edits can shift.
    fileprivate func showsSameCard(as other: SearchHit) -> Bool {
        (tag, sections, fileName, preview) == (other.tag, other.sections, other.fileName, other.preview)
    }

    fileprivate func shows(_ card: Card) -> Bool {
        tag == card.tag && card.plainText.unicodeScalars.starts(with: preview.unicodeScalars)
    }
}
