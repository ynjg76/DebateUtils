/// Undo and redo for any value.
public struct History<State: Equatable & Sendable>: Sendable {
    public let current: State
    private let past: [State]
    private let future: [State]
    private let limit: Int

    public init(_ state: State, limit: Int = 200) {
        self.init(current: state, past: [], future: [], limit: limit)
    }

    private init(current: State, past: [State], future: [State], limit: Int) {
        self.current = current
        self.past = past
        self.future = future
        self.limit = limit
    }

    public func pushing(_ state: State) -> History {
        guard state != current else { return self }
        return History(
            current: state, past: Array((past + [current]).suffix(limit)), future: [], limit: limit)
    }

    public func undone() -> History {
        guard let previous = past.last else { return self }
        return History(
            current: previous, past: past.dropLast(), future: future + [current], limit: limit)
    }

    public func redone() -> History {
        guard let next = future.last else { return self }
        return History(
            current: next, past: past + [current], future: future.dropLast(), limit: limit)
    }
}
