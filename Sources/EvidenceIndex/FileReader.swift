import Foundation

/// One file's cards, ready to store.
struct FileCards: Sendable {
    struct Row: Sendable {
        let id, tag, fileName, body: String
        let sections: [String]
        let content: Data
    }

    let file: EvidenceFile
    let rows: [Row]
}

/// Reads many Word files at once.
enum FileReader {
    struct Result: Sendable {
        let cards: FileCards?
        let failure: FileFailure?
    }

    static func read(_ files: [EvidenceFile]) async -> [Result] {
        let workers = max(2, ProcessInfo.processInfo.activeProcessorCount - 2)
        return await withTaskGroup(of: Result.self) { group in
            var waiting = files.makeIterator()
            for _ in 0..<workers {
                if let file = waiting.next() { group.addTask { read(file) } }
            }
            var results: [Result] = []
            for await result in group {
                results.append(result)
                if let file = waiting.next() { group.addTask { read(file) } }
            }
            return results
        }
    }

    private static func read(_ file: EvidenceFile) -> Result {
        autoreleasepool {
            do {
                let encoder = JSONEncoder()
                let rows = try DocxReader.cards(in: file.url).map { card in
                    FileCards.Row(
                        id: card.id, tag: card.tag, fileName: card.fileName, body: card.plainText,
                        sections: card.sections, content: try encoder.encode(card))
                }
                return Result(cards: FileCards(file: file, rows: rows), failure: nil)
            } catch {
                return Result(cards: nil, failure: FileFailure(path: file.url.path, reason: reason(error)))
            }
        }
    }

    private static func reason(_ error: Error) -> String {
        switch error as? DocxError {
        case .notAWordFile: "This is not a Word file."
        case .damaged: "This file is damaged. Try opening and saving it in Word."
        case .tooLarge: "This file is too large to read."
        case nil: error.localizedDescription
        }
    }
}
