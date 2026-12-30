import DebateFormats
import SwiftUI

/// Picks the event, side, speaking order, and times.
struct RoundSetupView: View {
    @State var setup: RoundSetup
    /// A round in progress keeps its event, because its sheets depend on it.
    let isEditing: Bool
    let formats: FormatStore
    /// Returns a message if the setup cannot be used.
    let onDone: (RoundSetup) -> String?
    let onCancel: (() -> Void)?

    @State private var leagues: [String: DebateFormat] = [:]
    @State private var leagueName = ""
    @State private var showsTimes = false
    @State private var message: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(isEditing ? "Round setup" : "New round").font(.title2).fontWeight(.semibold)
            choices
            DisclosureGroup("Speech and prep times", isExpanded: $showsTimes) { times.padding(.top, 8) }
            if let message { Label(message, systemImage: "exclamationmark.triangle").foregroundStyle(Theme.alert) }
            HStack {
                Spacer()
                if let onCancel { Button("Cancel", action: onCancel).keyboardShortcut(.cancelAction) }
                Button(isEditing ? "Save" : "Start Round") { message = onDone(setup) }
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(24).frame(width: 440)
        .onAppear(perform: loadLeagues)
    }

    private var choices: some View {
        Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 12) {
            if !isEditing {
                row("Event", selection: Binding(get: { setup.event }, set: { setup.choose($0) })) {
                    ForEach(DebateEvent.allCases, id: \.self) { Text($0.title).tag($0) }
                }
            }
            row("Side", selection: $setup.isFirstSide) {
                Text(setup.event.sideNames[0]).tag(true)
                Text(setup.event.sideNames[1]).tag(false)
            }
            if setup.event == .publicForum {
                row("Speaking", selection: $setup.speaksFirst) {
                    Text("1st").tag(true)
                    Text("2nd").tag(false)
                }
            }
        }
    }

    private func row<Value: Hashable, Options: View>(
        _ name: String, selection: Binding<Value>, @ViewBuilder options: () -> Options
    ) -> some View {
        GridRow {
            Text(name).foregroundStyle(.secondary)
            Picker(name, selection: selection, content: options).pickerStyle(.segmented).labelsHidden()
        }
    }

    private var times: some View {
        VStack(alignment: .leading, spacing: 12) {
            let names = leagues.filter { $0.value.event == setup.event }.keys.sorted()
            if !names.isEmpty {
                Menu("Use saved times") {
                    Button("Standard") { setup.format = .standard(setup.event) }
                    ForEach(names, id: \.self) { name in
                        Button(name) { setup.format = leagues[name] ?? setup.format }
                    }
                }
                .fixedSize()
            }
            // Policy has 12 speeches, which would push the buttons off a small window.
            ScrollView {
                FormatEditor(format: $setup.format).frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(height: 170)
            HStack {
                TextField("League name", text: $leagueName)
                Button("Save These Times", action: saveLeague)
                    .disabled(leagueName.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
    }

    private func loadLeagues() {
        do { leagues = try formats.all() } catch {
            message = "Saved league times could not be read: \(error.localizedDescription)"
        }
    }

    private func saveLeague() {
        do {
            try formats.save(setup.format, league: leagueName.trimmingCharacters(in: .whitespaces))
            leagueName = ""
            loadLeagues()
        } catch {
            message = "The times could not be saved: \(error.localizedDescription)"
        }
    }
}
