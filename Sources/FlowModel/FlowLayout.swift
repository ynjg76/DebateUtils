import Foundation

extension FlowSheet {
    /// The row of each argument. An argument shares a row with its first
    /// answer and is as tall as all its answers together.
    public func rows() -> [UUID: Int] {
        let children = Dictionary(grouping: arguments, by: \.parent)
        var rows: [UUID: Int] = [:]
        func place(_ argument: Argument, at row: Int) -> Int {
            rows[argument.id] = row
            let end = (children[argument.id] ?? []).reduce(row) { place($1, at: $0) }
            return max(end, row + 1)
        }
        _ = (children[nil] ?? []).reduce(0) { place($1, at: $0) }
        return rows
    }
}
