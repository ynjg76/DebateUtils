import Foundation

/// A stretch of text with one format.
public struct CardRun: Codable, Hashable, Sendable {
    public let text: String
    public let bold: Bool
    public let underline: Bool
    /// A Word highlight name such as "cyan", or a hex fill such as "FF93C9".
    public let highlight: String?
    public let pointSize: Double?

    public init(text: String, bold: Bool, underline: Bool, highlight: String?, pointSize: Double?) {
        self.text = text
        self.bold = bold
        self.underline = underline
        self.highlight = highlight
        self.pointSize = pointSize
    }
}

/// A piece of evidence: a tag and the text under it.
public struct Card: Codable, Hashable, Identifiable, Sendable {
    /// The file path and the card's position in the file.
    public let id: String
    /// Empty when the text has no tag.
    public let tag: String
    public let sections: [String]
    public let filePath: String
    public let paragraphs: [[CardRun]]

    public init(id: String, tag: String, sections: [String], filePath: String, paragraphs: [[CardRun]]) {
        self.id = id
        self.tag = tag
        self.sections = sections
        self.filePath = filePath
        self.paragraphs = paragraphs
    }

    public var fileName: String {
        URL(fileURLWithPath: filePath).deletingPathExtension().lastPathComponent
    }

    public var plainText: String {
        paragraphs.map { $0.map(\.text).joined() }.joined(separator: "\n")
    }
}
