import AppKit
import SwiftUI

/// A text field that sends its navigation keys to the list below it.
struct SearchField: NSViewRepresentable {
    enum Key { case up, down, enter, commandEnter, escape }

    @Binding var text: String
    /// Selects the text and takes the keyboard each time this changes.
    let focusRequest: Int
    let onKey: (Key) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> NSTextField {
        let field = Field()
        field.delegate = context.coordinator
        field.onCommandEnter = { [coordinator = context.coordinator] in coordinator.parent.onKey(.commandEnter) }
        field.placeholderString = "Search your blocks"
        field.font = .systemFont(ofSize: 15)
        field.isBordered = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.cell?.isScrollable = true
        field.setAccessibilityLabel("Search your blocks")
        return field
    }

    func updateNSView(_ field: NSTextField, context: Context) {
        context.coordinator.parent = self
        if field.stringValue != text { field.stringValue = text }
        guard context.coordinator.focusRequest != focusRequest else { return }
        context.coordinator.focusRequest = focusRequest
        // The field may not be in a window until this update finishes.
        DispatchQueue.main.async { field.window?.makeFirstResponder(field) }
    }

    @MainActor
    final class Coordinator: NSObject, NSTextFieldDelegate {
        var parent: SearchField
        var focusRequest = -1

        init(_ parent: SearchField) { self.parent = parent }

        func controlTextDidChange(_ notification: Notification) {
            guard let field = notification.object as? NSTextField else { return }
            parent.text = field.stringValue
        }

        func control(_ control: NSControl, textView: NSTextView, doCommandBy command: Selector) -> Bool {
            switch command {
            case #selector(NSResponder.moveUp(_:)): parent.onKey(.up)
            case #selector(NSResponder.moveDown(_:)): parent.onKey(.down)
            case #selector(NSResponder.insertNewline(_:)): parent.onKey(.enter)
            case #selector(NSResponder.cancelOperation(_:)): parent.onKey(.escape)
            default: return false
            }
            return true
        }
    }

    private final class Field: NSTextField {
        var onCommandEnter: () -> Void = {}

        override func performKeyEquivalent(with event: NSEvent) -> Bool {
            let isReturn = event.keyCode == 36 || event.keyCode == 76
            guard isReturn, event.modifierFlags.contains(.command), currentEditor() != nil else {
                return super.performKeyEquivalent(with: event)
            }
            onCommandEnter()
            return true
        }
    }
}
