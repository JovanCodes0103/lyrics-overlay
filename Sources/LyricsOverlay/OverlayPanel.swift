import SwiftUI
import AppKit

final class OverlayPanel: NSPanel {
    private var store: LyricsStore
    private var config: AppConfig

    init(config: AppConfig, store: LyricsStore) {
        self.store = store
        self.config = config

        super.init(
            contentRect: .zero,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        level = .floating
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        isMovable = false
        isMovableByWindowBackground = false
        hidesOnDeactivate = false
        becomesKeyOnlyIfNeeded = true
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        ignoresMouseEvents = config.clickThrough

        contentView = NSHostingView(rootView: LyricOverlayView(store: store, config: config))
        reposition()
        orderFrontRegardless()
    }

    func apply(config: AppConfig) {
        self.config = config
        ignoresMouseEvents = config.clickThrough
        if let hv = contentView as? NSHostingView<LyricOverlayView> {
            hv.rootView = LyricOverlayView(store: store, config: config)
        }
        reposition()
    }

    private func reposition() {
        guard let screenFrame = NSScreen.main?.visibleFrame else { return }
        let margin: CGFloat = 24
        let (w, h) = size(for: config.layout)
        var origin = NSPoint(x: screenFrame.minX + margin, y: screenFrame.maxY - h - margin)

        switch config.corner {
        case .topLeading:
            origin = NSPoint(x: screenFrame.minX + margin, y: screenFrame.maxY - h - margin)
        case .topTrailing:
            origin = NSPoint(x: screenFrame.maxX - w - margin, y: screenFrame.maxY - h - margin)
        case .bottomLeading:
            origin = NSPoint(x: screenFrame.minX + margin, y: screenFrame.minY + margin)
        case .bottomTrailing:
            origin = NSPoint(x: screenFrame.maxX - w - margin, y: screenFrame.minY + margin)
        case .bottomCenter:
            origin = NSPoint(x: screenFrame.midX - w / 2, y: screenFrame.minY + margin)
        case .topCenter:
            origin = NSPoint(x: screenFrame.midX - w / 2, y: screenFrame.maxY - h - margin)
        }
        setFrame(NSRect(origin: origin, size: NSSize(width: w, height: h)), display: true, animate: false)
    }

    private func size(for layout: AppConfig.Layout) -> (CGFloat, CGFloat) {
        switch layout {
        case .karaokeBar:   return (720, 130)
        case .floatingPill: return (320, 110)
        case .fullPanel:    return (560, 360)
        }
    }
}