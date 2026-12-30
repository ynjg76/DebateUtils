import AppKit
import DebateFormats
import FlowModel

/// Draws a sheet and places one text view over the selected argument.
@MainActor
final class FlowCanvas: NSView {
    @MainActor private enum Metrics {
        static let font = NSFont.systemFont(ofSize: 13)
        static let inset = NSSize(width: 9, height: 6)
        static let icon: CGFloat = 14
        static let header: CGFloat = 28
        /// Room below the last argument to click in.
        static let bottom: CGFloat = 160
    }

    struct Content: Equatable {
        let sheet: FlowSheet
        let selection: UUID?
        let unanswered: Set<UUID>
    }

    private let flow: FlowController
    private let openCard: () -> Void
    private let editor = FlowEditor(usingTextLayoutManager: false)
    private let header = FlowHeader()
    private var content: Content?
    private var grid: GridLayout?
    private var measured: [MeasureKey: CGFloat] = [:]
    private var focusRequest = -1

    private struct MeasureKey: Hashable {
        let text: String
        let width: CGFloat
    }

    init(flow: FlowController, openCard: @escaping () -> Void, escape: @escaping () -> Void) {
        self.flow = flow
        self.openCard = openCard
        super.init(frame: .zero)
        editor.configure(font: Metrics.font, inset: Metrics.inset, flow: flow, escape: escape)
        // Views can otherwise paint over their neighbors.
        clipsToBounds = true
        header.clipsToBounds = true
        addSubview(editor)
        setAccessibilityRole(.group)
        setAccessibilityLabel("Flow")
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("Not used") }

    override var isFlipped: Bool { true }

    func attach(to scroll: NSScrollView) {
        scroll.clipsToBounds = true
        scroll.documentView = self
        scroll.addFloatingSubview(header, for: .vertical)
    }

    func show(_ new: Content, focusRequest: Int) {
        let old = content
        content = new
        if old != new { relayout() }
        let argument = new.selection.flatMap(new.sheet.argument)
        editor.show(argument, ink: argument.map { ink(for: $0) } ?? .textColor, isNew: old?.selection != new.selection)
        if old?.selection != new.selection || old?.sheet.id != new.sheet.id { revealSelection() }
        guard self.focusRequest != focusRequest else { return }
        self.focusRequest = focusRequest
        // The view may not be in a window until this update finishes.
        DispatchQueue.main.async { [editor] in editor.window?.makeFirstResponder(editor) }
    }

    func relayout() {
        guard let content, let clip = enclosingScrollView?.contentView else { return }
        let grid = GridLayout(sheet: content.sheet, width: clip.bounds.width, measure: height)
        self.grid = grid
        let width = grid.columnWidth * CGFloat(content.sheet.columns.count)
        let size = NSSize(
            width: width, height: max(clip.bounds.height, grid.height + Metrics.header + Metrics.bottom))
        if frame.size != size { setFrameSize(size) }
        header.show(content.sheet.columns, width: grid.columnWidth, height: Metrics.header)
        if let cell = content.selection.flatMap(cell) {
            editor.isHidden = false
            let icon = content.selection.flatMap(content.sheet.argument)?.cardID == nil ? 0 : Metrics.icon
            editor.frame = NSRect(x: cell.minX, y: cell.minY, width: cell.width - icon, height: cell.height)
        } else {
            editor.isHidden = true
        }
        needsDisplay = true
    }

    private func cell(_ id: UUID) -> NSRect? {
        grid?.frames[id]?.offsetBy(dx: 0, dy: Metrics.header)
    }

    private func height(of argument: Argument, columnWidth: CGFloat) -> CGFloat {
        let icon = argument.cardID == nil ? 0 : Metrics.icon
        let key = MeasureKey(text: argument.text, width: columnWidth - 2 * Metrics.inset.width - icon)
        if let known = measured[key] { return known }
        // An empty line still needs its full height for the cursor.
        let text = argument.text.isEmpty || argument.text.hasSuffix("\n") ? argument.text + " " : argument.text
        let bounds = (text as NSString).boundingRect(
            with: NSSize(width: key.width, height: .greatestFiniteMagnitude),
            options: .usesLineFragmentOrigin, attributes: [.font: Metrics.font])
        let height = ceil(bounds.height) + 2 * Metrics.inset.height
        if measured.count > 5000 { measured = [:] }
        measured[key] = height
        return height
    }

