import EvidenceIndex
import Foundation
import Testing

@testable import DebateUtils

@MainActor @Test func foldersAreRememberedWithoutRepeats() async throws {
    let base = FileManager.default.temporaryDirectory.appendingPathComponent("Library-\(UUID().uuidString)")
    let folder = base.appendingPathComponent("Evidence")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let suite = "DebateUtilsTests-\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    let index = try EvidenceIndex(databaseURL: base.appendingPathComponent("index.sqlite"))

    let library = EvidenceLibrary(index: index, defaults: defaults)
    await library.add([folder, folder])
    #expect(library.folders.map(\.path) == [folder.path])
    #expect(library.report == SyncReport(indexed: 0, unchanged: 0, removed: 0, failures: []))
    #expect(EvidenceLibrary(index: index, defaults: defaults).folders.map(\.path) == [folder.path])
    await library.remove(folder)
    #expect(EvidenceLibrary(index: index, defaults: defaults).folders.isEmpty)
}
