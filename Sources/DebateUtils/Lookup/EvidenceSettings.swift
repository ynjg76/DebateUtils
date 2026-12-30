import AppKit
import EvidenceIndex
import SwiftUI

struct ChooseFoldersButton: View {
    let library: EvidenceLibrary

    var body: some View {
        Button("Choose Folders\u{2026}") {
            let panel = NSOpenPanel()
            panel.canChooseFiles = false
            panel.canChooseDirectories = true
            panel.allowsMultipleSelection = true
            panel.prompt = "Add"
            guard panel.runModal() == .OK else { return }
            let urls = panel.urls
            Task { await library.add(urls) }
        }
    }
}

/// Which folders are searched, and any files that could not be read.
struct EvidenceSettings: View {
    let library: EvidenceLibrary

    var body: some View {
        Form {
            Section("Evidence folders") {
                ForEach(library.folders, id: \.path) { folder in
                    HStack {
                        Label(folder.lastPathComponent, systemImage: "folder").help(folder.path)
                        Spacer()
                        Button("Remove") { Task { await library.remove(folder) } }
                    }
                }
                HStack {
                    ChooseFoldersButton(library: library)
                    Spacer()
                    Text(status).foregroundStyle(.secondary)
                }
            }
            if let failures = library.report?.failures, !failures.isEmpty {
                Section("Not read") {
                    ForEach(failures, id: \.self) { failure in
                        VStack(alignment: .leading) {
                            Text(URL(fileURLWithPath: failure.path).lastPathComponent)
                            Text(failure.reason).font(.caption).foregroundStyle(.secondary)
                        }
                        .help(failure.path)
                    }
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 520, height: 420)
    }

    private var status: String {
        if library.isSyncing { return "Reading files\u{2026}" }
        guard let report = library.report, !library.folders.isEmpty else { return "" }
        return "\(report.indexed + report.unchanged) files ready"
    }
}
