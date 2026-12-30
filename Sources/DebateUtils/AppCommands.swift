import AppKit
import RoundStore
import SwiftUI

/// Menu items and their shortcuts.
struct AppCommands: Commands {
    let model: AppModel

    private var hasNoRound: Bool { model.flow == nil }

    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button("New Round\u{2026}") { model.setup = .new }.keyboardShortcut("n")
            Menu("Open Round") {
                ForEach(model.recentRounds) { round in
                    Button(title(of: round)) { Task { await model.reopen(round.id) } }
                }
            }
            .disabled(model.recentRounds.isEmpty)
            Button("Round Setup\u{2026}") { model.setup = .editing }.disabled(hasNoRound)
        }
        CommandGroup(replacing: .undoRedo) {
            Button("Undo") { travel(.undo) }.keyboardShortcut("z")
            Button("Redo") { travel(.redo) }.keyboardShortcut("z", modifiers: [.command, .shift])
        }
        CommandMenu("Flow") {
            Group {
                Button("Look Up Blocks", action: model.openLookup).keyboardShortcut("k")
                Button("Open Linked Card", action: model.openLinkedCard)
                    .keyboardShortcut(.return).disabled(model.flow?.selectedCard == nil)
                Button("Dismiss Unanswered Mark") { model.flow?.perform(.dismissMark) }.keyboardShortcut("d")
                Divider()
                Button("New Sheet\u{2026}") { model.isNamingSheet = true }
                    .keyboardShortcut("n", modifiers: [.command, .shift])
                    .disabled(model.flow?.round.format.extraSheet == nil)
                ForEach(Array((model.flow?.round.sheets ?? []).prefix(9).enumerated()), id: \.element.id) { index, sheet in
                    Button(sheet.name) { model.selectSheet(index) }
                        .keyboardShortcut(KeyEquivalent(Character("\(index + 1)")))
                }
            }
            .disabled(hasNoRound)
        }
        CommandMenu("Timers") {
            Group {
                Button("Start or Pause Speech") { model.clock?.toggleSpeech() }.keyboardShortcut("t")
                Button("Finish Speech") { model.clock?.finishSpeech() }
                    .keyboardShortcut("t", modifiers: [.command, .shift])
                Button("Previous Speech") { model.clock?.returnToPreviousSpeech() }
                    .keyboardShortcut("t", modifiers: [.command, .option])
                    .disabled(model.clock?.hasPreviousSpeech != true)
                Divider()
                Button("Our Prep") { model.clock?.toggleOurPrep() }.keyboardShortcut("1", modifiers: .control)
                Button("Their Prep") { model.clock?.toggleTheirPrep() }.keyboardShortcut("2", modifiers: .control)
            }
            .disabled(hasNoRound)
        }
    }

    private func title(of round: RoundSummary) -> String {
        let date = round.createdAt.formatted(date: .abbreviated, time: .shortened)
        return "\(round.event.title), \(round.sideName), \(date)"
    }

    /// Text fields undo their own typing. Everywhere else, undo is for the flow.
    private func travel(_ command: FlowCommand) {
        if let field = NSApp.keyWindow?.firstResponder as? NSTextView, field.isFieldEditor {
            command == .undo ? field.undoManager?.undo() : field.undoManager?.redo()
        } else {
            model.flow?.perform(command)
        }
    }
}
