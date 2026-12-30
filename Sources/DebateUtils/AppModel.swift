import EvidenceIndex
import Foundation
import Observation
import RoundStore

/// The app's shared state.
@MainActor @Observable
final class AppModel {
    enum Setup: String, Identifiable {
        case new, editing
        var id: String { rawValue }
    }

    let library: EvidenceLibrary
    let lookup: LookupModel
    let formats: FormatStore
    private(set) var flow: FlowController?
    private(set) var clock: ClockController?
    private(set) var isReady = false
    private(set) var recentRounds: [Round] = []

    var setup: Setup?
    var openCard: Card?
    var isNamingSheet = false
    private(set) var isLookupOpen = false
    private(set) var lookupFocus = 0
    private(set) var flowFocus = 0
    private(set) var lookupNotice: String?

    /// Set when the usual storage folder cannot be used.
    private let storageWarning: String?
    private var damagedWarning: String?
    private var saveWarning: String?
    var warnings: [String] { [storageWarning, damagedWarning, saveWarning].compactMap { $0 } }

    @ObservationIgnored private let store: RoundStore
    @ObservationIgnored private var autosaver: Autosaver?

    init() {
        let (directory, warning) = Self.storage()
        storageWarning = warning
        formats = FormatStore(directory: directory)
        let index: EvidenceIndex
        do {
            index = try EvidenceIndex(databaseURL: directory.appendingPathComponent("Evidence.sqlite"))
            store = try RoundStore(directory: directory.appendingPathComponent("Rounds"))
        } catch {
            fatalError("DebateUtils could not create its files: \(error)")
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

    // MARK: Rounds

    func start() async {
        guard !isReady else { return }
        do {
            let restored = try await store.restoreLatest()
            if let round = restored.round { await open(round) }
            if let file = restored.damagedFiles.first {
                damagedWarning = "The last round could not be read, so an earlier one is open. "
                    + "The damaged file was kept as \(file.lastPathComponent)."
            }
        } catch {
            damagedWarning = "Saved rounds could not be read: \(error.localizedDescription)"
        }
        isReady = true
        await library.start()
    }

    func open(_ round: Round) async {
        await autosaver?.flush()
        closeLookup()
        let autosaver = Autosaver(
            save: { [store] in try await store.save($0) },
            onError: { [weak self] in
                self?.saveWarning = "This round is not being saved: \($0.localizedDescription)"
            },
            onSave: { [weak self] in self?.saveWarning = nil })
        let flow = FlowController(round: round, autosaver: autosaver)
        self.autosaver = autosaver
        self.flow = flow
        clock = ClockController(flow: flow)
        // Saving now makes this the round that opens next time.
        autosaver.changed(flow.round)
        await autosaver.flush()
        recentRounds = await store.recent()
        flowFocus += 1
    }

    func finishSaving() async {
        await autosaver?.flush()
    }

    /// Returns a message if the change cannot be made.
    func apply(_ choices: RoundSetup, as kind: Setup) -> String? {
        if kind == .editing, let flow {
            guard flow.changeSetup(format: choices.format, ourTeam: choices.ourTeam, sideName: choices.sideName)
            else { return "The last column has arguments that the other speaking order has no speech for." }
        } else {
            Task { await open(choices.makeRound()) }
        }
        setup = nil
        flowFocus += 1
        return nil
    }

    func selectSheet(_ index: Int) {
        flow?.selectSheet(index)
        flowFocus += 1
    }

    func addSheet(named name: String) {
        flow?.addSheet(named: name)
        isNamingSheet = false
        flowFocus += 1
    }

    // MARK: Lookup

    func openLookup() {
        guard let flow else { return }
        lookup.query = flow.lookupQuery
        lookupNotice = nil
        isLookupOpen = true
        lookupFocus += 1
    }

    func closeLookup() {
        guard isLookupOpen else { return }
        isLookupOpen = false
        lookupNotice = nil
        flowFocus += 1
    }

    func place(_ card: Card) {
        guard let flow else { return }
        if flow.place(card) {
            closeLookup()
        } else {
            lookupNotice = "This is the last speech on the sheet, so there is no later one to answer in."
        }
    }

    func openLinkedCard() {
        openCard = flow?.selectedCard
    }
}
