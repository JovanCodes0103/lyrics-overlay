import SwiftUI
import AppKit

private extension NSPoint {
    func distance(to other: NSPoint) -> CGFloat {
        hypot(self.x - other.x, self.y - other.y)
    }
}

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

        let origin = frame.origin
        // Snap to nearest screen edge anchor when close enough (magnetic drag).
        if let snap = nearestAnchor(to: origin), snap.distance(to: origin) <= 28 {
            setFrame(NSRect(origin: snap, size: frame.size), display: true, animate: false)
            onUserMove?(snap)
            return
        }
        onUserMove?(origin)
    }

    /// Edge anchors: bottom-center, top-center, center-left, center-right.
    private func nearestAnchor(to origin: NSPoint) -> NSPoint? {
        guard let f = NSScreen.main?.visibleFrame else { return nil }
        let (w, h) = size(for: config.layout)
        let m: CGFloat = 24
        let anchors = [
            NSPoint(x: f.midX - w / 2, y: f.minY + m),            // bottom
            NSPoint(x: f.midX - w / 2, y: f.maxY - h - m),        // top
            NSPoint(x: f.minX + m, y: f.midY - h / 2),            // left
            NSPoint(x: f.maxX - w - m, y: f.midY - h / 2),        // right
        ]
        return anchors.min { $0.distance(to: origin) < $1.distance(to: origin) }
    }

    func apply(config: AppConfig) {
        // Rebuild the SwiftUI root only when a visual setting changed, not on
        // every drag: rebuilding mid-drag flickers the panel.
        let visualChanged = config.layout != self.config.layout
            || config.theme != self.config.theme
            || config.accentHex != self.config.accentHex
            || config.fontSize != self.config.fontSize
            || config.opacity != self.config.opacity
            || config.shape != self.config.shape
            || config.panelScale != self.config.panelScale
        self.config = config
        ignoresMouseEvents = config.clickThrough
        if visualChanged, let hv = contentView as? DraggableHostingView<LyricOverlayView> {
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
        let s = CGFloat(config.panelScale)
        switch layout {
        case .karaokeBar:   return (720 * s, 130 * s)
        case .floatingPill: return (320 * s, 110 * s)
        case .fullPanel:    return (560 * s, 360 * s)
        }
    }
}