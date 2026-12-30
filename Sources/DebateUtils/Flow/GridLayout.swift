import FlowModel
import Foundation

/// Where each argument sits on a sheet.
struct GridLayout {
    static let minimumColumnWidth: CGFloat = 150
    static let minimumRowHeight: CGFloat = 20

    let columnWidth: CGFloat
    let frames: [UUID: CGRect]
    let height: CGFloat

    /// `measure` gives the height an argument needs at a column width.
    init(sheet: FlowSheet, width: CGFloat, measure: (Argument, CGFloat) -> CGFloat) {
        let columnWidth = max(Self.minimumColumnWidth, width / CGFloat(max(1, sheet.columns.count)))
        let spans = sheet.rowSpans()
        var heights = Array(repeating: Self.minimumRowHeight, count: spans.values.map(\.upperBound).max() ?? 0)
        // Single rows first, so a tall argument only adds what its answers leave short.
        let ordered = sheet.arguments.compactMap { argument in spans[argument.id].map { (argument, $0) } }
            .sorted { $0.1.count < $1.1.count }
        for (argument, span) in ordered {
            let missing = measure(argument, columnWidth) - heights[span].reduce(0, +)
            if missing > 0 { heights[span.upperBound - 1] += missing }
        }
        let tops = heights.reduce(into: [CGFloat(0)]) { $0.append($0[$0.count - 1] + $1) }
        self.columnWidth = columnWidth
        height = tops[tops.count - 1]
        frames = Dictionary(uniqueKeysWithValues: ordered.map { argument, span in
            (argument.id, CGRect(
                x: CGFloat(argument.column) * columnWidth, y: tops[span.lowerBound],
                width: columnWidth, height: tops[span.upperBound] - tops[span.lowerBound]))
        })
    }
}