    private func ink(for argument: Argument) -> NSColor {
        guard let columns = content?.sheet.columns, columns.indices.contains(argument.column) else { return .textColor }
        return Theme.ink(columns[argument.column].team)
    }

    private func revealSelection() {
        guard let cell = content?.selection.flatMap(cell) else { return }
        // Keep the argument clear of the floating column titles.
        scrollToVisible(NSRect(
            x: cell.minX, y: cell.minY - Metrics.header, width: cell.width,
            height: min(cell.height + Metrics.header, visibleRect.height)))
    }

    // MARK: Drawing

    override func draw(_ dirtyRect: NSRect) {
        NSColor.textBackgroundColor.setFill()
        dirtyRect.fill()
        guard let content, let grid else { return }
        drawColumns(content.sheet.columns, width: grid.columnWidth, in: dirtyRect)
        for argument in content.sheet.arguments {
            guard let cell = cell(argument.id) else { continue }
            if argument.parent == nil {
                NSColor.separatorColor.setFill()
                NSRect(x: 0, y: cell.maxY - 1, width: bounds.width, height: 1).fill()
            }
            guard dirtyRect.intersects(cell.insetBy(dx: -cell.width, dy: 0)) else { continue }
            if argument.id == content.selection { drawSelection(cell) } else { drawText(of: argument, in: cell) }
            if argument.cardID != nil { drawIcon(in: iconFrame(cell), color: ink(for: argument)) }
            if content.unanswered.contains(argument.id) { drawMark(beside: cell) }
        }
    }

    private func drawColumns(_ columns: [SheetColumn], width: CGFloat, in dirtyRect: NSRect) {
        for index in columns.indices {
            let column = NSRect(x: CGFloat(index) * width, y: 0, width: width, height: bounds.height)
            Theme.ink(columns[index].team).withAlphaComponent(0.035).setFill()
            column.intersection(dirtyRect).fill()
            NSColor.separatorColor.setFill()
            if index > 0 { NSRect(x: column.minX, y: 0, width: 1, height: bounds.height).fill() }
        }
    }

    private func drawSelection(_ cell: NSRect) {
        NSColor.controlAccentColor.withAlphaComponent(0.12).setFill()
        cell.fill()
        NSColor.controlAccentColor.setFill()
        NSRect(x: cell.minX, y: cell.minY, width: 3, height: cell.height).fill()
    }

    private func drawText(of argument: Argument, in cell: NSRect) {
        let icon = argument.cardID == nil ? 0 : Metrics.icon
        let area = NSRect(
            x: cell.minX + Metrics.inset.width, y: cell.minY + Metrics.inset.height,
            width: cell.width - 2 * Metrics.inset.width - icon, height: cell.height)
        (argument.text as NSString).draw(
            with: area, options: .usesLineFragmentOrigin,
            attributes: [.font: Metrics.font, .foregroundColor: ink(for: argument)])
    }

    private func iconFrame(_ cell: NSRect) -> NSRect {
        NSRect(
            x: cell.maxX - Metrics.icon - 5, y: cell.minY + Metrics.inset.height + 1,
            width: Metrics.icon, height: Metrics.icon)
    }

    private func drawIcon(in frame: NSRect, color: NSColor) {
        let style = NSImage.SymbolConfiguration(pointSize: 11, weight: .regular)
            .applying(.init(paletteColors: [color]))
        NSImage(systemSymbolName: "doc.text", accessibilityDescription: nil)?
            .withSymbolConfiguration(style)?.draw(in: frame)
    }

    private func drawMark(beside cell: NSRect) {
        let mark = NSAttributedString(string: "\u{26A0}\u{FE0E} No answer", attributes: [
            .font: NSFont.systemFont(ofSize: 12, weight: .semibold), .foregroundColor: Theme.alertColor,
        ])
        mark.draw(at: NSPoint(x: cell.maxX + Metrics.inset.width, y: cell.minY + Metrics.inset.height))
    }

