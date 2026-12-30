import DebateFormats
import EvidenceIndex
import FlowModel
import Foundation
import RoundClock

/// Everything about one round. Editing returns a new round.
public struct Round: Codable, Hashable, Identifiable, Sendable {
    public let version: Int
    public let id: UUID
    public let createdAt: Date
    public let format: DebateFormat
    public let ourTeam: Team
    /// Such as "Pro" or "Neg".
    public let sideName: String
    public let sheets: [FlowSheet]
    public let clock: RoundClock
    /// Copies of the cards linked from the flow, so they open even if the
    /// original file changes.
    public let cards: [String: Card]

    public static func new(format: DebateFormat, ourTeam: Team, sideName: String, now: Date) -> Round {
        let sheets = format.sheets.map {
            FlowSheet(template: $0, name: sheetName(for: $0, in: format, ourTeam: ourTeam))
        }
        return Round(
            version: 1, id: UUID(), createdAt: now, format: format, ourTeam: ourTeam, sideName: sideName,
            sheets: sheets, clock: RoundClock(speeches: format.speeches, prepSeconds: format.prepSeconds),
            cards: [:])
    }

    /// In Public Forum each sheet is one team's case, so it is named for its owner.
    private static func sheetName(for template: SheetTemplate, in format: DebateFormat, ourTeam: Team) -> String {
        guard format.event == .publicForum else { return template.name }
        return template.columns.first?.team == ourTeam ? "Our case" : "Their case"
    }

    /// Corrects the setup without losing the flow. Nil when the new speaking
    /// order has no column for something already written.
    public func changing(format: DebateFormat, ourTeam: Team, sideName: String) -> Round? {
        guard format.event == self.format.event else { return nil }
        var sheets = self.sheets
        if format.event == .publicForum, ourTeam != self.ourTeam {
            // Each case keeps its owner, who now speaks in the other position.
            let moved = sheets.compactMap { sheet -> FlowSheet? in
                guard let team = sheet.columns.first?.team,
                    let template = format.sheets.first(where: { $0.columns.first?.team == team.other })
                else { return nil }
                return sheet.moving(to: template, name: sheet.name)
            }
            guard moved.count == sheets.count else { return nil }
            sheets = moved
        }
        return Round(
            version: version, id: id, createdAt: createdAt, format: format, ourTeam: ourTeam,
            sideName: sideName, sheets: sheets,
            clock: (ourTeam == self.ourTeam ? clock : clock.swappingPrep())
                .settingTimes(speeches: format.speeches, prepSeconds: format.prepSeconds),
            cards: cards)
    }

    /// Where a card's copy is kept. Card ids are positions in a file, so after
    /// an edit two different cards can share one.
    public func key(for card: Card) -> String {
        let spares = (2...).lazy.map { "\(card.id) (\($0))" }
        let isFree = { (key: String) in cards[key].map { $0 == card } ?? true }
        return isFree(card.id) ? card.id : spares.first(where: isFree) ?? card.id
    }

    public func with(
        sheets: [FlowSheet]? = nil, clock: RoundClock? = nil, addingCard card: Card? = nil
    ) -> Round {
        Round(
            version: version, id: id, createdAt: createdAt, format: format, ourTeam: ourTeam,
            sideName: sideName, sheets: sheets ?? self.sheets, clock: clock ?? self.clock,
            cards: card.map { cards.merging([key(for: $0): $0]) { $1 } } ?? cards)
    }
}
