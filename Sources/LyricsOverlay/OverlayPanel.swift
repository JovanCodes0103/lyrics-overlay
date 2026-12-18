import SwiftUI
import AppKit

/// NSHostingView that turns any mouse-down into a window drag.
/// Without this, borderless panels can't be dragged; isMovableByWindowBackground
/// is unreliable once a hosting view fills the content area.
private final class DraggableHostingView<Content: View>: NSHostingView<Content> {
    override func mouseDown(with event: NSEvent) {
        window?.performDrag(with: event)
    }
}

final class OverlayPanel: NSPanel {
    private var store: LyricsStore
    private var config: AppConfig
    private var programmaticMove = false
    /// Called when the user drags the panel; tells the owner to persist the origin.
    var onUserMove: ((NSPoint) -> Void)?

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
        isMovable = true
        hidesOnDeactivate = false
        becomesKeyOnlyIfNeeded = true
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        ignoresMouseEvents = config.clickThrough

        contentView = DraggableHostingView(rootView: LyricOverlayView(store: store, config: config))
        reposition()
        orderFrontRegardless()

        NotificationCenter.default.addObserver(
            self, selector: #selector(windowDidMove),
            name: NSWindow.didMoveNotification, object: self)
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    @objc private func windowDidMove(_ note: Notification) {
        // User drag only: programmatic moves are flagged above; with click-through
        // on, the panel ignores all mouse events, so nothing can drag it.
        guard !programmaticMove, !config.clickThrough else { return }
        onUserMove?(frame.origin)
    }

    func apply(config: AppConfig) {
        self.config = config
        ignoresMouseEvents = config.clickThrough
        if let hv = contentView as? DraggableHostingView<LyricOverlayView> {
            hv.rootView = LyricOverlayView(store: store, config: config)
        }
        reposition()
    }

    private func reposition() {
        let (w, h) = size(for: config.layout)
        let origin: NSPoint

        if let x = config.positionX, let y = config.positionY {
            // User-dragged origin, kept as-is.
            origin = NSPoint(x: x, y: y)
        } else {
            guard let screenFrame = NSScreen.main?.visibleFrame else { return }
            let margin: CGFloat = 24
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
        }

        programmaticMove = true
        setFrame(NSRect(origin: origin, size: NSSize(width: w, height: h)), display: true, animate: false)
        programmaticMove = false
    }

    private func size(for layout: AppConfig.Layout) -> (CGFloat, CGFloat) {
        switch layout {
        case .karaokeBar:   return (720, 130)
        case .floatingPill: return (320, 110)
        case .fullPanel:    return (560, 360)
        }
    }
}