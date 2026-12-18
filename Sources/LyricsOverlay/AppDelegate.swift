import SwiftUI
import AppKit
import Combine

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var configStore: ConfigStore!
    private var monitor: SpotifyMonitor!
    private var store: LyricsStore!
    private var panel: OverlayPanel!
    private var menubar: MenubarController!
    private var cancellables = Set<AnyCancellable>()

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        configStore = ConfigStore()
        monitor = SpotifyMonitor()
        let fetcher = LRCLIBFetcher()
        store = LyricsStore(monitor: monitor, fetcher: fetcher)
        panel = OverlayPanel(config: configStore.config, store: store)

        panel.onUserMove = { [weak configStore] origin in
            configStore?.config.positionX = origin.x
            configStore?.config.positionY = origin.y
            configStore?.save()
        }

        monitor.$event
            .sink { [weak store] in store?.tick($0) }
            .store(in: &cancellables)
        configStore.$config
            .dropFirst()  // skip initial load — panel already holds it
            .sink { [weak panel] in panel?.apply(config: $0) }
            .store(in: &cancellables)

        monitor.start()
        menubar = MenubarController(configStore: configStore, panel: panel, store: store)
    }
}