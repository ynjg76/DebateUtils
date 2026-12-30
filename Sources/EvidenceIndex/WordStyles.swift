import Foundation

/// Formatting that may be unset, so that layers can be combined.
struct RunFormat {
    var bold: Bool?
    var underline: Bool?
    /// Empty means "explicitly none".
    var highlight: String?
    var pointSize: Double?

    /// This format, with gaps filled in from a lower layer.
    func over(_ base: RunFormat) -> RunFormat {
        RunFormat(
            bold: bold ?? base.bold, underline: underline ?? base.underline,
            highlight: highlight ?? base.highlight, pointSize: pointSize ?? base.pointSize)
    }

    /// Reads one property from inside `w:rPr`.
    mutating func read(_ element: String, _ attributes: [String: String]) {
        let value = attributes["w:val"]
        switch element {
        case "w:b":
            bold = !["0", "false", "off", "none"].contains(value)
        case "w:u":
            if let value { underline = value != "none" }
        case "w:highlight":
            if let value { highlight = value == "none" ? "" : value }
        case "w:shd":
            guard highlight == nil, let fill = attributes["w:fill"] else { return }
            highlight = ["auto", "FFFFFF"].contains(fill) ? "" : fill
        case "w:sz":
            pointSize = value.flatMap(Double.init).map { $0 / 2 }
        default:
            break
        }
    }
}

/// The parts of `styles.xml` that affect how cards look and nest.
struct WordStyles {
    struct Style {
        var name = ""
        var basedOn: String?
        var format = RunFormat()
    }

    private(set) var formats: [String: RunFormat] = [:]
    private(set) var headingLevels: [String: Int] = [:]
    private(set) var defaultParagraphFormat = RunFormat()

    init() {}

    init(xml: Data) throws {
        let reader = StylesParser()
        let parser = XMLParser(data: xml)
        parser.delegate = reader
        guard parser.parse() else { throw DocxError.damaged }
        for id in reader.styles.keys {
            formats[id] = Self.resolve(id, in: reader.styles).over(reader.documentDefaults)
        }
        headingLevels = reader.styles.compactMapValues { Self.headingLevel($0.name) }
        defaultParagraphFormat =
            reader.defaultParagraphStyle.flatMap { formats[$0] } ?? reader.documentDefaults
        // Character styles must not carry document defaults over a paragraph style.
        for id in reader.characterStyles {
            formats[id] = Self.resolve(id, in: reader.styles)
        }
    }

    private static func resolve(_ id: String, in styles: [String: Style]) -> RunFormat {
        var format = RunFormat()
        var seen: Set<String> = []
        var next: String? = id
        while let current = next, let style = styles[current], seen.insert(current).inserted {
            format = format.over(style.format)
            next = style.basedOn
        }
        return format
    }

    private static func headingLevel(_ name: String) -> Int? {
        let name = name.lowercased()
        guard name.hasPrefix("heading ") else { return nil }
        return name.dropFirst("heading ".count).first?.wholeNumberValue
    }
}

private final class StylesParser: NSObject, XMLParserDelegate {
    var styles: [String: WordStyles.Style] = [:]
    var characterStyles: Set<String> = []
    var defaultParagraphStyle: String?
    var documentDefaults = RunFormat()
    private var id: String?
    private var isInRunProperties = false
    private var isInDefaults = false

    func parser(
        _ parser: XMLParser, didStartElement element: String, namespaceURI: String?,
        qualifiedName: String?, attributes: [String: String]
    ) {
        switch element {
        case "w:style":
            guard let styleID = attributes["w:styleId"] else { return }
            id = styleID
            styles[styleID] = WordStyles.Style()
            if attributes["w:type"] == "character" { characterStyles.insert(styleID) }
            if attributes["w:type"] == "paragraph", ["1", "true"].contains(attributes["w:default"]) {
                defaultParagraphStyle = styleID
            }
        case "w:rPrDefault": isInDefaults = true
        case "w:rPr": isInRunProperties = true
        case "w:name": if let id { styles[id]?.name = attributes["w:val"] ?? "" }
        case "w:basedOn": if let id { styles[id]?.basedOn = attributes["w:val"] }
        default:
            guard isInRunProperties else { return }
            if isInDefaults {
                documentDefaults.read(element, attributes)
            } else if let id {
                styles[id]?.format.read(element, attributes)
            }
        }
    }

    func parser(
        _ parser: XMLParser, didEndElement element: String, namespaceURI: String?, qualifiedName: String?
    ) {
        switch element {
        case "w:style": id = nil
        case "w:rPrDefault": isInDefaults = false
        case "w:rPr": isInRunProperties = false
        default: break
        }
    }
}
