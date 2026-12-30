import DebateFormats
import EvidenceIndex
import Foundation
import RoundStore
import Testing

private func folder() -> URL {
    FileManager.default.temporaryDirectory.appendingPathComponent("Rounds-\(UUID().uuidString)")
}

private func round(_ side: String = "Pro", ourTeam: Team = .first) -> Round {
    Round.new(format: .standard(.publicForum), ourTeam: ourTeam, sideName: side, now: Date(timeIntervalSince1970: 0.1))
}

private func filled() -> Round {
    let round = round()
    let sheet = round.sheets[0].adding("C1 \u{2192} \"econ\"", column: 0, after: nil).sheet
    let card = Card(
        id: "/a.docx#0", tag: "T", sections: ["S"], filePath: "/a.docx",
        paragraphs: [[CardRun(text: "x", bold: true, underline: false, highlight: "cyan", pointSize: 7.5)]])
    return round.with(
        sheets: [sheet, round.sheets[1]],
        clock: round.clock.togglingSpeech(at: Date(timeIntervalSince1970: 5.123)), addingCard: card)
}

@Test func namesCasesByOwner() {
    #expect(round(ourTeam: .first).sheets.map(\.name) == ["Our case", "Their case"])
    #expect(round(ourTeam: .second).sheets.map(\.name) == ["Their case", "Our case"])
}

@Test func roundTrips() async throws {
    let store = try RoundStore(directory: folder())
    let original = filled()
    try await store.save(original)
    #expect(try await store.restoreLatest().round == original)
}

@Test func nothingToRestore() async throws {
    let result = try await RoundStore(directory: folder()).restoreLatest()
    #expect(result.round == nil && result.damagedFiles.isEmpty)
}

@Test func restoresNewestAndListsTheRest() async throws {
    let store = try RoundStore(directory: folder())
    let (old, new) = (round("Old"), round("New"))
    try await store.save(new)
    try await Task.sleep(for: .milliseconds(20))
    try await store.save(old)
    try await Task.sleep(for: .milliseconds(20))
    try await store.save(new)
    #expect(try await store.restoreLatest().round == new)
    #expect(await store.recent().map(\.sideName) == ["New", "Old"])
}

@Test func damagedFileIsKept() async throws {
    let directory = folder()
    let store = try RoundStore(directory: directory)
    let good = round("Good")
    try await store.save(good)
    try await Task.sleep(for: .milliseconds(20))
    let damaged = directory.appendingPathComponent("broken.json")
    try Data("{\"version\":1".utf8).write(to: damaged)
    let result = try await store.restoreLatest()
    #expect(result.round == good)
    #expect(result.damagedFiles.map(\.lastPathComponent) == ["broken.json.damaged"])
    #expect(FileManager.default.fileExists(atPath: damaged.path + ".damaged"))
    #expect(try await store.restoreLatest().damagedFiles.isEmpty)
}

private actor Recorder {
    private(set) var saved: [Round] = []
    private var failuresLeft: Int
    init(failures: Int = 0) { failuresLeft = failures }
    func save(_ round: Round) throws {
        if failuresLeft > 0 {
            failuresLeft -= 1
            throw CocoaError(.fileWriteOutOfSpace)
        }
        saved.append(round)
    }
}

@MainActor @Test func savesDuringNonstopChanges() async throws {
    let recorder = Recorder()
    let autosaver = Autosaver(save: { try await recorder.save($0) }, onError: { _ in })
    for number in 0..<24 {
        autosaver.changed(round("\(number)"))
        try await Task.sleep(for: .milliseconds(50))
    }
    #expect(await recorder.saved.count >= 2)
}

@MainActor @Test func flushSavesNow() async {
    let recorder = Recorder()
    let autosaver = Autosaver(interval: .seconds(60), save: { try await recorder.save($0) }, onError: { _ in })
    let latest = round("Latest")
    autosaver.changed(round("Older"))
    autosaver.changed(latest)
    await autosaver.flush()
    #expect(await recorder.saved == [latest])
}

@MainActor @Test func failedSaveIsReportedAndRetried() async throws {
    let recorder = Recorder(failures: 1)
    var errors = 0
    let autosaver = Autosaver(
        interval: .milliseconds(20), save: { try await recorder.save($0) }, onError: { _ in errors += 1 })
    let round = round()
    autosaver.changed(round)
    // Other tests can hold up the main thread, so wait for the save, not a set time.
    let deadline = ContinuousClock.now + .seconds(10)
    while await recorder.saved.isEmpty, ContinuousClock.now < deadline {
        try await Task.sleep(for: .milliseconds(10))
    }
    #expect(errors == 1)
    #expect(await recorder.saved == [round])
}

@Test func changingOrderKeepsTheFlow() {
    let original = round(ourTeam: .first)
    let (ours, a) = original.sheets[0].adding("Our C1", column: 0, after: nil)
    let (answered, _) = ours.answering(a, with: "Their answer")!
    let changed = original.with(sheets: [answered, original.sheets[1]])
        .changing(format: original.format, ourTeam: .second, sideName: "Con")
    let ourCase = changed?.sheets.first { $0.name == "Our case" }
    #expect(changed?.ourTeam == .second && changed?.sideName == "Con")
    #expect(ourCase?.arguments.map(\.text) == ["Our C1", "Their answer"])
    // We now speak second, so our case opens with the second constructive.
    #expect(ourCase?.columns.first?.speechIDs == ["2C"])
}

@Test func orderCannotDropTheLastColumn() {
    let original = round(ourTeam: .second)
    let index = original.sheets.firstIndex { $0.columns.count == 7 }!
    var sheets = original.sheets
    sheets[index] = sheets[index].adding("Final", column: 6, after: nil).sheet
    #expect(original.with(sheets: sheets).changing(format: original.format, ourTeam: .first, sideName: "Pro") == nil)
}
