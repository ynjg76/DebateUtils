/// A debate event the app can flow.
public enum DebateEvent: String, Codable, CaseIterable, Sendable {
    case publicForum, lincolnDouglas, policy
}

/// The two teams, named by who speaks first.
public enum Team: String, Codable, Sendable {
    case first, second

    public var other: Team { self == .first ? .second : .first }
}

public struct Speech: Codable, Hashable, Identifiable, Sendable {
    public let id: String
    public let name: String
    /// Nil for crossfire and cross-examination, which both teams share.
    public let team: Team?
    public let seconds: Int

    public init(id: String, name: String, team: Team?, seconds: Int) {
        self.id = id
        self.name = name
        self.team = team
        self.seconds = seconds
    }
}

public struct SheetColumn: Codable, Hashable, Sendable {
    public let title: String
    public let team: Team
    /// Usually one speech. The Policy block (2NC and 1NR) shares a column.
    public let speechIDs: [String]

    public init(title: String, team: Team, speechIDs: [String]) {
        self.title = title
        self.team = team
        self.speechIDs = speechIDs
    }
}

public struct SheetTemplate: Codable, Hashable, Sendable {
    public let name: String
    public let columns: [SheetColumn]

    public init(name: String, columns: [SheetColumn]) {
        self.name = name
        self.columns = columns
    }
}

public struct DebateFormat: Codable, Hashable, Sendable {
    public let event: DebateEvent
    public let speeches: [Speech]
    public let prepSeconds: Int
    public let sheets: [SheetTemplate]
    /// The template for sheets added during a round. Nil in Public Forum.
    public let extraSheet: SheetTemplate?

    public init(
        event: DebateEvent, speeches: [Speech], prepSeconds: Int,
        sheets: [SheetTemplate], extraSheet: SheetTemplate?
    ) {
        self.event = event
        self.speeches = speeches
        self.prepSeconds = prepSeconds
        self.sheets = sheets
        self.extraSheet = extraSheet
    }

    public func settingSeconds(_ seconds: Int, forSpeech id: String) -> DebateFormat {
        let edited = speeches.map {
            $0.id == id ? Speech(id: $0.id, name: $0.name, team: $0.team, seconds: seconds) : $0
        }
        return DebateFormat(
            event: event, speeches: edited, prepSeconds: prepSeconds,
            sheets: sheets, extraSheet: extraSheet)
    }

    public func settingPrep(_ seconds: Int) -> DebateFormat {
        DebateFormat(
            event: event, speeches: speeches, prepSeconds: seconds,
            sheets: sheets, extraSheet: extraSheet)
    }
}
