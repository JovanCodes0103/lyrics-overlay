import Foundation
#if canImport(AppKit)
import AppKit
#endif

@MainActor
public final class SpotifyMonitor: ObservableObject {
    @Published public private(set) var event: SpotifyEvent = .noTrack

    private let interval: TimeInterval
    private let runner: @Sendable (String) -> SpotifyEvent
    private var timer: Timer?

    public init(interval: TimeInterval = 0.5, runner: @escaping @Sendable (String) -> SpotifyEvent = SpotifyMonitor.liveRunner) {
        self.interval = interval
        self.runner = runner
    }

    public static let liveRunner: @Sendable (String) -> SpotifyEvent = { source in
        guard let script = NSAppleScript(source: source) else { return .error("script") }
        var errorInfo: NSDictionary?
        let result = script.executeAndReturnError(&errorInfo)
        if let s = result.stringValue { return SpotifyScript.parse(s) }
        if let info = errorInfo, let code = info[NSAppleScript.errorNumber] as? Int {
            if code == -1743 { return .error("denied") }
            if let msg = info[NSAppleScript.errorMessage] as? String { return .error(msg) }
        }
        return .error("script")
    }

    public func start() {
        stop()
        event = runner(SpotifyScript.source())
        let t = Timer(timeInterval: interval, repeats: true) { [weak self] _ in
            guard let self else { return }
            Task { @MainActor in
                self.event = self.runner(SpotifyScript.source())
            }
        }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    public func stop() {
        timer?.invalidate()
        timer = nil
    }
}