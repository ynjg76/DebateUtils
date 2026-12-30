import EvidenceIndex
import SwiftUI

@main
struct DebateUtilsApp: App {
    @NSApplicationDelegateAdaptor private var delegate: AppDelegate
    @State private var model = AppModel()

    var body: some Scene {
        Window("DebateUtils", id: "main") {
            RoundWindow(model: model)
                .frame(minWidth: 820, minHeight: 480)
                .task {
                    delegate.finishSaving = model.finishSaving
                    await model.start()
                }
        }
        .defaultSize(width: 1180, height: 720)
        .commands { AppCommands(model: model) }
        Settings { EvidenceSettings(library: model.library) }
    }
}

private struct RoundWindow: View {
    @Bindable var model: AppModel

    var body: some View {
        VStack(spacing: 0) {
            ForEach(model.warnings, id: \.self) { warning in
                Label(warning, systemImage: "exclamationmark.triangle")
                    .foregroundStyle(Theme.alert).padding(.horizontal, 16).padding(.vertical, 8)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            if let flow = model.flow, let clock = model.clock {
                FlowView(model: model, flow: flow, clock: clock).id(ObjectIdentifier(flow))
            } else if model.isReady {
                RoundSetupView(
                    setup: RoundSetup(), isEditing: false, formats: model.formats,
                    onDone: { model.apply($0, as: .new) }, onCancel: nil
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                Color.clear
            }
        }
        .sheet(item: $model.setup) { kind in
            RoundSetupView(
                setup: kind == .editing ? model.flow.map { RoundSetup(round: $0.round) } ?? RoundSetup() : RoundSetup(),
                isEditing: kind == .editing, formats: model.formats,
                onDone: { model.apply($0, as: kind) }, onCancel: { model.setup = nil })
        }
        .sheet(item: $model.openCard) { card in CardView(card: card) { model.openCard = nil } }
    }
}

/// Waits for the last save before quitting.
@MainActor
private final class AppDelegate: NSObject, NSApplicationDelegate {
    var finishSaving: () async -> Void = {}

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        Task {
            await finishSaving()
            sender.reply(toApplicationShouldTerminate: true)
        }
        return .terminateLater
    }
}
