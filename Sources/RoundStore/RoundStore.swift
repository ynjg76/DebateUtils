import DebateFormats
import Foundation

public struct RestoreResult: Sendable {
    public let round: Round?
    /// Files that could not be read, kept under a new name.
    public let damagedFiles: [URL]
}

/// Enough to list a saved round without keeping a copy that goes out of date.
public struct RoundSummary: Identifiable, Sendable {
    public let id: UUID
    public let createdAt: Date
    public let event: DebateEvent
    public let sideName: String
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
        try JSONEncoder().encode(round).write(to: file(for: round.id), options: .atomic)
    }

    public func load(_ id: UUID) throws -> Round {
        try JSONDecoder().decode(Round.self, from: Data(contentsOf: file(for: id)))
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
    public func recent(limit: Int = 20) -> [RoundSummary] {
        let files = (try? filesNewestFirst()) ?? []
        return files.lazy.compactMap(read).prefix(limit).map {
            RoundSummary(id: $0.id, createdAt: $0.createdAt, event: $0.format.event, sideName: $0.sideName)
        }
    }

    private func file(for id: UUID) -> URL {
        directory.appendingPathComponent("\(id.uuidString).json")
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
