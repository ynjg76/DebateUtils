import DebateFormats
import Foundation
import RoundStore

/// The choices made before a round.
struct RoundSetup: Equatable {
    private(set) var event = DebateEvent.publicForum
    /// Pro in Public Forum, or the affirmative.
    var isFirstSide = true
    /// Only Public Forum lets either side speak first.
    var speaksFirst = true
    var format = DebateFormat.standard(.publicForum)

    init() {}

    init(round: Round) {
        event = round.format.event
        format = round.format
        isFirstSide = round.sideName == event.sideNames.first
        speaksFirst = event != .publicForum || round.ourTeam == .first
    }

    mutating func choose(_ event: DebateEvent) {
        self.event = event
        speaksFirst = true
        format = .standard(event)
    }

    var sideName: String { isFirstSide ? event.sideNames[0] : event.sideNames[1] }

    var ourTeam: Team {
        (event == .publicForum ? speaksFirst : isFirstSide) ? .first : .second
    }

    func makeRound() -> Round {
        .new(format: format, ourTeam: ourTeam, sideName: sideName, now: .now)
    }
}

extension DebateEvent {
    var title: String {
        switch self {
        case .publicForum: "Public Forum"
        case .lincolnDouglas: "Lincoln-Douglas"
        case .policy: "Policy"
        }
    }

    var sideNames: [String] { self == .publicForum ? ["Pro", "Con"] : ["Aff", "Neg"] }
}
