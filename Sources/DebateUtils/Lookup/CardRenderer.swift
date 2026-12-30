import AppKit
import EvidenceIndex

/// Draws a card with the formatting it has in Word.
enum CardRenderer {
    private static let defaultSize = 11.0
    private static let tagSize = 15.0

    static func attributedString(for card: Card) -> NSAttributedString {
        let text = NSMutableAttributedString()
        if !card.tag.isEmpty {
            text.append(NSAttributedString(
                string: card.tag,
                attributes: [
                    .font: NSFont.systemFont(ofSize: tagSize, weight: .bold),
                    .foregroundColor: NSColor.textColor,
                ]))
        }
        for paragraph in card.paragraphs {
            if text.length > 0 { text.append(NSAttributedString(string: "\n")) }
            for run in paragraph {
                text.append(NSAttributedString(string: run.text, attributes: attributes(for: run)))
            }
        }
        let spacing = NSMutableParagraphStyle()
        spacing.paragraphSpacing = 8
        spacing.lineHeightMultiple = 1.1
        text.addAttribute(.paragraphStyle, value: spacing, range: NSRange(location: 0, length: text.length))
        return text
    }

    private static func attributes(for run: CardRun) -> [NSAttributedString.Key: Any] {
        var attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: run.pointSize ?? defaultSize, weight: run.bold ? .bold : .regular),
            .foregroundColor: NSColor.textColor,
        ]
        if run.underline { attributes[.underlineStyle] = NSUnderlineStyle.single.rawValue }
        if let color = run.highlight.flatMap(color(named:)) {
            attributes[.backgroundColor] = color
            attributes[.foregroundColor] = isDark(color) ? NSColor.white : NSColor.black
        }
        return attributes
    }

    private static let highlights: [String: UInt32] = [
        "yellow": 0xFFFF00, "green": 0x00FF00, "cyan": 0x00FFFF, "magenta": 0xFF00FF,
        "blue": 0x0000FF, "red": 0xFF0000, "white": 0xFFFFFF, "black": 0x000000,
        "darkBlue": 0x000080, "darkCyan": 0x008080, "darkGreen": 0x008000, "darkMagenta": 0x800080,
        "darkRed": 0x800000, "darkYellow": 0x808000, "darkGray": 0x808080, "lightGray": 0xC0C0C0,
    ]

    private static func color(named name: String) -> NSColor? {
        guard let value = highlights[name] ?? UInt32(name, radix: 16) else { return nil }
        func part(_ shift: UInt32) -> CGFloat { CGFloat((value >> shift) & 0xFF) / 255 }
        return NSColor(srgbRed: part(16), green: part(8), blue: part(0), alpha: 1)
    }

    private static func isDark(_ color: NSColor) -> Bool {
        0.299 * color.redComponent + 0.587 * color.greenComponent + 0.114 * color.blueComponent < 0.45
    }
}
