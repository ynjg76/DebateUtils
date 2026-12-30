import AppKit
import EvidenceIndex
import SwiftUI

/// A full card, opened over the flow. Escape closes it.
struct CardView: View {
    let card: Card
    let close: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text(([card.fileName] + card.sections).joined(separator: "  \u{203A}  "))
                    .font(.callout).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                    .help(card.filePath)
                Spacer()
                Button("Done", action: close).keyboardShortcut(.cancelAction)
            }
            .padding(.horizontal, 20).padding(.vertical, 12)
            Divider()
            if card.paragraphs.isEmpty {
                ContentUnavailableView(
                    card.tag, systemImage: "text.badge.xmark",
                    description: Text("This tag has no card text under it in \(card.fileName)."))
            } else {
                CardText(card: card)
            }
        }
        .frame(minWidth: 620, idealWidth: 760, minHeight: 440, idealHeight: 640)
    }
}

private struct CardText: NSViewRepresentable {
    let card: Card

    func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSTextView.scrollableTextView()
        guard let text = scroll.documentView as? NSTextView else { return scroll }
        text.isEditable = false
        text.isRichText = true
        text.textContainerInset = NSSize(width: 20, height: 18)
        text.textStorage?.setAttributedString(CardRenderer.attributedString(for: card))
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {}
}
