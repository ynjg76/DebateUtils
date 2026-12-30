import RoundStore
import SwiftUI

/// The round window: clocks, sheets, the flow, and the block panel.
struct FlowView: View {
    @Bindable var model: AppModel
    let flow: FlowController
    let clock: ClockController

    var body: some View {
        VStack(spacing: 0) {
            TimerBar(round: flow.round, clock: clock) { model.setup = .editing }
            Divider()
            SheetTabs(model: model, flow: flow)
            Divider()
            HStack(spacing: 0) {
                TimelineView(.periodic(from: .now, by: clock.isSpeechRunning ? 1 : 60)) { _ in
                    FlowGridView(
                        flow: flow,
                        content: .init(
                            sheet: flow.sheet, selection: flow.selection,
                            unanswered: clock.unanswered(in: flow.sheet)),
                        focusRequest: model.flowFocus, openCard: model.openLinkedCard, escape: model.closeLookup)
                }
                if model.isLookupOpen {
                    Divider()
                    LookupPanel(
                        lookup: model.lookup, library: model.library, focusRequest: model.lookupFocus,
                        notice: model.lookupNotice, onPlace: model.placeSelected, onOpen: model.openSelected,
                        onClose: model.closeLookup
                    )
                    .frame(width: 340)
                }
            }
        }
    }
}

private struct SheetTabs: View {
    @Bindable var model: AppModel
    let flow: FlowController

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 4) {
                ForEach(Array(flow.round.sheets.enumerated()), id: \.element.id) { index, sheet in
                    let isSelected = index == flow.sheetIndex
                    Button(sheet.name) { model.selectSheet(index) }
                        .buttonStyle(.plain)
                        .fontWeight(isSelected ? .semibold : .regular)
                        .padding(.horizontal, 12).padding(.vertical, 5)
                        .background(
                            isSelected ? Color.accentColor.opacity(0.16) : .clear,
                            in: RoundedRectangle(cornerRadius: 6))
                        .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
                if flow.round.format.extraSheet != nil {
                    Button { model.isNamingSheet = true } label: { Image(systemName: "plus") }
                        .buttonStyle(.plain).padding(.horizontal, 8)
                        .help("Add a sheet (\u{21E7}\u{2318}N)").accessibilityLabel("Add a sheet")
                        .popover(isPresented: $model.isNamingSheet, arrowEdge: .bottom) {
                            NewSheetForm(add: model.addSheet)
                        }
                }
            }
            .padding(.horizontal, 12).padding(.vertical, 6)
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}

private struct NewSheetForm: View {
    let add: (String) -> Void
    @State private var name = ""
    @FocusState private var isFocused: Bool

    private var trimmed: String { name.trimmingCharacters(in: .whitespaces) }

    var body: some View {
        HStack {
            TextField("Position, such as Politics DA", text: $name)
                .frame(width: 220).focused($isFocused)
                .onSubmit { if !trimmed.isEmpty { add(trimmed) } }
            Button("Add") { add(trimmed) }.disabled(trimmed.isEmpty)
        }
        .padding(12)
        .onAppear { isFocused = true }
    }
}
