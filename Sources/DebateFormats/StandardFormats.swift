extension DebateFormat {
    /// Default speech orders and times. Leagues differ, so times can be edited.
    public static func standard(_ event: DebateEvent) -> DebateFormat {
        switch event {
        case .publicForum: publicForum
        case .lincolnDouglas: lincolnDouglas
        case .policy: policy
        }
    }

    private static let publicForum = DebateFormat(
        event: .publicForum,
        speeches: [
            speech("1C", "1st Constructive", .first, 4), speech("2C", "2nd Constructive", .second, 4),
            speech("CF1", "Crossfire", nil, 3),
            speech("1R", "1st Rebuttal", .first, 4), speech("2R", "2nd Rebuttal", .second, 4),
            speech("CF2", "Crossfire", nil, 3),
            speech("1S", "1st Summary", .first, 3), speech("2S", "2nd Summary", .second, 3),
            speech("GCF", "Grand Crossfire", nil, 3),
            speech("1FF", "1st Final Focus", .first, 2), speech("2FF", "2nd Final Focus", .second, 2),
        ],
        prepSeconds: 3 * 60,
        sheets: [
            SheetTemplate(name: "First team's case", columns: [
                column("1st Constructive", .first, "1C"), column("2nd Rebuttal", .second, "2R"),
                column("1st Summary", .first, "1S"), column("2nd Summary", .second, "2S"),
                column("1st Final Focus", .first, "1FF"), column("2nd Final Focus", .second, "2FF"),
            ]),
            SheetTemplate(name: "Second team's case", columns: [
                column("2nd Constructive", .second, "2C"), column("1st Rebuttal", .first, "1R"),
                column("2nd Rebuttal", .second, "2R"),
                column("1st Summary", .first, "1S"), column("2nd Summary", .second, "2S"),
                column("1st Final Focus", .first, "1FF"), column("2nd Final Focus", .second, "2FF"),
            ]),
        ],
        extraSheet: nil)

    private static let lincolnDouglas: DebateFormat = {
        let afterAffirmative = [
            column("NC", .second, "NC"), column("1AR", .first, "1AR"),
            column("NR", .second, "NR"), column("2AR", .first, "2AR"),
        ]
        return DebateFormat(
            event: .lincolnDouglas,
            speeches: [
                speech("AC", "AC", .first, 6), speech("CX1", "Cross-Examination", nil, 3),
                speech("NC", "NC", .second, 7), speech("CX2", "Cross-Examination", nil, 3),
                speech("1AR", "1AR", .first, 4), speech("NR", "NR", .second, 6),
                speech("2AR", "2AR", .first, 3),
            ],
            prepSeconds: 4 * 60,
            sheets: [
                SheetTemplate(name: "Aff case", columns: [column("AC", .first, "AC")] + afterAffirmative),
                SheetTemplate(name: "Neg case", columns: afterAffirmative),
            ],
            extraSheet: SheetTemplate(name: "Off-case", columns: afterAffirmative))
    }()

    private static let policy: DebateFormat = {
        let afterAffirmative = [
            column("1NC", .second, "1NC"), column("2AC", .first, "2AC"),
            column("2NC/1NR", .second, "2NC", "1NR"), column("1AR", .first, "1AR"),
            column("2NR", .second, "2NR"), column("2AR", .first, "2AR"),
        ]
        return DebateFormat(
            event: .policy,
            speeches: [
                speech("1AC", "1AC", .first, 8), speech("CX1", "Cross-Examination", nil, 3),
                speech("1NC", "1NC", .second, 8), speech("CX2", "Cross-Examination", nil, 3),
                speech("2AC", "2AC", .first, 8), speech("CX3", "Cross-Examination", nil, 3),
                speech("2NC", "2NC", .second, 8), speech("CX4", "Cross-Examination", nil, 3),
                speech("1NR", "1NR", .second, 5), speech("1AR", "1AR", .first, 5),
                speech("2NR", "2NR", .second, 5), speech("2AR", "2AR", .first, 5),
            ],
            prepSeconds: 8 * 60,
            sheets: [
                SheetTemplate(name: "Case", columns: [column("1AC", .first, "1AC")] + afterAffirmative),
            ],
            extraSheet: SheetTemplate(name: "Off-case", columns: afterAffirmative))
    }()

    private static func speech(_ id: String, _ name: String, _ team: Team?, _ minutes: Int) -> Speech {
        Speech(id: id, name: name, team: team, seconds: minutes * 60)
    }

    private static func column(_ title: String, _ team: Team, _ speechIDs: String...) -> SheetColumn {
        SheetColumn(title: title, team: team, speechIDs: speechIDs)
    }
}
