import Foundation

extension FlowSheet {
    /// The first row of each argument.
    public func rows() -> [UUID: Int] {
        rowSpans().mapValues(\.lowerBound)
    }

    /// The rows each argument covers. An argument shares a row with its first
    /// answer and is as tall as all its answers together.
    public func rowSpans() -> [UUID: Range<Int>] {
        let children = Dictionary(grouping: arguments, by: \.parent)
        var spans: [UUID: Range<Int>] = [:]
        func place(_ argument: Argument, at row: Int) -> Int {
            let end = max(row + 1, (children[argument.id] ?? []).reduce(row) { place($1, at: $0) })
            spans[argument.id] = row..<end
            return end
        }
        _ = (children[nil] ?? []).reduce(0) { place($1, at: $0) }
        return spans
    }
}
