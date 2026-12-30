import DebateFormats
import Testing

@Test(arguments: [(DebateEvent.publicForum, 35, 3), (.lincolnDouglas, 32, 4), (.policy, 64, 8)])
func totals(event: DebateEvent, minutes: Int, prep: Int) {
    let format = DebateFormat.standard(event)
    #expect(format.speeches.map(\.seconds).reduce(0, +) == minutes * 60)
    #expect(format.prepSeconds == prep * 60)
}

@Test(arguments: DebateEvent.allCases)
func columnsAreValid(event: DebateEvent) {
    let format = DebateFormat.standard(event)
    let ids = Set(format.speeches.map(\.id))
    #expect(ids.count == format.speeches.count)
    for sheet in format.sheets + [format.extraSheet].compactMap({ $0 }) {
        #expect(sheet.columns.allSatisfy { ids.isSuperset(of: $0.speechIDs) && !$0.speechIDs.isEmpty })
        #expect(zip(sheet.columns, sheet.columns.dropFirst()).allSatisfy { $0.team != $1.team })
    }
}

/// A column's team must be the team that gives its speeches.
@Test(arguments: DebateEvent.allCases)
func columnTeamsMatchSpeeches(event: DebateEvent) {
    let format = DebateFormat.standard(event)
    let teams = Dictionary(uniqueKeysWithValues: format.speeches.map { ($0.id, $0.team) })
    for column in (format.sheets + [format.extraSheet].compactMap { $0 }).flatMap(\.columns) {
        #expect(column.speechIDs.allSatisfy { teams[$0] == .some(column.team) })
    }
}

@Test func policyBlockIsOneColumn() {
    #expect(DebateFormat.standard(.policy).sheets[0].columns[3].speechIDs == ["2NC", "1NR"])
}

@Test func speechOrder() {
    #expect(DebateFormat.standard(.publicForum).speeches.map(\.id)
        == ["1C", "2C", "CF1", "1R", "2R", "CF2", "1S", "2S", "GCF", "1FF", "2FF"])
    #expect(DebateFormat.standard(.lincolnDouglas).speeches.map(\.id)
        == ["AC", "CX1", "NC", "CX2", "1AR", "NR", "2AR"])
}

@Test func timesCanBeEdited() {
    let format = DebateFormat.standard(.policy)
    let edited = format.settingSeconds(300, forSpeech: "1AC").settingPrep(600)
    #expect(edited.speeches[0].seconds == 300)
    #expect(edited.prepSeconds == 600)
    #expect(edited.speeches.dropFirst() == format.speeches.dropFirst())
}
