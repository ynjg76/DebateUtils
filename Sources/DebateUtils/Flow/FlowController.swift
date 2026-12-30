import DebateFormats
import EvidenceIndex
import FlowModel
import Foundation
import Observation
import RoundClock
import RoundStore

enum FlowCommand {
    case newBelow, answer, back, delete, undo, redo, dismissMark
    case up, down, left, right
}

/// Edits one round in response to the keyboard. Every change is autosaved.
@MainActor @Observable
final class FlowController {
    private(set) var round: Round
    private(set) var sheetIndex = 0
    private(set) var selection: UUID?
    /// How much of an untagged card to show on the flow.
    private static let untaggedWords = 12

    @ObservationIgnored private let autosaver: Autosaver
    @ObservationIgnored private var history: History<[FlowSheet]>
    /// Where the debater was on each sheet.
    @ObservationIgnored private var remembered: [UUID: UUID] = [:]

    init(round: Round, autosaver: Autosaver) {
        let sheets = round.sheets.map(Self.droppingEmpty)
        self.round = round.with(sheets: sheets)
        self.autosaver = autosaver
        history = History(sheets)
        selectSomething()
    }

    var sheet: FlowSheet { round.sheets[sheetIndex] }

    var selected: Argument? { selection.flatMap(sheet.argument) }

    // MARK: Typing

    func typed(_ text: String) {
        guard let selection, selected?.text != text else { return }
        replaceSheet(sheet.settingText(text, of: selection))
    }

    /// Makes everything typed since the last step into one undo step.
    func endEditing() {
        history = history.pushing(settledSheets)
    }

    // MARK: Commands

    func perform(_ command: FlowCommand) {
        switch command {
        case .newBelow: addBelow()
        case .answer: answer()
        case .back: goBack()
        case .delete: delete()
        case .undo: travel { $0.undone() }
        case .redo: travel { $0.redone() }
        case .dismissMark: toggleDismissed()
        case .up: selectInColumn(offset: -1)
        case .down: selectInColumn(offset: 1)
        case .left: if let parent = selected?.parent { select(parent) }
        case .right:
            let answers = sheet.arguments.filter { $0.parent == selection }
            if selection != nil, let first = answers.first { select(first.id) }
        }
    }

    func select(_ id: UUID) {
        guard id != selection, sheet.argument(id) != nil else { return }
        settle()
        selection = id
    }

    /// Starts a new argument at the bottom of a column.
    func begin(column: Int) {
        guard sheet.columns.indices.contains(column) else { return }
        settle()
        let (new, id) = sheet.adding("", column: column, after: nil)
        replaceSheet(new)
        selection = id
    }

    private func addBelow() {
        guard let current = selected else { return begin(column: 0) }
        guard !current.isBlank else { return }
        endEditing()
        let (new, id) = sheet.adding("", column: current.column, after: current.id)
        replaceSheet(new)
        selection = id
    }

    private func answer() {
        guard let current = selected else { return begin(column: 0) }
        if isRemovable(current) { return moveBlank(current, to: current.column + 1) }
        endEditing()
        guard let (new, id) = sheet.answering(current.id, with: "") else { return }
        replaceSheet(new)
        selection = id
    }

    private func goBack() {
        guard let current = selected else { return }
        if let parent = current.parent { return select(parent) }
        if isRemovable(current) { moveBlank(current, to: current.column - 1) }
    }

    /// Moves an empty argument to another column, keeping what it answers.
    private func moveBlank(_ blank: Argument, to column: Int) {
        guard sheet.columns.indices.contains(column) else { return }
        guard let parent = blank.parent else { return begin(column: column) }
        guard let (new, id) = sheet.removing(blank.id).answering(parent, with: "", column: column) else { return }
        replaceSheet(new)
        selection = id
    }

    private func delete() {
        guard let current = selected else { return }
        let column = inColumn(current.column).filter { $0 != current.id }
        let position = inColumn(current.column).firstIndex(of: current.id) ?? 0
        let family = Set(sheet.arguments.map(\.id)).subtracting(sheet.removing(current.id).arguments.map(\.id))
        let near = [position - 1, position].filter(column.indices.contains).map { column[$0] }
        endEditing()
        replaceSheet(sheet.removing(current.id))
        endEditing()
        selection = near.first { !family.contains($0) } ?? current.parent
        selectSomething()
    }

    /// Backspace in an empty argument removes it.
    func deleteEmpty() {
        if let current = selected, isRemovable(current) { delete() }
    }

    private func toggleDismissed() {
        guard let current = selected else { return }
        endEditing()
        replaceSheet(sheet.settingDismissed(!current.isDismissed, of: current.id))
        endEditing()
    }

    private func travel(_ step: (History<[FlowSheet]>) -> History<[FlowSheet]>) {
        endEditing()
        let before = history.current
        history = step(history)
        let after = history.current
        guard before != after else { return }
        let changed = after.indices.first { !before.indices.contains($0) || before[$0] != after[$0] }
        sheetIndex = min(changed ?? sheetIndex, after.count - 1)
        replace(round.with(sheets: after))
        if before.indices.contains(sheetIndex) {
            selection = Self.placeOfChange(from: before[sheetIndex], to: sheet) ?? selection
        }
        selectSomething()
    }

