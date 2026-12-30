import EvidenceIndex
import SwiftUI

/// Search results from the evidence folders, driven from the keyboard.
struct LookupPanel: View {
    @Bindable var lookup: LookupModel
    let library: EvidenceLibrary
    let focusRequest: Int
    /// Shown above the results, such as why a card could not be placed.
    var notice: String?
    let onPlace: (Card) -> Void
    let onOpen: (Card) -> Void
    let onClose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SearchField(text: $lookup.query, focusRequest: focusRequest, onKey: handle)
                .padding(.horizontal, 14).padding(.vertical, 12)
            Divider()
            if let message = notice ?? lookup.errorMessage ?? library.errorMessage {
                Label(message, systemImage: "exclamationmark.triangle")
                    .font(.callout).foregroundStyle(Theme.alert).padding(14)
            }
            results
            Divider()
            footer
        }
        .task(id: Search(query: lookup.query, revision: library.revision)) { await lookup.refresh() }
    }

    private struct Search: Equatable {
        let query: String
        let revision: Int
    }

    @ViewBuilder private var results: some View {
        if library.folders.isEmpty {
            ContentUnavailableView {
                Label("No evidence folders", systemImage: "folder.badge.plus")
            } description: {
                Text("Choose the folders that hold your blocks. DebateUtils only reads them.")
            } actions: {
                ChooseFoldersButton(library: library)
            }
        } else if lookup.hits.isEmpty {
            Text(lookup.query.isEmpty ? "Type to search every tag, section, and card." : "No cards match.")
                .foregroundStyle(.secondary).padding(14)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        } else {
            ScrollViewReader { scroll in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        ForEach(Array(lookup.hits.enumerated()), id: \.element.id) { index, hit in
                            HitRow(hit: hit, isSelected: index == lookup.selection)
                                .id(hit.id)
                                .onTapGesture(count: 2) { lookup.select(index); act(onOpen) }
                                .onTapGesture { lookup.select(index) }
                                .accessibilityAction { lookup.select(index) }
                                .accessibilityAction(named: "Open card") { lookup.select(index); act(onOpen) }
                        }
                    }
                }
                .onChange(of: lookup.selection) { _, selection in
                    guard lookup.hits.indices.contains(selection) else { return }
                    scroll.scrollTo(lookup.hits[selection].id)
                }
            }
        }
    }

    private var footer: some View {
        HStack {
            Text("\u{21A9} place   \u{2318}\u{21A9} open   esc close")
            Spacer()
            if library.isSyncing {
                Text("Reading files\u{2026}")
            } else if let failures = library.report?.failures.count, failures > 0 {
                SettingsLink { Text("\(failures) not read") }.buttonStyle(.link)
            }
        }
        .font(.caption).foregroundStyle(.secondary)
        .padding(.horizontal, 14).padding(.vertical, 8)
    }

    private func handle(_ key: SearchField.Key) {
        switch key {
        case .up: lookup.moveSelection(by: -1)
        case .down: lookup.moveSelection(by: 1)
        case .enter: act(onPlace)
        case .commandEnter: act(onOpen)
        case .escape: onClose()
        }
    }

    private func act(_ action: @escaping (Card) -> Void) {
        Task { if let card = await lookup.selectedCard() { action(card) } }
    }
}

private struct HitRow: View {
    let hit: SearchHit
    let isSelected: Bool

    private var place: String { ([hit.fileName] + hit.sections).joined(separator: " \u{203A} ") }

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(hit.tag.isEmpty ? hit.preview : hit.tag)
                .fontWeight(hit.tag.isEmpty ? .regular : .semibold).lineLimit(3)
            Text(place).font(.caption).foregroundStyle(.secondary).lineLimit(2)
            if hit.preview.isEmpty {
                Text("Tag only, no card text").font(.caption).foregroundStyle(Theme.alert)
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(isSelected ? Color.accentColor.opacity(0.16) : .clear)
        .overlay(alignment: .leading) {
            Rectangle().fill(isSelected ? Color.accentColor : .clear).frame(width: 3)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }
}
