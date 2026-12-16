import Foundation

public enum SpotifyEvent: Equatable, Sendable {
    case track(TrackSnapshot)
    case noTrack
    case error(String)   // "denied" or a message
}

public enum SpotifyScript {
    public static let separator: String = "\u{1F}"   // unit separator

    public static func source() -> String {
        """
        try
            tell application "Spotify"
                set s to player state as string
                if s is "stopped" then
                    return "STOP"
                end if
                set t to current track
                return (name of t) & "\(separator)" & (artist of t) & "\(separator)" & (player position as string) & "\(separator)" & (duration of t as string) & "\(separator)" & s
            end tell
        on error errMsg
            return "ERR\(separator)" & errMsg
        end try
        """
    }

    public static func parse(_ output: String) -> SpotifyEvent {
        let trimmed = output.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty || trimmed == "STOP" { return .noTrack }
        if trimmed.hasPrefix("ERR\(separator)") {
            let rest = String(trimmed.dropFirst("ERR\(separator)".count))
            if rest.contains("-1743") || rest.contains("Not authorized") {
                return .error("denied")
            }
            return .error(rest)
        }
        let parts = trimmed.split(separator: Character(separator), omittingEmptySubsequences: false)
        guard parts.count == 5 else { return .noTrack }
        let name = String(parts[0])
        let artist = String(parts[1])
        let pos = Double(parts[2]) ?? 0
        let dur = Double(parts[3]) ?? 0
        let playing = String(parts[4]) == "playing"
        return .track(TrackSnapshot(name: name, artist: artist, position: pos, duration: dur, isPlaying: playing))
    }
}