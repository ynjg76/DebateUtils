import Foundation

public struct SearchHit: Hashable, Identifiable, Sendable {
    public let id: String
    public let tag: String
    public let sections: [String]
    public let fileName: String
    /// The start of the card's text.
    public let preview: String

    public init(id: String, tag: String, sections: [String], fileName: String, preview: String) {
        self.id = id
        self.tag = tag
        self.sections = sections
        self.fileName = fileName
        self.preview = preview
    }
}

public struct FileFailure: Hashable, Sendable {
    public let path: String
    public let reason: String

    public init(path: String, reason: String) {
        self.path = path
        self.reason = reason
    }
}

/// Counts are in files, not cards.
public struct SyncReport: Equatable, Sendable {
    public let indexed: Int
    public let unchanged: Int
    public let removed: Int
    public let failures: [FileFailure]

    public init(indexed: Int, unchanged: Int, removed: Int, failures: [FileFailure]) {
        self.indexed = indexed
        self.unchanged = unchanged
        self.removed = removed
        self.failures = failures
    }
}

/// A searchable copy of the cards in the chosen folders. It never changes the
/// files themselves, and can always be rebuilt from them.
public actor EvidenceIndex {
    private static let schemaVersion = 1
    private let databaseURL: URL
    private var database: Database
    private var isChecked = false

    public init(databaseURL: URL) throws {
        self.databaseURL = databaseURL
        do {
            database = try Self.open(databaseURL)
        } catch {
            database = try Self.replacing(databaseURL)
        }
    }

    /// The index is only a cache, so one that cannot be read is replaced.
    private static func replacing(_ url: URL) throws -> Database {
        for suffix in ["", "-wal", "-shm", "-journal"] {
            try? FileManager.default.removeItem(atPath: url.path + suffix)
        }
        return try open(url)
    }

    private func rebuild() throws {
        database.close()
        database = try Self.replacing(databaseURL)
    }

    /// Damage can sit in a part of the file that only some searches reach.
    private func isDamaged() -> Bool {
        let report = try? database.query("PRAGMA quick_check(1)") { $0.text(0) }
        return report != ["ok"]
    }

    private static func open(_ url: URL) throws -> Database {
        let database = try Database(url: url)
        try database.execute("PRAGMA journal_mode = WAL; PRAGMA synchronous = NORMAL;")
        let version = try database.query("PRAGMA user_version") { $0.integer(0) }.first ?? 0
        guard version != schemaVersion else { return database }
        try database.execute(
            """
            DROP TABLE IF EXISTS files; DROP TABLE IF EXISTS cards; DROP TABLE IF EXISTS search;
            CREATE TABLE files (path TEXT PRIMARY KEY, size INTEGER, modified REAL);
            CREATE TABLE cards (number INTEGER PRIMARY KEY, id TEXT UNIQUE, path TEXT, sections TEXT, content BLOB);
            CREATE INDEX cards_by_path ON cards (path);
            CREATE VIRTUAL TABLE search USING fts5(
                tag, section, file, body, tokenize = 'porter unicode61', prefix = '2 3');
            PRAGMA user_version = \(schemaVersion);
            """)
        return database
    }

    // MARK: Searching

    public func search(_ text: String, limit: Int = 30) throws -> [SearchHit] {
        for attempt in SearchQuery.attempts(for: text) {
            let hits = try hits(matching: attempt, limit: limit)
            if !hits.isEmpty { return hits }
        }
        return []
    }

    private func hits(matching query: String, limit: Int) throws -> [SearchHit] {
        try database.query(
            """
            SELECT cards.id, search.tag, cards.sections, search.file, substr(search.body, 1, 200)
            FROM search JOIN cards ON cards.number = search.rowid
            WHERE search MATCH ? ORDER BY \(Self.rank), cards.number LIMIT ?
            """, [.text(query), .integer(Int64(limit))]
        ) { row in
            SearchHit(
                id: row.text(0), tag: row.text(1),
                sections: row.text(2).split(separator: "\n").map(String.init),
                fileName: row.text(3), preview: row.text(4))
        }
    }

    /// Tag, then section, then file name, then text. Each field is scored on its
    /// own, because one weighted score lets short cards beat long ones. The 100
    /// keeps a card's length from mattering outside the last score.
    private static let rank = """
        10 * bm25(search, 100, 0, 0, 0) + 5 * bm25(search, 0, 100, 0, 0)
        + 3 * bm25(search, 0, 0, 100, 0) + bm25(search, 1, 1, 1, 1)
        """

    public func card(id: String) throws -> Card? {
        try database.query("SELECT content FROM cards WHERE id = ?", [.text(id)]) {
            try JSONDecoder().decode(Card.self, from: $0.blob(0))
        }.first
    }

    // MARK: Updating

    /// Reads new and changed files, and forgets deleted ones.
    public func sync(folders: [URL]) async throws -> SyncReport {
        if !isChecked {
            isChecked = true
            if isDamaged() { try rebuild() }
        }
        do {
            return try await update(folders)
        } catch let error as DatabaseError where error.isCorruption {
            try rebuild()
            return try await update(folders)
        }
    }

    private func update(_ folders: [URL]) async throws -> SyncReport {
        let scan = EvidenceFolderScan(folders: folders)
        let known = try knownFiles()
        let changed = scan.files.filter { file in
            known[file.url.path].map { $0 != (file.size, file.modified) } ?? true
        }
        let present = Set(scan.files.map(\.url.path))
        let removed = known.keys.filter { !present.contains($0) && !scan.covers($0) }

        let results = await FileReader.read(changed)
        let readable = results.compactMap(\.cards)
        try database.transaction {
            for path in removed { try forget(path) }
            for file in readable { try store(file) }
        }
        return SyncReport(
            indexed: readable.count, unchanged: scan.files.count - changed.count, removed: removed.count,
            failures: scan.unreadable + results.compactMap(\.failure))
    }

    private func knownFiles() throws -> [String: (Int64, Double)] {
        let rows = try database.query("SELECT path, size, modified FROM files") {
            ($0.text(0), ($0.integer(1), $0.real(2)))
        }
        return Dictionary(uniqueKeysWithValues: rows)
    }

    private func forget(_ path: String) throws {
        try database.run(
            "DELETE FROM search WHERE rowid IN (SELECT number FROM cards WHERE path = ?)", [.text(path)])
        try database.run("DELETE FROM cards WHERE path = ?", [.text(path)])
        try database.run("DELETE FROM files WHERE path = ?", [.text(path)])
    }

    private func store(_ cards: FileCards) throws {
        let path = cards.file.url.path
        try forget(path)
        for card in cards.rows {
            try database.run(
                "INSERT INTO cards (id, path, sections, content) VALUES (?, ?, ?, ?)",
                [.text(card.id), .text(path), .text(card.sections.joined(separator: "\n")), .blob(card.content)])
            try database.run(
                "INSERT INTO search (rowid, tag, section, file, body) VALUES (?, ?, ?, ?, ?)",
                [
                    .integer(database.lastInsertedRow), .text(card.tag),
                    .text(card.sections.joined(separator: " ")), .text(card.fileName), .text(card.body),
                ])
        }
        try database.run(
            "INSERT INTO files (path, size, modified) VALUES (?, ?, ?)",
            [.text(path), .integer(cards.file.size), .real(cards.file.modified)])
    }
}