    /// The argument that changed. When one was removed, the argument it
    /// answered, or else the one above it.
    private static func placeOfChange(from old: FlowSheet, to new: FlowSheet) -> UUID? {
        if let changed = new.arguments.first(where: { old.argument($0.id) != $0 }) { return changed.id }
        guard let position = old.arguments.firstIndex(where: { new.argument($0.id) == nil }) else { return nil }
        let above = old.arguments[..<position].last { $0.parent == nil && new.argument($0.id) != nil }
        return old.arguments[position].parent ?? above?.id
    }

    private func selectInColumn(offset: Int) {
        guard let current = selected else { return selectSomething() }
        let column = inColumn(current.column)
        guard let position = column.firstIndex(of: current.id), column.indices.contains(position + offset)
        else { return }
        select(column[position + offset])
    }

    /// The arguments in a column, from top to bottom.
    private func inColumn(_ column: Int) -> [UUID] {
        let rows = sheet.rows()
        return sheet.arguments.filter { $0.column == column }.map(\.id)
            .sorted { rows[$0, default: 0] < rows[$1, default: 0] }
    }

    // MARK: Evidence

    /// The argument to find blocks for: the selected one, or the one an empty
    /// answer is responding to.
    var lookupQuery: String {
        guard let selected else { return "" }
        guard selected.isBlank, let parent = selected.parent else { return selected.text }
        return sheet.argument(parent)?.text ?? ""
    }

    /// The card linked to the selected argument, from the round's own copy.
    var selectedCard: Card? {
        selected?.cardID.flatMap { round.cards[$0] }
    }

    /// Adds the card's tag as an answer and links the card. False when no
    /// later speech could answer.
    func place(_ card: Card) -> Bool {
        guard let current = selected else { return false }
        let text = card.tag.isEmpty
            ? card.plainText.split(whereSeparator: \.isWhitespace).prefix(Self.untaggedWords).joined(separator: " ")
            : card.tag
        let key = round.key(for: card)
        endEditing()
        if current.isBlank {
            replaceSheet(sheet.settingCard(key, text: text, of: current.id))
        } else {
            guard let (new, id) = sheet.answering(current.id, with: text, cardID: key) else { return false }
            replaceSheet(new)
            selection = id
        }
        replace(round.with(addingCard: card))
        endEditing()
        return true
    }

    // MARK: Sheets and setup

    func selectSheet(_ index: Int) {
        guard round.sheets.indices.contains(index), index != sheetIndex else { return }
        settle()
        remembered[sheet.id] = selection
        sheetIndex = index
        selection = remembered[sheet.id]
        selectSomething()
    }

    func addSheet(named name: String) {
        guard let template = round.format.extraSheet else { return }
        settle()
        replace(round.with(sheets: round.sheets + [FlowSheet(template: template, name: name)]))
        endEditing()
        selectSheet(round.sheets.count - 1)
    }

    func setClock(_ clock: RoundClock) {
        replace(round.with(clock: clock))
    }

    /// False when the change would lose part of the flow.
    func changeSetup(format: DebateFormat, ourTeam: Team, sideName: String) -> Bool {
        guard let changed = round.changing(format: format, ourTeam: ourTeam, sideName: sideName) else { return false }
        let columnsChanged = changed.sheets != round.sheets
        replace(changed)
        // Earlier steps used the old columns.
        if columnsChanged { history = History(settledSheets) }
        return true
    }

    // MARK: State

    private func isRemovable(_ argument: Argument) -> Bool {
        argument.isBlank && !sheet.arguments.contains { $0.parent == argument.id }
    }

    /// A round can be saved while an argument is still empty.
    private static func droppingEmpty(_ sheet: FlowSheet) -> FlowSheet {
        let answered = Set(sheet.arguments.compactMap(\.parent))
        guard let empty = sheet.arguments.first(where: { $0.isBlank && !answered.contains($0.id) })
        else { return sheet }
        return droppingEmpty(sheet.removing(empty.id))
    }

    /// The sheets without the empty argument the debater is in.
    private var settledSheets: [FlowSheet] {
        guard let current = selected, isRemovable(current) else { return round.sheets }
        return round.sheets.map { $0.id == sheet.id ? $0.removing(current.id) : $0 }
    }

    /// Finishes with the selected argument, removing it if it was left empty.
    private func settle() {
        endEditing()
        let settled = settledSheets
        if settled != round.sheets { replace(round.with(sheets: settled)) }
    }

    /// Keeps the keyboard somewhere useful, starting an argument on an empty sheet.
    private func selectSomething() {
        if selected != nil { return }
        selection = sheet.arguments.last { $0.parent == nil }?.id
        if selection == nil { begin(column: 0) }
    }

    private func replaceSheet(_ new: FlowSheet) {
        replace(round.with(sheets: round.sheets.map { $0.id == new.id ? new : $0 }))
    }

    private func replace(_ new: Round) {
        round = new
        autosaver.changed(new)
    }
}
