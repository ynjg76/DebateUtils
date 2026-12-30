import EvidenceIndex
import Foundation
import Testing

private func makeIndex() throws -> EvidenceIndex {
    try EvidenceIndex(databaseURL: temporaryFolder().appendingPathComponent("index.sqlite"))
}

private func card(_ tag: String, _ body: String = "Some text.") -> String {
    paragraph(tag, style: "H4") + paragraph(body)
}

private let war = "Economic decline causes war"

/// Three files, one of them about economic decline.
private func library() throws -> URL {
    let folder = try temporaryFolder()
    try makeDocx(body: card(war), named: "Economy", in: folder)
    try makeDocx(body: card("Grid attacks cause blackouts"), named: "Cyber", in: folder)
    let nested = folder.appendingPathComponent("Nested")
    try FileManager.default.createDirectory(at: nested, withIntermediateDirectories: true)
    try makeDocx(body: card("Warming is reversible"), named: "Climate", in: nested)
    return folder
}

@Test func tagBeatsSectionBeatsFileBeatsBody() async throws {
    let folder = try temporaryFolder()
    try makeDocx(body: card("A claim", "about tariffs here"), named: "in-body", in: folder)
    try makeDocx(body: card("A claim", "about nothing here"), named: "tariffs", in: folder)
    try makeDocx(
        body: paragraph("tariffs", style: "H3") + card("A claim", "about nothing here"),
        named: "in-section", in: folder)
    try makeDocx(body: card("Bad tariffs", "about nothing here"), named: "in-tag", in: folder)
    let index = try makeIndex()
    _ = try await index.sync(folders: [folder])
    let hits = try await index.search("tariffs")
    #expect(hits.map(\.fileName) == ["in-tag", "in-section", "tariffs", "in-body"])
}

/// Searches from the flow have several words, and real cards are long.
@Test func longCardWithMatchingTagBeatsShortOneWithMatchingSection() async throws {
    let folder = try temporaryFolder()
    let section = paragraph("Decline Causes War", style: "H3")
    try makeDocx(
        body: section + card("Economic decline causes war", words(900)) + paragraph("Extinction", style: "H4")
            + card("Short claim", "Brief."),
        named: "Economy", in: folder)
    try makeDocx(body: card("Unrelated", words(40)), named: "Other", in: folder)
    let index = try makeIndex()
    _ = try await index.sync(folders: [folder])
    for query in ["C1 Econ: decline causes war", "econ decline war"] {
        #expect(try await index.search(query).first?.tag == "Economic decline causes war", "\(query)")
    }
}

@Test func matchesPartialWords() async throws {
    let index = try makeIndex()
    _ = try await index.sync(folders: [library()])
    // "economi" is on the way to "economic", and must not lose the result.
    for query in ["decl", "e", "economi", "decline econo", "DECLINING"] {
        #expect(try await index.search(query).first?.tag == war, "\(query)")
    }
}

@Test func shorthandNeverFails() async throws {
    let index = try makeIndex()
    _ = try await index.sync(folders: [library()])
    for query in ["C1: econ decline -> war!", "\"", "NOT", "a* OR (", "   ", "é"] {
        _ = try await index.search(query)
    }
    #expect(try await index.search("   ").isEmpty)
    #expect(try await index.search("C1: econ decline -> war!").first?.tag == war)
}

@Test func returnsTheWholeCard() async throws {
    let index = try makeIndex()
    _ = try await index.sync(folders: [library()])
    let hit = try #require(await index.search("decline").first)
    let card = try #require(await index.card(id: hit.id))
    #expect(card.tag == war)
    #expect(card.plainText == "Some text.")
    #expect(hit.preview == "Some text.")
    #expect(try await index.card(id: "missing") == nil)
}

@Test func secondSyncSkipsUnchanged() async throws {
    let folder = try library()
    let index = try makeIndex()
    #expect(try await index.sync(folders: [folder]).indexed == 3)
    #expect(try await index.sync(folders: [folder])
        == SyncReport(indexed: 0, unchanged: 3, removed: 0, failures: []))
}

