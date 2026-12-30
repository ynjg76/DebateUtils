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
        let sheets = format.sheets.map { template in
            // In Public Forum each sheet is one team's case, so name its owner.
            guard format.event == .publicForum, let owner = template.columns.first?.team else {
                return FlowSheet(template: template)
            }
            return FlowSheet(template: template, name: owner == ourTeam ? "Our case" : "Their case")
        }
        return Round(
            version: 1, id: UUID(), createdAt: now, format: format, ourTeam: ourTeam, sideName: sideName,
            sheets: sheets, clock: RoundClock(speeches: format.speeches, prepSeconds: format.prepSeconds),
            cards: [:])
    }

    public func with(
        sheets: [FlowSheet]? = nil, clock: RoundClock? = nil, addingCard card: Card? = nil
    ) -> Round {
        Round(
            version: version, id: id, createdAt: createdAt, format: format, ourTeam: ourTeam,
            sideName: sideName, sheets: sheets ?? self.sheets, clock: clock ?? self.clock,
            cards: card.map { cards.merging([$0.id: $0]) { $1 } } ?? cards)
    }
}
