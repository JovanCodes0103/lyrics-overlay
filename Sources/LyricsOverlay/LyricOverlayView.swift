import SwiftUI

struct LyricOverlayView: View {
    @ObservedObject var store: LyricsStore
    let config: AppConfig

    var body: some View {
        Group {
            switch config.layout {
            case .karaokeBar:   KaraokeBarView(store: store, config: config)
            case .floatingPill: FloatingPillView(store: store, config: config)
            case .fullPanel:    FullPanelView(store: store, config: config)
            }
        }
    }
}