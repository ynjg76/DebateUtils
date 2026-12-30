import DebateFormats
import FlowModel
import Testing

private let sheet = FlowSheet(template: DebateFormat.standard(.lincolnDouglas).sheets[0])

@Test func answersStayLevel() {
    let (s1, a) = sheet.adding("A", column: 0, after: nil)
    let (s2, b) = s1.adding("B", column: 0, after: a)
    let (s3, a1) = s2.answering(a, with: "A1")!
    let (s4, a2) = s3.answering(a, with: "A2")!
    let rows = s4.rows()
    #expect([rows[a], rows[a1], rows[a2], rows[b]] == [0, 0, 1, 2])
}

@Test func deepAnswersPushLaterArgumentsDown() {
    let (s1, a) = sheet.adding("A", column: 0, after: nil)
    let (s2, b) = s1.adding("B", column: 0, after: a)
    let (s3, a1) = s2.answering(a, with: "A1")!
    let (s4, _) = s3.answering(a1, with: "x")!
    let (s5, y) = s4.answering(a1, with: "y")!
    #expect(s5.rows()[y] == 1)
    #expect(s5.rows()[b] == 2)
}

@Test func addingGoesDirectlyBelow() {
    let (s1, a) = sheet.adding("A", column: 0, after: nil)
    let (s2, c) = s1.adding("C", column: 0, after: a)
    let (s3, b) = s2.adding("B", column: 0, after: a)
    let rows = s3.rows()
    #expect([rows[a], rows[b], rows[c]] == [0, 1, 2])
}

@Test func addingBelowAnAnswerKeepsItsParent() {
    let (s1, a) = sheet.adding("A", column: 0, after: nil)
    let (s2, a1) = s1.answering(a, with: "A1")!
    let (s3, a2) = s2.adding("A2", column: 1, after: a1)
    #expect(s3.arguments.first { $0.id == a2 }?.parent == a)
}

@Test func marksOnlyAfterTheSpeechEnds() {
    let (s, a) = sheet.adding("A", column: 0, after: nil)
    #expect(s.unanswered(ended: ["AC"]).isEmpty)
    #expect(s.unanswered(ended: ["AC", "NC"]) == [a])
    #expect(s.settingDismissed(true, of: a).unanswered(ended: ["AC", "NC"]).isEmpty)
}

@Test func sharedColumnWaitsForBothSpeeches() {
    let policy = FlowSheet(template: DebateFormat.standard(.policy).sheets[0])
    let (s, a) = policy.adding("A", column: 2, after: nil)
    #expect(s.unanswered(ended: ["2AC", "2NC"]).isEmpty)
    #expect(s.unanswered(ended: ["2AC", "2NC", "1NR"]) == [a])
}

@Test func lateAnswerClearsButExtensionDoesNot() {
    let (s, a) = sheet.adding("A", column: 0, after: nil)
    #expect(s.answering(a, with: "ext", column: 2)!.sheet.unanswered(ended: ["AC", "NC"]) == [a])
    #expect(s.answering(a, with: "late", column: 3)!.sheet.unanswered(ended: ["AC", "NC"]).isEmpty)
}

@Test func blankAnswerDoesNotCount() {
    let (s, a) = sheet.adding("A", column: 0, after: nil)
    #expect(s.answering(a, with: " ")!.sheet.unanswered(ended: ["AC", "NC"]) == [a])
}

@Test func emptyArgumentIsNeverMarked() {
    #expect(sheet.adding(" ", column: 0, after: nil).sheet.unanswered(ended: ["AC", "NC"]).isEmpty)
}

@Test func lastColumnCannotBeAnswered() {
    let (s, a) = sheet.adding("A", column: 4, after: nil)
    #expect(s.answering(a, with: "x")?.id == nil)
    #expect(s.answering(a, with: "x", column: 2)?.id == nil)
}

@Test func removingTakesAnswersToo() {
    let (s, a) = sheet.adding("A", column: 0, after: nil)
    let (s2, a1) = s.answering(a, with: "A1")!
    #expect(s2.answering(a1, with: "deep")!.sheet.removing(a).arguments.isEmpty)
}

@Test func undoRedo() {
    let h = History(1).pushing(2).pushing(3)
    #expect(h.undone().current == 2)
    #expect(h.undone().redone().current == 3)
    #expect(h.undone().pushing(9).redone().current == 9)
    #expect(History(1).undone().current == 1)
}

@Test func historyIgnoresNoChangeAndKeepsLimit() {
    #expect(History(1).pushing(2).pushing(2).undone().current == 1)
    let h = (1...10).reduce(History(0, limit: 3)) { $0.pushing($1) }
    #expect(h.undone().undone().undone().undone().current == 7)
}

@Test func spansCoverAllAnswers() {
    let (s1, a) = sheet.adding("A", column: 0, after: nil)
    let (s2, a1) = s1.answering(a, with: "A1")!
    let (s3, _) = s2.answering(a, with: "A2")!
    #expect(s3.rowSpans()[a] == 0..<2)
    #expect(s3.rowSpans()[a1] == 0..<1)
}
