import EvidenceIndex
import Foundation
import Observation

/// The app's shared state.
@MainActor @Observable
final class AppModel {
    let library: EvidenceLibrary
    let lookup: LookupModel
    var openCard: Card?
    /// Set when the usual storage folder cannot be used.
    private(set) var storageWarning: String?

    init() {
        let (directory, warning) = Self.storage()
        storageWarning = warning
        let index: EvidenceIndex
        do {
            index = try EvidenceIndex(databaseURL: directory.appendingPathComponent("Evidence.sqlite"))
        } catch {
            fatalError("The evidence index could not be created: \(error)")
        }
        library = EvidenceLibrary(index: index)
        lookup = LookupModel(index: index)
    }

    /// `-dataDirectory <path>` keeps test runs away from real rounds.
    private static func storage() -> (URL, warning: String?) {
        let usual = UserDefaults.standard.string(forKey: "dataDirectory").map { URL(fileURLWithPath: $0) }
            ?? URL.applicationSupportDirectory.appendingPathComponent("DebateUtils")
        do {
            try FileManager.default.createDirectory(at: usual, withIntermediateDirectories: true)
            return (usual, nil)
        } catch {
            let temporary = FileManager.default.temporaryDirectory.appendingPathComponent("DebateUtils")
            try? FileManager.default.createDirectory(at: temporary, withIntermediateDirectories: true)
            return (temporary, "Rounds will not be kept after you restart: \(error.localizedDescription)")
        }
    }
}
