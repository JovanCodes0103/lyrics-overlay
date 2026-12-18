import SwiftUI

// MARK: - helpers

@MainActor
private func lineText(_ store: LyricsStore, offset: Int) -> String {
    guard case .synced(let lines) = store.lyrics,
          let idx = store.currentIndex else { return "" }
    let target = idx + offset
    guard target >= 0, target < lines.count else { return "" }
    return lines[target].text
}

@MainActor
private func statusText(_ store: LyricsStore) -> String {
    switch store.status {
    case .idle:                 return "Waiting for Spotify"
    case .loading:              return "Loading…"
    case .ready:                return lineText(store, offset: 0)
    case .denied:               return "Allow Spotify access in System Settings"
    case .noLyrics:
        if case .plain(let p) = store.lyrics {
            return p.components(separatedBy: "\n").prefix(2).joined(separator: " · ")
        }
        return store.track.map { "\($0.name) — \($0.artist)" } ?? "No synced lyrics found"
    }
}

/// Corner radius for the config's shape. Pill returns half the short side so
/// rounded-rect clipping forms a capsule.
private func shapeRadius(_ shape: AppConfig.Shape, shortSide: CGFloat) -> CGFloat {
    switch shape {
    case .square:  return 0
    case .rounded: return 12
    case .pill:    return shortSide / 2
    }
}

@MainActor
private func trackLabel(_ store: LyricsStore) -> String {
    guard let t = store.track else { return "" }
    return "\(t.name) — \(t.artist)"
}

// MARK: - Karaoke Bar

struct KaraokeBarView: View {
    @ObservedObject var store: LyricsStore
    let config: AppConfig

    var body: some View {
        VStack(spacing: 6) {
            Text(statusText(store))
                .font(.system(size: config.fontSize, weight: .bold))
                .foregroundColor(Theme.accent(config.accentHex))
                .shadow(color: Theme.accent(config.accentHex).opacity(0.4), radius: 12)
                // Long lines shrink instead of wrapping: every line fits one row.
                .lineLimit(1)
                .minimumScaleFactor(0.25)
            Text(lineText(store, offset: 1))
                .font(.system(size: config.fontSize * 0.6))
                .foregroundColor(.white.opacity(0.35))
                .lineLimit(1)
                .minimumScaleFactor(0.25)
            if !trackLabel(store).isEmpty {
                Text(trackLabel(store))
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(.white.opacity(0.25))
            }
        }
        .padding(.horizontal, 32)
        .padding(.vertical, 16)
        .frame(width: 720, height: 130)
        .background(Theme.background(config.theme))
        .cornerRadius(shapeRadius(config.shape, shortSide: 130))
        .opacity(config.opacity)
    }
}

// MARK: - Floating Pill

struct FloatingPillView: View {
    @ObservedObject var store: LyricsStore
    let config: AppConfig

    var body: some View {
        VStack(spacing: 4) {
            if !trackLabel(store).isEmpty {
                Text(trackLabel(store))
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(.white.opacity(0.3))
                    .lineLimit(1)
            }
            Text(statusText(store))
                .font(.system(size: config.fontSize * 0.7, weight: .semibold))
                .foregroundColor(Theme.accent(config.accentHex))
                .lineLimit(1)
                .minimumScaleFactor(0.25)
                .multilineTextAlignment(.center)
            Text(lineText(store, offset: 1))
                .font(.system(size: config.fontSize * 0.45))
                .foregroundColor(.white.opacity(0.25))
                .lineLimit(1)
                .minimumScaleFactor(0.25)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .frame(width: 320)
        .frame(minHeight: 100)
        .background(Theme.background(config.theme))
        .cornerRadius(shapeRadius(config.shape, shortSide: 110))
        .opacity(config.opacity)
    }
}

// MARK: - Full Panel

struct FullPanelView: View {
    @ObservedObject var store: LyricsStore
    let config: AppConfig

    var body: some View {
        VStack(spacing: 10) {
            if !trackLabel(store).isEmpty {
                Text(trackLabel(store))
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.white.opacity(0.4))
            }
            Text(lineText(store, offset: -1))
                .font(.system(size: config.fontSize * 0.55))
                .foregroundColor(.white.opacity(0.2))
                .lineLimit(1)
                .minimumScaleFactor(0.25)
            Text(statusText(store))
                .font(.system(size: config.fontSize, weight: .bold))
                .foregroundColor(Theme.accent(config.accentHex))
                .shadow(color: Theme.accent(config.accentHex).opacity(0.35), radius: 10)
                .lineLimit(1)
                .minimumScaleFactor(0.25)
            Text(lineText(store, offset: 1))
                .font(.system(size: config.fontSize * 0.55))
                .foregroundColor(.white.opacity(0.2))
                .lineLimit(1)
                .minimumScaleFactor(0.25)
            // progress bar
            if case .synced(let lines) = store.lyrics, let idx = store.currentIndex, idx < lines.count {
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Rectangle().fill(.white.opacity(0.08)).frame(height: 4).cornerRadius(2)
                        Rectangle()
                            .fill(Theme.accent(config.accentHex))
                            .frame(width: geo.size.width * store.progress(in: lines[idx]), height: 4)
                            .cornerRadius(2)
                            .animation(.linear(duration: 0.3), value: store.progress(in: lines[idx]))
                    }
                }
                .frame(height: 4)
                .padding(.horizontal, 40)
            }
        }
        .padding(28)
        .frame(width: 560, height: 360)
        .background(Theme.background(config.theme))
        .cornerRadius(shapeRadius(config.shape, shortSide: 360))
        .opacity(config.opacity)
    }
}