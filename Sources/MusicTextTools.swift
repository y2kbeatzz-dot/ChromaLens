import Foundation

enum MusicTextTools {
    static func isUPC(_ text: String) -> Bool {
        let chars = Array(text)
        guard chars.count == 12 || chars.count == 13, chars.allSatisfy({ $0.isASCII && $0.isNumber }),
              let check = chars.last?.wholeNumberValue else { return false }
        let digits = chars.dropLast().reversed().enumerated().reduce(0) { partial, pair in
            partial + (pair.element.wholeNumberValue ?? 0) * (pair.offset.isMultiple(of: 2) ? 3 : 1)
        }
        return (10 - digits % 10) % 10 == check
    }
    static func cleanedLines(_ lines: [String]) -> [String] {
        let noise = ["parental advisory", "explicit content", "all rights reserved", "compact disc", "made in", "www.", "http", "copyright"]
        var seen = Set<String>()
        return lines.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter {
            let lower = $0.lowercased()
            return $0.count >= 2 && !noise.contains(where: { lower.contains($0) }) && !isUPC($0) && seen.insert(lower).inserted
        }
    }
}
