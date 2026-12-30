import DebateFormats
import Foundation

public struct Argument: Codable, Hashable, Identifiable, Sendable {
    public let id: UUID
    public let text: String
    public let column: Int
    /// The argument this one answers or extends.
    public let parent: UUID?
    public let cardID: String?
    public let isDismissed: Bool

    public var isBlank: Bool { text.allSatisfy(\.isWhitespace) }

    init(
        id: UUID = UUID(), text: String, column: Int, parent: UUID?,
        cardID: String? = nil, isDismissed: Bool = false
    ) {
        self.id = id
        self.text = text
        self.column = column
        self.parent = parent
        self.cardID = cardID
        self.isDismissed = isDismissed
    }

    func with(text: String? = nil, cardID: String? = nil, isDismissed: Bool? = nil) -> Argument {
        Argument(
            id: id, text: text ?? self.text, column: column, parent: parent,
            cardID: cardID ?? self.cardID, isDismissed: isDismissed ?? self.isDismissed)
    }
}

/// One page of the flow. Editing returns a new sheet.
public struct FlowSheet: Codable, Hashable, Identifiable, Sendable {
    public let id: UUID
    public let name: String
    public let columns: [SheetColumn]
    /// Siblings appear in the order they are listed here.
    public let arguments: [Argument]

    public init(template: SheetTemplate, name: String? = nil) {
        self.init(id: UUID(), name: name ?? template.name, columns: template.columns, arguments: [])
    }

    private init(id: UUID, name: String, columns: [SheetColumn], arguments: [Argument]) {
        self.id = id
        self.name = name
        self.columns = columns
        self.arguments = arguments
    }

    public func argument(_ id: UUID) -> Argument? {
        arguments.first { $0.id == id }
    }

    /// Adds an argument directly below `after`, sharing its parent, or at the end.
    public func adding(_ text: String, column: Int, after: UUID?) -> (sheet: FlowSheet, id: UUID) {
        let index = arguments.firstIndex { $0.id == after && $0.column == column }
        let new = Argument(text: text, column: column, parent: index.flatMap { arguments[$0].parent })
        let position = index.map { $0 + 1 } ?? arguments.count
        return (with(Array(arguments[..<position]) + [new] + arguments[position...]), new.id)
    }

    /// Answers an argument in the next column, or in a later one to extend an
    /// argument the other team skipped. Nil when that column does not exist.
    public func answering(
        _ id: UUID, with text: String, column: Int? = nil, cardID: String? = nil
    ) -> (sheet: FlowSheet, id: UUID)? {
        guard let target = argument(id) else { return nil }
        let column = column ?? target.column + 1
        guard column > target.column, columns.indices.contains(column) else { return nil }
        let new = Argument(text: text, column: column, parent: id, cardID: cardID)
        return (with(arguments + [new]), new.id)
    }

    public func settingText(_ text: String, of id: UUID) -> FlowSheet {
        updating(id) { $0.with(text: text) }
    }

    public func settingCard(_ cardID: String, text: String, of id: UUID) -> FlowSheet {
        updating(id) { $0.with(text: text, cardID: cardID) }
    }

    public func settingDismissed(_ dismissed: Bool, of id: UUID) -> FlowSheet {
        updating(id) { $0.with(isDismissed: dismissed) }
    }

    /// Removes an argument and everything that answers it.
    public func removing(_ id: UUID) -> FlowSheet {
        let children = Dictionary(grouping: arguments, by: \.parent)
        func family(of id: UUID) -> [UUID] {
            [id] + (children[id] ?? []).flatMap { family(of: $0.id) }
        }
        let removed = Set(family(of: id))
        return with(arguments.filter { !removed.contains($0.id) })
    }

    /// Arguments the other team should have answered by now but has not.
    public func unanswered(ended speechIDs: Set<String>) -> Set<UUID> {
        let children = Dictionary(grouping: arguments, by: \.parent)
        let open = arguments.filter { argument in
            guard !argument.isBlank, !argument.isDismissed,
                columns.indices.contains(argument.column + 1),
                speechIDs.isSuperset(of: columns[argument.column + 1].speechIDs)
            else { return false }
            let team = columns[argument.column].team
            return !(children[argument.id] ?? []).contains {
                !$0.isBlank && columns[$0.column].team != team
            }
        }
        return Set(open.map(\.id))
    }

    /// The same flow under another template. Nil when it would lose arguments.
    public func moving(to template: SheetTemplate, name: String) -> FlowSheet? {
        guard arguments.allSatisfy({ template.columns.indices.contains($0.column) }) else { return nil }
        return FlowSheet(id: id, name: name, columns: template.columns, arguments: arguments)
    }

    private func updating(_ id: UUID, _ change: (Argument) -> Argument) -> FlowSheet {
        with(arguments.map { $0.id == id ? change($0) : $0 })
    }

    private func with(_ arguments: [Argument]) -> FlowSheet {
        FlowSheet(id: id, name: name, columns: columns, arguments: arguments)
    }
}
