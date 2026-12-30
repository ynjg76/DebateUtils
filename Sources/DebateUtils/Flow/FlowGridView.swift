import AppKit
import SwiftUI

/// The flow, drawn with AppKit for full control of the keyboard.
struct FlowGridView: NSViewRepresentable {
    let flow: FlowController
    let content: FlowCanvas.Content
    /// Returns the keyboard to the flow each time this changes.
    let focusRequest: Int
    let openCard: () -> Void
    let escape: () -> Void

    func makeNSView(context: Context) -> NSScrollView {
        let scroll = FlowScrollView()
        scroll.hasVerticalScroller = true
        scroll.hasHorizontalScroller = true
        scroll.autohidesScrollers = true
        FlowCanvas(flow: flow, openCard: openCard, escape: escape).attach(to: scroll)
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        (scroll.documentView as? FlowCanvas)?.show(content, focusRequest: focusRequest)
    }
}

private final class FlowScrollView: NSScrollView {
    override func setFrameSize(_ size: NSSize) {
        super.setFrameSize(size)
        (documentView as? FlowCanvas)?.relayout()
    }
}
