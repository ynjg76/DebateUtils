import Foundation

struct WordParagraph {
    let headingLevel: Int?
    let runs: [CardRun]

    var text: String { runs.map(\.text).joined() }
}

/// Reads the paragraphs and formatting from `document.xml`.
final class DocumentParser: NSObject, XMLParserDelegate {
    /// Text boxes put paragraphs inside runs, so both are kept on stacks.
    private struct OpenParagraph {
        var styleID: String?
        var isInProperties = false
        var runs: [CardRun] = []
    }

    private struct OpenRun {
        var styleID: String?
        var direct = RunFormat()
        var isInProperties = false
        var text = ""
    }

    /// Repeated text-box content, tracked deletions, and old formatting.
    private static let skipped: Set<String> = [
        "mc:Fallback", "w:del", "w:moveFrom", "w:rPrChange", "w:pPrChange",
    ]

    private let styles: WordStyles
    private(set) var paragraphs: [WordParagraph] = []
    private var openParagraphs: [OpenParagraph] = []
    private var openRuns: [OpenRun] = []
    private var skipDepth = 0
    private var isInText = false

    init(styles: WordStyles) {
        self.styles = styles
    }

    func parser(
        _ parser: XMLParser, didStartElement element: String, namespaceURI: String?,
        qualifiedName: String?, attributes: [String: String]
    ) {
        if skipDepth > 0 || Self.skipped.contains(element) {
            skipDepth += 1
            return
        }
        switch element {
        case "w:p": openParagraphs.append(OpenParagraph())
        case "w:pPr": editParagraph { $0.isInProperties = true }
        case "w:pStyle": editParagraph { $0.styleID = attributes["w:val"] }
        case "w:r": openRuns.append(OpenRun())
        case "w:rPr": if !isInParagraphProperties { editRun { $0.isInProperties = true } }
        case "w:t": isInText = true
        case "w:tab": append("\t")
        case "w:br", "w:cr": append("\n")
        case "w:noBreakHyphen": append("-")
        default:
            guard openRuns.last?.isInProperties == true else { return }
            editRun {
                if element == "w:rStyle" { $0.styleID = attributes["w:val"] }
                $0.direct.read(element, attributes)
            }
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        if isInText, skipDepth == 0 { append(string) }
    }

    func parser(
        _ parser: XMLParser, didEndElement element: String, namespaceURI: String?, qualifiedName: String?
    ) {
        if skipDepth > 0 {
            skipDepth -= 1
            return
        }
        switch element {
        case "w:t": isInText = false
        case "w:pPr": editParagraph { $0.isInProperties = false }
        case "w:rPr": if !isInParagraphProperties { editRun { $0.isInProperties = false } }
        case "w:r": closeRun()
        case "w:p": closeParagraph()
        default: break
        }
    }

    private var isInParagraphProperties: Bool { openParagraphs.last?.isInProperties == true }

    private func editParagraph(_ change: (inout OpenParagraph) -> Void) {
        guard !openParagraphs.isEmpty else { return }
        change(&openParagraphs[openParagraphs.count - 1])
    }

    private func editRun(_ change: (inout OpenRun) -> Void) {
        guard !openRuns.isEmpty else { return }
        change(&openRuns[openRuns.count - 1])
    }

    private func append(_ text: String) {
        guard !isInParagraphProperties else { return }
        editRun { $0.text += text }
    }

    private func closeRun() {
        guard let run = openRuns.popLast(), !run.text.isEmpty else { return }
        editParagraph { paragraph in
            let paragraphFormat =
                paragraph.styleID.flatMap { styles.formats[$0] } ?? styles.defaultParagraphFormat
            let characterFormat = run.styleID.flatMap { styles.formats[$0] } ?? RunFormat()
            let format = run.direct.over(characterFormat).over(paragraphFormat)
            let highlight = format.highlight.flatMap { $0.isEmpty ? nil : $0 }
            let new = CardRun(
                text: run.text, bold: format.bold ?? false, underline: format.underline ?? false,
                highlight: highlight, pointSize: format.pointSize)
            paragraph.runs = Self.joining(paragraph.runs, new)
        }
    }

    /// Word often splits one phrase into many runs with the same format.
    private static func joining(_ runs: [CardRun], _ new: CardRun) -> [CardRun] {
        guard let last = runs.last, last.bold == new.bold, last.underline == new.underline,
            last.highlight == new.highlight, last.pointSize == new.pointSize
        else { return runs + [new] }
        let joined = CardRun(
            text: last.text + new.text, bold: last.bold, underline: last.underline,
            highlight: last.highlight, pointSize: last.pointSize)
        return runs.dropLast() + [joined]
    }

    private func closeParagraph() {
        guard let paragraph = openParagraphs.popLast() else { return }
        paragraphs.append(
            WordParagraph(
                headingLevel: paragraph.styleID.flatMap { styles.headingLevels[$0] },
                runs: paragraph.runs))
    }
}
