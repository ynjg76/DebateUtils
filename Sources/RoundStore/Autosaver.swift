import Foundation

/// Saves at a steady pace while changes arrive, without waiting for a pause.
/// A failed save is retried until it works.
@MainActor
public final class Autosaver {
    private let interval: Duration
    private let save: @Sendable (Round) async throws -> Void
    private let onError: (Error) -> Void
    private let onSave: () -> Void
    private var pending: Round?
    private var loop: Task<Void, Never>?
    private var writing: Task<Void, Never>?

    public init(
        interval: Duration = .milliseconds(500),
        save: @escaping @Sendable (Round) async throws -> Void,
        onError: @escaping (Error) -> Void,
        onSave: @escaping () -> Void = {}
    ) {
        self.interval = interval
        self.save = save
        self.onError = onError
        self.onSave = onSave
    }

    public func changed(_ round: Round) {
        pending = round
        guard loop == nil else { return }
        loop = Task {
            while pending != nil {
                try? await Task.sleep(for: interval)
                await write()
            }
            loop = nil
        }
    }

    /// Saves anything outstanding right away.
    public func flush() async {
        await write()
    }

    private func write() async {
        while let writing { await writing.value }
        guard let round = pending else { return }
        pending = nil
        let task = Task {
            do {
                try await save(round)
                onSave()
            } catch {
                // Keep a newer change if one arrived while saving.
                pending = pending ?? round
                onError(error)
            }
            writing = nil
        }
        writing = task
        await task.value
    }
}
