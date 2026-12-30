import EvidenceIndex
import SwiftUI

@main
struct DebateUtilsApp: App {
    @State private var model = AppModel()

    var body: some Scene {
        Window("DebateUtils", id: "main") {
            LookupPanel(
                lookup: model.lookup, library: model.library, focusRequest: 0,
                onPlace: { model.openCard = $0 }, onOpen: { model.openCard = $0 }, onClose: {}
            )
            .frame(minWidth: 420, minHeight: 480)
            .sheet(item: $model.openCard) { card in CardView(card: card) { model.openCard = nil } }
            .task { await model.library.start() }
        }
        Settings { EvidenceSettings(library: model.library) }
    }
}
