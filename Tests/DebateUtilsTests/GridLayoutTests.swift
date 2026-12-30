import DebateFormats
import FlowModel
import Foundation
import Testing

@testable import DebateUtils

@Test func answersStayLevelAndPushLaterRowsDown() {
    let sheet = FlowSheet(template: DebateFormat.standard(.lincolnDouglas).sheets[0])
    let (s1, c1) = sheet.adding("C1", column: 0, after: nil)
    let (s2, a1) = s1.answering(c1, with: "tall")!
    let (s3, a2) = s2.answering(c1, with: "A2")!
    let (s4, c2) = s3.adding("C2", column: 0, after: c1)
    let layout = GridLayout(sheet: s4, width: 1000) { argument, _ in argument.text == "tall" ? 100 : 20 }
    #expect(layout.columnWidth == 200)
    #expect(layout.frames[c1]?.minY == layout.frames[a1]?.minY)
    #expect(layout.frames[a1]?.height == 100)
    #expect(layout.frames[a2]?.minY == 100)
    #expect(layout.frames[c1]?.maxY == layout.frames[a2]?.maxY)
    #expect(layout.frames[c2]?.minY == layout.frames[c1]?.maxY)
    #expect(layout.frames[a1]?.minX == 200)
}

@Test func tallArgumentMakesRoomBesideShortAnswers() {
    let sheet = FlowSheet(template: DebateFormat.standard(.policy).sheets[0])
    let (s1, c1) = sheet.adding("tall", column: 0, after: nil)
    let (s2, a1) = s1.answering(c1, with: "A1")!
    let layout = GridLayout(sheet: s2, width: 300) { argument, _ in argument.text == "tall" ? 90 : 20 }
    #expect(layout.frames[c1]?.height == 90)
    #expect(layout.frames[a1]?.height == 90)
    // Seven columns do not fit in 300 points, so the grid scrolls sideways.
    #expect(layout.columnWidth == GridLayout.minimumColumnWidth)
}

@MainActor @Test func setupChoosesTheTeam() {
    var setup = RoundSetup()
    setup.speaksFirst = false
    #expect(setup.ourTeam == .second && setup.sideName == "Pro")
    setup.choose(.policy)
    #expect(setup.ourTeam == .first && setup.sideName == "Aff")
    #expect(setup.format == .standard(.policy))
    setup.isFirstSide = false
    #expect(setup.ourTeam == .second && setup.sideName == "Neg")
    #expect(RoundSetup(round: setup.makeRound()) == setup)
}
