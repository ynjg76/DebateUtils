import EvidenceIndex
import Foundation
import Observation

/// The evidence folders the debater chose, kept in step with the index.
@MainActor @Observable
final class EvidenceLibrary {
    private static let foldersKey = "evidenceFolders"

    let index: EvidenceIndex
    private(set) var folders: [URL]
    private(set) var report: SyncReport?
    private(set) var isSyncing = false
    private(set) var errorMessage: String?
    /// Changes whenever new results may be available.
    private(set) var revision = 0

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private var watcher: FolderWatcher?
    @ObservationIgnored private var needsAnotherSync = false

    init(index: EvidenceIndex, defaults: UserDefaults = .standard) {
        self.index = index
        self.defaults = defaults
        folders = (defaults.stringArray(forKey: Self.foldersKey) ?? []).map { URL(fileURLWithPath: $0) }
    }

    func add(_ new: [URL]) async {
        await choose(new.reduce(folders) { list, url in
            list.contains { $0.path == url.path } ? list : list + [url]
        })
    }

    func remove(_ folder: URL) async {
        await choose(folders.filter { $0.path != folder.path })
    }

    /// Indexes the folders now and whenever they change.
    func start() async {
        watcher = FolderWatcher(folders: folders) { [weak self] in
            Task { @MainActor in await self?.sync() }
        }
        await sync()
    }

    func sync() async {
        guard !isSyncing else {
            needsAnotherSync = true
            return
        }
        isSyncing = true
        repeat {
            needsAnotherSync = false
            do {
                report = try await index.sync(folders: folders)
                errorMessage = nil
            } catch {
                errorMessage = "Your evidence could not be indexed: \(error.localizedDescription)"
            }
            revision += 1
        } while needsAnotherSync
        isSyncing = false
    }

    private func choose(_ new: [URL]) async {
        folders = new
        defaults.set(new.map(\.path), forKey: Self.foldersKey)
        await start()
    }
}
