import Foundation
import Combine

@MainActor
public final class ConfigStore: ObservableObject {
    @Published public var config: AppConfig
    private let url: URL

    public init(url: URL? = nil) {
        let resolved = url ?? ConfigStore.defaultURL
        self.url = resolved
        self.config = ConfigStore.load(from: resolved)
    }

    public static func load(from url: URL) -> AppConfig {
        guard let data = try? Data(contentsOf: url) else { return AppConfig() }
        return (try? JSONDecoder().decode(AppConfig.self, from: data)) ?? AppConfig()
    }

    public func save() {
        do {
            try url.deletingLastPathComponent().mkpath()
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            let data = try encoder.encode(config)
            try data.write(to: url, options: [.atomic])
        } catch {
            // best-effort persistence
        }
    }

    private static var defaultURL: URL {
        let fm = FileManager.default
        let base = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
            .appendingPathComponent("LyricsOverlay", isDirectory: true)
        try? fm.createDirectory(at: base, withIntermediateDirectories: true)
        return base.appendingPathComponent("config.json", isDirectory: false)
    }
}

private extension URL {
    func mkpath() throws {
        try FileManager.default.createDirectory(at: self, withIntermediateDirectories: true)
    }
}