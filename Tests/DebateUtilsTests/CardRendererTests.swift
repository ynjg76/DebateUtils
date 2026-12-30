import AppKit
import EvidenceIndex
import Testing

@testable import DebateUtils

private func attributes(of text: String, in string: NSAttributedString) -> [NSAttributedString.Key: Any] {
    string.attributes(at: (string.string as NSString).range(of: text).location, effectiveRange: nil)
}

@Test func rendererKeepsFormatting() {
    let read = CardRun(text: "read this", bold: true, underline: true, highlight: "cyan", pointSize: 12)
    let small = CardRun(text: " and skip this", bold: false, underline: false, highlight: nil, pointSize: 7.5)
    let shaded = CardRun(text: "pink", bold: false, underline: false, highlight: "FF93C9", pointSize: nil)
    let card = Card(id: "1", tag: "The tag", sections: [], filePath: "/f.docx", paragraphs: [[read, small], [shaded]])
    let text = CardRenderer.attributedString(for: card)
    #expect(text.string == "The tag\nread this and skip this\npink")

    let first = attributes(of: "read this", in: text)
    let font = first[.font] as? NSFont
    #expect(font?.pointSize == 12)
    #expect(font?.fontDescriptor.symbolicTraits.contains(.bold) == true)
    #expect(first[.underlineStyle] as? Int == NSUnderlineStyle.single.rawValue)
    #expect(first[.backgroundColor] as? NSColor == NSColor(srgbRed: 0, green: 1, blue: 1, alpha: 1))
    // Highlighted text must stay readable in dark mode.
    #expect(first[.foregroundColor] as? NSColor == .black)

    let second = attributes(of: "skip", in: text)
    #expect((second[.font] as? NSFont)?.pointSize == 7.5)
    #expect(second[.backgroundColor] == nil && second[.underlineStyle] == nil)

    let pink = attributes(of: "pink", in: text)[.backgroundColor] as? NSColor
    #expect(pink.map { [$0.redComponent, $0.greenComponent, $0.blueComponent].map { Int(($0 * 255).rounded()) } }
        == [0xFF, 0x93, 0xC9])
}

@Test func darkHighlightsUseWhiteText() {
    let run = CardRun(text: "dark", bold: false, underline: false, highlight: "darkBlue", pointSize: nil)
    let card = Card(id: "1", tag: "", sections: [], filePath: "/f.docx", paragraphs: [[run]])
    #expect(attributes(of: "dark", in: CardRenderer.attributedString(for: card))[.foregroundColor] as? NSColor == .white)
}
