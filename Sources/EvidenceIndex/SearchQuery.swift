/// Turns what a debater types into full-text searches that cannot fail.
enum SearchQuery {
    private static let shortestStem = 4
    private static let longestTrim = 4

    /// Searches to try in order, from strictest to loosest.
    static func attempts(for text: String) -> [String] {
        let words = text.lowercased()
            .split { !$0.isLetter && !$0.isNumber }
            .map(String.init)
        guard let last = words.last else { return [] }
        let all = [allOf(words)] + trimmed(last).map { allOf(words.dropLast() + [$0]) }
        return words.count > 1 ? all + [words.map(prefix).joined(separator: " OR ")] : all
    }

    /// The index stores word stems, so "economi" would miss "econom". A word
    /// still being typed is retried with its ending removed.
    private static func trimmed(_ word: String) -> [String] {
        (1...longestTrim)
            .filter { word.count - $0 >= shortestStem }
            .map { String(word.dropLast($0)) }
    }

    private static func allOf(_ words: [String]) -> String {
        words.map(prefix).joined(separator: " ")
    }

    private static func prefix(_ word: String) -> String { "\"\(word)\"*" }
}
