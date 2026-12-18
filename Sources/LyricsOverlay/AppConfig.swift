import Foundation

public struct AppConfig: Codable, Equatable, Sendable {
    public enum Layout: String, Codable, CaseIterable, Sendable {
        case karaokeBar, floatingPill, fullPanel
    }
    public enum Theme: String, Codable, CaseIterable, Sendable {
        case dark, light, vibrancy
    }
    public enum Corner: String, Codable, CaseIterable, Sendable {
        case topLeading, topTrailing, bottomLeading, bottomTrailing, bottomCenter, topCenter
    }

    public var layout: Layout = .karaokeBar
    public var theme: Theme = .dark
    public var accentHex: String = "#7C5CFF"
    public var fontSize: Double = 34
    public var opacity: Double = 0.9
    public var clickThrough: Bool = true
    public var corner: Corner = .bottomCenter
    /// Custom overlay origin (global screen coords). Nil = corner anchoring.
    public var positionX: Double?
    public var positionY: Double?

    public init() {}
}