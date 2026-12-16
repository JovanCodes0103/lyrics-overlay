import Foundation

/// shortcut: ignores [offset:] and [length:] tags; add if a track is consistently misaligned.
public enum LRCParser {
    public static func parse(_ lrc: String) -> [LyricLine] {
        let regex = try! NSRegularExpression(pattern: #"\[(\d{1,2}):(\d{2})(?:\.(\d{1,2}))?\]"#)

        var results: [LyricLine] = []

        for line in lrc.split(separator: "\n", omittingEmptySubsequences: false) {
            let lineStr = String(line)
            let range = NSRange(lineStr.startIndex..., in: lineStr)
            let matches = regex.matches(in: lineStr, range: range)

            guard !matches.isEmpty else { continue }

            // Verify the matches are contiguous from the start of the line
            var expectedLoc = 0
            var valid = true
            for match in matches {
                if match.range.location != expectedLoc {
                    valid = false
                    break
                }
                expectedLoc = match.range.location + match.range.length
            }

            // If not all leading or a non-numeric tag like [ti:Title] snuck in, skip
            guard valid else { continue }

            let textStart = String.Index(utf16Offset: expectedLoc, in: lineStr)
            let text = lineStr[textStart...].trimmingCharacters(in: .whitespaces)
            guard !text.isEmpty else { continue }

            for match in matches {
                let minute = Int(lineStr[Range(match.range(at: 1), in: lineStr)!])!
                let second = Int(lineStr[Range(match.range(at: 2), in: lineStr)!])!
                let fractionStr = match.range(at: 3).location != NSNotFound
                    ? lineStr[Range(match.range(at: 3), in: lineStr)!]
                    : nil

                let time: Double
                if let frac = fractionStr {
                    let fractionValue = Double(frac)!
                    // Number of digits determines precision: 1 digit = tenths, 2 digits = hundredths
                    let divisor = pow(10.0, Double(frac.count))
                    time = Double(minute * 60 + second) + fractionValue / divisor
                } else {
                    time = Double(minute * 60 + second)
                }

                results.append(LyricLine(time: time, text: text))
            }
        }

        return results.sorted { $0.time < $1.time }
    }
}