@Test func editedAndDeletedFiles() async throws {
    let folder = try library()
    let index = try makeIndex()
    _ = try await index.sync(folders: [folder])
    try makeDocx(body: card("Growth prevents conflict everywhere"), named: "Economy", in: folder)
    try FileManager.default.removeItem(at: folder.appendingPathComponent("Cyber.docx"))
    let report = try await index.sync(folders: [folder])
    #expect(report == SyncReport(indexed: 1, unchanged: 1, removed: 1, failures: []))
    #expect(try await index.search("growth").count == 1)
    #expect(try await index.search("decline").isEmpty)
    #expect(try await index.search("blackouts").isEmpty)
}

@Test func deselectedFolderIsRemoved() async throws {
    let index = try makeIndex()
    _ = try await index.sync(folders: [library()])
    #expect(try await index.sync(folders: []).removed == 3)
    #expect(try await index.search("decline").isEmpty)
}

@Test func missingFolderKeepsCards() async throws {
    let folder = try library()
    let index = try makeIndex()
    _ = try await index.sync(folders: [folder])
    try FileManager.default.moveItem(at: folder, to: folder.appendingPathExtension("moved"))
    let report = try await index.sync(folders: [folder])
    #expect(report.removed == 0)
    #expect(report.failures.count == 1)
    #expect(try await index.search("decline").count == 1)
}

@Test func unreadableSubfolderKeepsCards() async throws {
    let folder = try library()
    let index = try makeIndex()
    _ = try await index.sync(folders: [folder])
    let nested = folder.appendingPathComponent("Nested").path
    try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: nested)
    let report = try await index.sync(folders: [folder])
    try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: nested)
    #expect(report.removed == 0)
    #expect(report.failures.count == 1)
    #expect(try await index.search("warming").count == 1)
}

@Test func damagedFileIsReported() async throws {
    let folder = try library()
    try Data("not a zip".utf8).write(to: folder.appendingPathComponent("Broken.docx"))
    try Data("lock".utf8).write(to: folder.appendingPathComponent("~$Economy.docx"))
    let report = try await makeIndex().sync(folders: [folder])
    #expect(report.indexed == 3)
    #expect(report.failures.map { ($0.path as NSString).lastPathComponent } == ["Broken.docx"])
}

@Test func indexSurvivesReopeningAndCorruption() async throws {
    let url = try temporaryFolder().appendingPathComponent("index.sqlite")
    let folder = try library()
    _ = try await EvidenceIndex(databaseURL: url).sync(folders: [folder])
    #expect(try await EvidenceIndex(databaseURL: url).search("decline").count == 1)
    for suffix in ["-wal", "-shm"] { try? FileManager.default.removeItem(atPath: url.path + suffix) }
    try Data(repeating: 7, count: 8192).write(to: url)
    let rebuilt = try EvidenceIndex(databaseURL: url)
    #expect(try await rebuilt.sync(folders: [folder]).indexed == 3)
}

@Test func repairsDamageAnywhereInTheIndex() async throws {
    let directory = try temporaryFolder()
    let (folder, original) = (try library(), directory.appendingPathComponent("original.sqlite"))
    _ = try await EvidenceIndex(databaseURL: original).sync(folders: [folder])
    let (healthy, pageSize) = (try Data(contentsOf: original), 4096)
    #expect(healthy.count > 4 * pageSize)
    for page in 1..<(healthy.count / pageSize) {
        let url = directory.appendingPathComponent("page-\(page).sqlite")
        var damaged = healthy
        damaged.replaceSubrange(page * pageSize..<(page + 1) * pageSize, with: Data(repeating: 0xFF, count: pageSize))
        try damaged.write(to: url)
        let index = try EvidenceIndex(databaseURL: url)
        let hits = try? await { _ = try await index.sync(folders: [folder]); return try await index.search("decline") }()
        #expect(hits?.count == 1, "page \(page)")
    }
}

@Test func watcherNoticesNewFiles() async throws {
    let folder = try temporaryFolder()
    let (changes, continuation) = AsyncStream.makeStream(of: Void.self)
    let watcher = FolderWatcher(folders: [folder]) { continuation.yield() }
    try makeDocx(body: card("New"), named: "New", in: folder)
    let noticed = await withTaskGroup(of: Bool.self) { group in
        group.addTask { for await _ in changes { return true }; return false }
        group.addTask { try? await Task.sleep(for: .seconds(8)); return false }
        defer { group.cancelAll() }
        return await group.next() ?? false
    }
    #expect(noticed)
    withExtendedLifetime(watcher) {}
}
