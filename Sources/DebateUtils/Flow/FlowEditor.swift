import AppKit
import FlowModel

/// The text view for the selected argument. Turns keys into flow commands.
@MainActor
final class FlowEditor: NSTextView, NSTextViewDelegate {
    private weak var flow: FlowController?
    private var escape: () -> Void = {}

    func configure(font: NSFont, inset: NSSize, flow: FlowController, escape: @escaping () -> Void) {
        self.flow = flow
        self.escape = escape
        self.font = font
        textContainerInset = inset
        textContainer?.lineFragmentPadding = 0
        textContainer?.widthTracksTextView = true
        isVerticallyResizable = false
        drawsBackground = false
        isRichText = false
        // The flow keeps its own history.
        allowsUndo = false
        // Shorthand is not a spelling mistake.
        isAutomaticSpellingCorrectionEnabled = false
        isAutomaticTextReplacementEnabled = false
        isAutomaticQuoteSubstitutionEnabled = false
        isAutomaticDashSubstitutionEnabled = false
        isAutomaticTextCompletionEnabled = false
        isContinuousSpellCheckingEnabled = false
        inlinePredictionType = .no
        delegate = self
    }

    func show(_ argument: Argument?, ink: NSColor, isNew: Bool) {
        let text = argument?.text ?? ""
        textColor = ink
        insertionPointColor = ink
        // Replacing the text would end a character still being composed.
        if string != text, isNew || !hasMarkedText() { string = text }
        guard isNew else { return }
        setSelectedRange(NSRange(location: (text as NSString).length, length: 0))
        // Without this, the first move after launch can keep showing the old text.
        needsDisplay = true
    }

    func textDidChange(_ notification: Notification) {
        flow?.typed(string)
    }

    func textView(_ textView: NSTextView, doCommandBy command: Selector) -> Bool {
        guard let flow, let action = action(for: command) else { return false }
        action(flow)
        return true
    }

    private func action(for command: Selector) -> ((FlowController) -> Void)? {
        let caret = selectedRange()
        let atStart = caret.length == 0 && caret.location == 0
        let atEnd = caret.length == 0 && caret.location == (string as NSString).length
        switch command {
        case #selector(insertNewline(_:)): return { $0.perform(.newBelow) }
        case #selector(insertTab(_:)): return { $0.perform(.answer) }
        case #selector(insertBacktab(_:)): return { $0.perform(.back) }
        case #selector(deleteToBeginningOfLine(_:)): return { $0.perform(.delete) }
        case #selector(deleteBackward(_:)) where string.isEmpty: return { $0.deleteEmpty() }
        case #selector(moveUp(_:)) where isOnLine(of: 0): return { $0.perform(.up) }
        case #selector(moveDown(_:)) where isOnLine(of: Int.max): return { $0.perform(.down) }
        case #selector(moveLeft(_:)) where atStart: return { $0.perform(.left) }
        case #selector(moveRight(_:)) where atEnd: return { $0.perform(.right) }
        case #selector(cancelOperation(_:)), #selector(complete(_:)): return { [escape] _ in escape() }
        default: return nil
        }
    }

    /// Whether the cursor is on the same line as another position in the text.
    private func isOnLine(of position: Int) -> Bool {
        let length = (string as NSString).length
        guard length > 0, let layoutManager else { return true }
        func top(_ index: Int) -> CGFloat {
            let glyph = layoutManager.glyphIndexForCharacter(at: min(index, length - 1))
            return layoutManager.lineFragmentRect(forGlyphAt: glyph, effectiveRange: nil).minY
        }
        return top(selectedRange().location) == top(position)
    }
}
