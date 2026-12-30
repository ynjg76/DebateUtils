import Foundation

public struct RestoreResult: Sendable {
    public let round: Round?
    /// Files that could not be read, kept under a new name.
    public let damagedFiles: [URL]
}

/// Keeps each round in its own file.
public actor RoundStore {
    private let directory: URL

    public init(directory: URL) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        self.directory = directory
    }

    /// Replaces the old file only once the new one is complete.
    public func save(_ round: Round) throws {
        let file = directory.appendingPathComponent("\(round.id.uuidString).json")
        try JSONEncoder().encode(round).write(to: file, options: .atomic)
    }

    /// Opens the most recently saved round, setting aside damaged files.
    public func restoreLatest() throws -> RestoreResult {
        var damaged: [URL] = []
        for file in try filesNewestFirst() {
            if let round = read(file) { return RestoreResult(round: round, damagedFiles: damaged) }
            let kept = file.appendingPathExtension("damaged")
            try? FileManager.default.removeItem(at: kept)
            try FileManager.default.moveItem(at: file, to: kept)
            damaged.append(kept)
        }
        return RestoreResult(round: nil, damagedFiles: damaged)
    }

    /// Saved rounds, newest first.
    public func recent(limit: Int = 20) -> [Round] {
        let files = (try? filesNewestFirst()) ?? []
        return Array(files.lazy.compactMap(read).prefix(limit))
    }

    private func read(_ file: URL) -> Round? {
        try? JSONDecoder().decode(Round.self, from: Data(contentsOf: file))
    }

    private func filesNewestFirst() throws -> [URL] {
        let key = URLResourceKey.contentModificationDateKey
        return try FileManager.default
            .contentsOfDirectory(at: directory, includingPropertiesForKeys: [key])
            .filter { $0.pathExtension == "json" }
            .map { ($0, try $0.resourceValues(forKeys: [key]).contentModificationDate ?? .distantPast) }
            .sorted { $0.1 > $1.1 }
            .map(\.0)
    }
}