    // MARK: Mouse

    override func mouseDown(with event: NSEvent) {
        guard let content, let grid else { return }
        let point = convert(event.locationInWindow, from: nil)
        window?.makeFirstResponder(editor)
        if let hit = content.sheet.arguments.first(where: { cell($0.id)?.contains(point) == true }) {
            flow.select(hit.id)
            if hit.cardID != nil, let cell = cell(hit.id), iconFrame(cell).insetBy(dx: -4, dy: -4).contains(point) {
                openCard()
            }
            return
        }
        // An empty space beside an argument is where its answer goes.
        let left = NSPoint(x: point.x - grid.columnWidth, y: point.y)
        if let target = content.sheet.arguments.first(where: { cell($0.id)?.contains(left) == true && !$0.isBlank }) {
            flow.select(target.id)
            flow.perform(.answer)
        } else {
            flow.begin(column: Int(point.x / grid.columnWidth))
        }
    }

    // MARK: Accessibility

    override func accessibilityChildren() -> [Any]? {
        guard let content else { return [editor] }
        let others = content.sheet.arguments.filter { $0.id != content.selection }.map { argument in
            let element = ArgumentElement { [flow] in flow.select(argument.id) }
            element.setAccessibilityParent(self)
            element.setAccessibilityRole(.button)
            element.setAccessibilityLabel(spokenLabel(for: argument, in: content))
            let cell = cell(argument.id) ?? .zero
            element.setAccessibilityFrameInParentSpace(NSRect(
                x: cell.minX, y: bounds.height - cell.maxY, width: cell.width, height: cell.height))
            return element
        }
        let current = content.selection.flatMap(content.sheet.argument)
        editor.setAccessibilityLabel(current.map { spokenLabel(for: $0, in: content, withText: false) })
        return others + [editor]
    }

    private func spokenLabel(for argument: Argument, in content: Content, withText: Bool = true) -> String {
        let parent = argument.parent.flatMap(content.sheet.argument)
        return [
            content.sheet.columns[argument.column].title,
            withText ? argument.text : nil,
            parent.map { "answers \($0.text)" },
            argument.cardID == nil ? nil : "has a card",
            content.unanswered.contains(argument.id) ? "no answer" : nil,
        ].compactMap { $0 }.joined(separator: ", ")
    }
}

private final class ArgumentElement: NSAccessibilityElement {
    private let onPress: @MainActor () -> Void

    init(onPress: @escaping @MainActor () -> Void) {
        self.onPress = onPress
        super.init()
    }

    override func accessibilityPerformPress() -> Bool {
        let press = onPress
        MainActor.assumeIsolated { press() }
        return true
    }
}

/// The speech names, which stay in view while the flow scrolls.
private final class FlowHeader: NSView {
    private var columns: [SheetColumn] = []
    private var columnWidth: CGFloat = 0

    override var isFlipped: Bool { true }

    func show(_ columns: [SheetColumn], width: CGFloat, height: CGFloat) {
        let frame = NSRect(x: 0, y: 0, width: width * CGFloat(columns.count), height: height)
        guard columns != self.columns || width != columnWidth || frame != self.frame else { return }
        self.columns = columns
        columnWidth = width
        self.frame = frame
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.windowBackgroundColor.setFill()
        dirtyRect.fill()
        let style = NSMutableParagraphStyle()
        style.lineBreakMode = .byTruncatingTail
        for (index, column) in columns.enumerated() {
            let area = NSRect(x: CGFloat(index) * columnWidth + 9, y: 6, width: columnWidth - 14, height: 18)
            (column.title as NSString).draw(in: area, withAttributes: [
                .font: NSFont.systemFont(ofSize: 12, weight: .semibold),
                .foregroundColor: Theme.ink(column.team), .paragraphStyle: style,
            ])
        }
        NSColor.separatorColor.setFill()
        NSRect(x: 0, y: bounds.maxY - 1, width: bounds.width, height: 1).fill()
    }
}
