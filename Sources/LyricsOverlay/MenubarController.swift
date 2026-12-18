import AppKit
import Combine

@MainActor
final class MenubarController: NSObject {
    private let configStore: ConfigStore
    private weak var panel: OverlayPanel?
    private let store: LyricsStore
    private var statusItem: NSStatusItem!
    private var cancellables = Set<AnyCancellable>()

    init(configStore: ConfigStore, panel: OverlayPanel, store: LyricsStore) {
        self.configStore = configStore
        self.panel = panel
        self.store = store
        super.init()
        buildStatusItem()
        store.objectWillChange
            .sink { [weak self] in self?.buildMenu() }
            .store(in: &cancellables)
    }

    private func buildStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.image = NSImage(
            systemSymbolName: "music.note.list",
            accessibilityDescription: "Lyrics Overlay"
        )
        buildMenu()
    }

    private func buildMenu() {
        let menu = NSMenu()

        // header: track info
        if let t = store.track {
            let head = NSMenuItem(title: "\(t.name) — \(t.artist)", action: nil, keyEquivalent: "")
            head.isEnabled = false
            menu.addItem(head)
        } else {
            let head = NSMenuItem(title: "No track playing", action: nil, keyEquivalent: "")
            head.isEnabled = false
            menu.addItem(head)
        }
        menu.addItem(.separator())

        // layout submenu
        let layoutItem = NSMenuItem(title: "Layout", action: nil, keyEquivalent: "")
        let layoutMenu = NSMenu()
        for l in AppConfig.Layout.allCases {
            let it = NSMenuItem(title: l.displayName, action: #selector(pickLayout(_:)), keyEquivalent: "")
            it.target = self
            it.representedObject = l
            it.state = configStore.config.layout == l ? .on : .off
            layoutMenu.addItem(it)
        }
        layoutItem.submenu = layoutMenu
        menu.addItem(layoutItem)

        // theme submenu
        let themeItem = NSMenuItem(title: "Theme", action: nil, keyEquivalent: "")
        let themeMenu = NSMenu()
        for t in AppConfig.Theme.allCases {
            let it = NSMenuItem(title: t.displayName, action: #selector(pickTheme(_:)), keyEquivalent: "")
            it.target = self
            it.representedObject = t
            it.state = configStore.config.theme == t ? .on : .off
            themeMenu.addItem(it)
        }
        themeItem.submenu = themeMenu
        menu.addItem(themeItem)

        // accent submenu
        let accentItem = NSMenuItem(title: "Accent", action: nil, keyEquivalent: "")
        let accentMenu = NSMenu()
        for hex in ["#7C5CFF", "#FF5C8A", "#5CD6FF", "#7CFF6B", "#FFD25C", "#FFFFFF"] {
            let it = NSMenuItem(title: colorName(hex), action: #selector(pickAccent(_:)), keyEquivalent: "")
            it.target = self
            it.representedObject = hex
            it.state = configStore.config.accentHex == hex ? .on : .off
            accentMenu.addItem(it)
        }
        accentItem.submenu = accentMenu
        menu.addItem(accentItem)

        // font size submenu
        let fsItem = NSMenuItem(title: "Font Size", action: nil, keyEquivalent: "")
        let fsMenu = NSMenu()
        for (label, sz) in [("Small", 26.0), ("Medium", 34.0), ("Large", 44.0), ("Huge", 56.0)] {
            let it = NSMenuItem(title: label, action: #selector(pickFontSize(_:)), keyEquivalent: "")
            it.target = self
            it.representedObject = sz
            it.state = configStore.config.fontSize == sz ? .on : .off
            fsMenu.addItem(it)
        }
        fsItem.submenu = fsMenu
        menu.addItem(fsItem)

        // opacity submenu
        let opItem = NSMenuItem(title: "Opacity", action: nil, keyEquivalent: "")
        let opMenu = NSMenu()
        for (label, v) in [("60%", 0.6), ("80%", 0.8), ("100%", 1.0)] {
            let it = NSMenuItem(title: label, action: #selector(pickOpacity(_:)), keyEquivalent: "")
            it.target = self
            it.representedObject = v
            it.state = abs(configStore.config.opacity - v) < 0.01 ? .on : .off
            opMenu.addItem(it)
        }
        opItem.submenu = opMenu
        menu.addItem(opItem)

        // shape submenu
        let shapeItem = NSMenuItem(title: "Shape", action: nil, keyEquivalent: "")
        let shapeMenu = NSMenu()
        for s in AppConfig.Shape.allCases {
            let it = NSMenuItem(title: s.displayName, action: #selector(pickShape(_:)), keyEquivalent: "")
            it.target = self
            it.representedObject = s
            it.state = configStore.config.shape == s ? .on : .off
            shapeMenu.addItem(it)
        }
        shapeItem.submenu = shapeMenu
        menu.addItem(shapeItem)

        // size submenu
        let sizeItem = NSMenuItem(title: "Size", action: nil, keyEquivalent: "")
        let sizeMenu = NSMenu()
        for (label, scale) in [("Small", 0.7), ("Medium", 1.0), ("Large", 1.35), ("X-Large", 1.8)] {
            let it = NSMenuItem(title: label, action: #selector(pickSize(_:)), keyEquivalent: "")
            it.target = self
            it.representedObject = scale
            it.state = abs(configStore.config.panelScale - scale) < 0.01 ? .on : .off
            sizeMenu.addItem(it)
        }
        sizeItem.submenu = sizeMenu
        menu.addItem(sizeItem)

        // drag mode: when checked, the panel follows the mouse (click-through off)
        let dragItem = NSMenuItem(title: "Drag Mode", action: #selector(toggleClickThrough), keyEquivalent: "")
        dragItem.target = self
        dragItem.state = configStore.config.clickThrough ? .off : .on
        menu.addItem(dragItem)

        // reset dragged position
        let resetItem = NSMenuItem(title: "Reset Position", action: #selector(resetPosition), keyEquivalent: "")
        resetItem.target = self
        resetItem.isEnabled = configStore.config.positionX != nil
        menu.addItem(resetItem)

        menu.addItem(.separator())
        let quitItem = NSMenuItem(title: "Quit LyricsOverlay", action: #selector(quit), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        statusItem.menu = menu
    }

    @objc private func pickLayout(_ sender: NSMenuItem) {
        guard let l = sender.representedObject as? AppConfig.Layout else { return }
        configStore.config.layout = l
        saveAndApply()
    }
    @objc private func pickTheme(_ sender: NSMenuItem) {
        guard let t = sender.representedObject as? AppConfig.Theme else { return }
        configStore.config.theme = t
        saveAndApply()
    }
    @objc private func pickAccent(_ sender: NSMenuItem) {
        guard let h = sender.representedObject as? String else { return }
        configStore.config.accentHex = h
        saveAndApply()
    }
    @objc private func pickFontSize(_ sender: NSMenuItem) {
        guard let s = sender.representedObject as? Double else { return }
        configStore.config.fontSize = s
        saveAndApply()
    }
    @objc private func pickOpacity(_ sender: NSMenuItem) {
        guard let v = sender.representedObject as? Double else { return }
        configStore.config.opacity = v
        saveAndApply()
    }
    @objc private func toggleClickThrough() {
        configStore.config.clickThrough.toggle()
        saveAndApply()
    }

    @objc private func pickShape(_ sender: NSMenuItem) {
        guard let s = sender.representedObject as? AppConfig.Shape else { return }
        configStore.config.shape = s
        saveAndApply()
    }
    @objc private func pickSize(_ sender: NSMenuItem) {
        guard let s = sender.representedObject as? Double else { return }
        configStore.config.panelScale = s
        saveAndApply()
    }

    @objc private func resetPosition() {
        configStore.config.positionX = nil
        configStore.config.positionY = nil
        saveAndApply()
    }

    @objc private func quit() { NSApp.terminate(nil) }

    private func saveAndApply() {
        configStore.save()
        panel?.apply(config: configStore.config)
        buildMenu()
    }
}

private func colorName(_ hex: String) -> String {
    switch hex {
    case "#7C5CFF": return "Violet"
    case "#FF5C8A": return "Rose"
    case "#5CD6FF": return "Cyan"
    case "#7CFF6B": return "Lime"
    case "#FFD25C": return "Gold"
    case "#FFFFFF": return "White"
    default: return hex
    }
}

extension AppConfig.Layout {
    var displayName: String {
        switch self {
        case .karaokeBar:   return "Karaoke Bar"
        case .floatingPill: return "Floating Pill"
        case .fullPanel:    return "Full Panel"
        }
    }
}
extension AppConfig.Theme {
    var displayName: String {
        switch self {
        case .dark:     return "Dark"
        case .light:    return "Light"
        case .vibrancy: return "Vibrancy"
        }
    }
}
extension AppConfig.Shape {
    var displayName: String {
        switch self {
        case .square:  return "Square"
        case .rounded: return "Rounded"
        case .pill:    return "Pill"
        }
    }
}