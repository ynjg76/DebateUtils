import AppKit
import DebateFormats
import EvidenceIndex
import Foundation
import Testing

@testable import DebateUtils

/// The real grid in an off-screen window, driven by key events.
@MainActor private final class Keyboard {
    let flow: FlowController
    let window: NSWindow
    private let scroll = NSScrollView(frame: NSRect(x: 0, y: 0, width: 800, height: 400))
    private let canvas: FlowCanvas
    private(set) var escapes = 0

    init(_ event: DebateEvent = .lincolnDouglas, flow existing: FlowController? = nil) {
        _ = NSApplication.shared
        flow = existing ?? makeFlow(event)
        window = NSWindow(contentRect: scroll.frame, styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        var onEscape: () -> Void = {}
        canvas = FlowCanvas(flow: flow, openCard: {}, escape: { onEscape() })
        window.contentView = scroll
        canvas.attach(to: scroll)
        onEscape = { [weak self] in self?.escapes += 1 }
        update()
        window.makeFirstResponder(editor)
    }

    var editor: NSTextView { canvas.subviews.compactMap { $0 as? NSTextView }[0] }

    func update() {
        canvas.show(.init(sheet: flow.sheet, selection: flow.selection, unanswered: []), focusRequest: 0)
    }

    func press(_ characters: String, code: UInt16, flags: NSEvent.ModifierFlags = []) {
        let event = NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: flags, timestamp: 0, windowNumber: window.windowNumber,
            context: nil, characters: characters, charactersIgnoringModifiers: characters, isARepeat: false,
            keyCode: code)!
        editor.keyDown(with: event)
        update()
    }

    func type(_ text: String) {
        editor.insertText(text, replacementRange: editor.selectedRange())
        update()
    }

    func enter() { press("\r", code: 36) }
    func tab() { press("\t", code: 48) }
    func backTab() { press("\u{19}", code: 48, flags: .shift) }
    func arrow(_ key: Int, code: UInt16) {
        press(String(UnicodeScalar(key)!), code: code, flags: [.function, .numericPad])
    }
}

/// Japanese, Korean, and accented letters are composed before they are entered,
/// while the clocks keep redrawing the flow.
@MainActor @Test func redrawingKeepsTextBeingComposed() {
    let keys = Keyboard()
    keys.type("war ")
    let end = NSRange(location: NSNotFound, length: 0)
    keys.editor.setMarkedText("\u{314e}", selectedRange: NSRange(location: 1, length: 0), replacementRange: end)
    keys.update()
    #expect(keys.editor.hasMarkedText())
    keys.editor.insertText("\u{d55c}", replacementRange: end)
    keys.update()
    #expect(keys.flow.outline == ["0:war \u{d55c}"])
}

@MainActor @Test func keysDriveTheFlow() {
    let keys = Keyboard()
    keys.type("C1")
    keys.tab()
    keys.type("No link")
    keys.backTab()
    keys.enter()
    keys.type("C2")
    #expect(keys.flow.outline == ["0:C1", "0:C2", "1:No link"])
    keys.arrow(NSUpArrowFunctionKey, code: 126)
    #expect(keys.flow.selected?.text == "C1")
    #expect(keys.editor.string == "C1")
    keys.arrow(NSRightArrowFunctionKey, code: 124)
    #expect(keys.flow.selected?.text == "No link")
    keys.press("\u{1b}", code: 53)
    #expect(keys.escapes == 1)
}

@MainActor @Test func backspaceEditsTextThenRemovesTheEmptyArgument() {
    let keys = Keyboard()
    keys.type("C1")
    keys.enter()
    keys.type("X")
    keys.press("\u{7f}", code: 51)
    #expect(keys.flow.outline == ["0:C1", "0:"])
    keys.press("\u{7f}", code: 51)
    #expect(keys.flow.outline == ["0:C1"])
    #expect(keys.editor.string == "C1")
}

@MainActor @Test func fortyArgumentsStayFast() {
    let keys = Keyboard(.policy)
    for index in 0..<40 {
        keys.type("Argument \(index) with enough words to wrap onto a second line")
        if index % 2 == 0 { keys.tab() } else { keys.backTab(); keys.enter() }
    }
    #expect(keys.flow.sheet.arguments.filter { !$0.isBlank }.count == 40)
    let start = ContinuousClock.now
    for letter in "a quick note typed at speed" { keys.type(String(letter)) }
    let each = (ContinuousClock.now - start) / 27
    #expect(each < .milliseconds(16), "A keystroke took \(each)")
}

@MainActor @Test func drawingStaysInsideTheGrid() {
    let keys = Keyboard()
    let canvas = keys.editor.superview!
    #expect(canvas.clipsToBounds)
    // The column titles must not slide over the block panel.
    #expect(keys.window.contentView!.clipsToBounds)
    let floating = keys.window.contentView!.subviews.flatMap { [$0] + $0.subviews }
    #expect(floating.contains { String(describing: Swift.type(of: $0)).contains("FlowHeader") && $0.clipsToBounds })
}

/// The first move in a restored round once kept showing the previous text.
@MainActor @Test func selectingAnotherArgumentRedrawsItsText() throws {
    let restored = makeFlow()
    restored.enter("C1 aaaa", .newBelow)
    restored.typed("C2 bbbb")
    let keys = Keyboard(flow: restored)
    keys.window.contentView!.wantsLayer = true
    keys.flow.select(keys.flow.sheet.arguments[1].id)
    keys.update()
    keys.window.display()
    keys.flow.select(keys.flow.sheet.arguments[0].id)
    keys.update()
    keys.window.displayIfNeeded()
    let shown = try pixels(of: keys.editor)
    keys.editor.needsDisplay = true
    keys.window.displayIfNeeded()
    #expect(shown == (try pixels(of: keys.editor)))
    #expect(Set(shown).count > 1, "Nothing was drawn, so this test proves nothing")
}

/// What the view's layer currently shows, without asking it to draw again.
@MainActor private func pixels(of view: NSView) throws -> Data {
    let layer = try #require(view.layer)
    let size = view.bounds.size
    let bitmap = try #require(NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: Int(size.width), pixelsHigh: Int(size.height), bitsPerSample: 8,
        samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0,
        bitsPerPixel: 0))
    let context = try #require(NSGraphicsContext(bitmapImageRep: bitmap))
    layer.render(in: context.cgContext)
    return Data(bytes: try #require(bitmap.bitmapData), count: bitmap.bytesPerRow * bitmap.pixelsHigh)
}
