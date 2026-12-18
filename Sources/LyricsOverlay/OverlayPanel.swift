import SwiftUI
import AppKit

/// Rectangle-style drop zones: screen edges give halves, corners give quarters.
enum SnapZone: Equatable {
    case left, right, top, bottom, topLeft, topRight, bottomLeft, bottomRight
}

/// Zone under the cursor, or nil in the screen interior. Corners win over edges.
func snapZone(at p: NSPoint, in f: NSRect, margin: CGFloat = 24) -> SnapZone? {
    let l = p.x <= f.minX + margin, r = p.x >= f.maxX - margin
    let t = p.y >= f.maxY - margin, b = p.y <= f.minY + margin
    switch (l, r, t, b) {
    case (true, _, true, _): return .topLeft
    case (true, _, _, true): return .bottomLeft
    case (_, true, true, _): return .topRight
    case (_, true, _, true): return .bottomRight
    case (true, _, _, _):    return .left
    case (_, true, _, _):    return .right
    case (_, _, true, _):    return .top
    case (_, _, _, true):    return .bottom
    default:                 return nil
    }
}

/// Panel origin inside a zone. The panel keeps its own size (fixed-aspect
/// layouts), so zones anchor it rather than resize it like Rectangle does.
func snapAnchor(for zone: SnapZone, size: NSSize, in f: NSRect, gap: CGFloat = 24) -> NSPoint {
    let left = f.minX + gap, right = f.maxX - size.width - gap
    let bottom = f.minY + gap, top = f.maxY - size.height - gap
    let cx = f.midX - size.width / 2, cy = f.midY - size.height / 2
    switch zone {
    case .left:        return NSPoint(x: left, y: cy)
    case .right:       return NSPoint(x: right, y: cy)
    case .top:         return NSPoint(x: cx, y: top)
    case .bottom:      return NSPoint(x: cx, y: bottom)
    case .topLeft:     return NSPoint(x: left, y: top)
    case .topRight:    return NSPoint(x: right, y: top)
    case .bottomLeft:  return NSPoint(x: left, y: bottom)
    case .bottomRight: return NSPoint(x: right, y: bottom)
    }
}

/// Hosting view that drags the panel by tracking mouse position directly.
/// `performDrag(with:)` no-ops on a nonactivating panel (never becomes the
/// key window), so we move the window ourselves from mouse coordinates.
private final class DraggableHostingView<Content: View>: NSHostingView<Content> {
    private var grabOffset = NSPoint.zero
    var onDrag: ((NSPoint) -> Void)?
    var onDrop: ((NSPoint) -> Void)?

    // SwiftUI's internal subviews swallow hits; route every hit to this view.
    override func hitTest(_ point: NSPoint) -> NSView? { self }

    // The panel is never key, so without this the first mouseDown is consumed
    // as an activating click and the drag never starts.
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        guard let w = window else { return }
        let mouse = NSEvent.mouseLocation
        grabOffset = NSPoint(x: mouse.x - w.frame.origin.x, y: mouse.y - w.frame.origin.y)
    }

    override func mouseDragged(with event: NSEvent) {
        guard let w = window else { return }
        let mouse = NSEvent.mouseLocation
        w.setFrameOrigin(NSPoint(x: mouse.x - grabOffset.x, y: mouse.y - grabOffset.y))
        onDrag?(mouse)
    }

    override func mouseUp(with event: NSEvent) {
        onDrop?(NSEvent.mouseLocation)
    }
}

final class OverlayPanel: NSPanel {
    private var store: LyricsStore
    private var config: AppConfig
    private var snapPreview: NSPanel?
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

        let host = DraggableHostingView(rootView: LyricOverlayView(store: store, config: config))
        host.onDrag = { [weak self] p in self?.updateSnapPreview(at: p) }
        host.onDrop = { [weak self] p in self?.finishDrag(at: p) }
        contentView = host
        reposition()
        orderFrontRegardless()
    }

    // MARK: Rectangle-style snapping

    private func screenFrame(at p: NSPoint) -> NSRect? {
        (NSScreen.screens.first { $0.frame.contains(p) } ?? NSScreen.main)?.visibleFrame
    }

    /// While dragging: show an outline where the panel would land if dropped.
    private func updateSnapPreview(at p: NSPoint) {
        guard let f = screenFrame(at: p), let zone = snapZone(at: p, in: f) else {
            snapPreview?.orderOut(nil)
            return
        }
        let rect = NSRect(origin: snapAnchor(for: zone, size: frame.size, in: f), size: frame.size)
        let preview = snapPreview ?? makePreview()
        preview.setFrame(rect, display: true)
        preview.orderFrontRegardless()
        snapPreview = preview
    }

    /// On drop: snap into the zone under the cursor, then persist the origin.
    private func finishDrag(at p: NSPoint) {
        snapPreview?.orderOut(nil)
        if let f = screenFrame(at: p), let zone = snapZone(at: p, in: f) {
            setFrameOrigin(snapAnchor(for: zone, size: frame.size, in: f))
        }
        onUserMove?(frame.origin)
    }

    private func makePreview() -> NSPanel {
        let p = NSPanel(
            contentRect: .zero,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        p.level = .floating
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = false
        p.ignoresMouseEvents = true
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        let v = NSView()
        v.wantsLayer = true
        let accent = NSColor(Theme.accent(config.accentHex))
        v.layer?.borderColor = accent.cgColor
        v.layer?.borderWidth = 3
        v.layer?.cornerRadius = 12
        v.layer?.backgroundColor = accent.withAlphaComponent(0.15).cgColor
        p.contentView = v
        return p
    }

    // MARK: Configuration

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

        setFrame(NSRect(origin: origin, size: NSSize(width: w, height: h)), display: true, animate: false)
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
