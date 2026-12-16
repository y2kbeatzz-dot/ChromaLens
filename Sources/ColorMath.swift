import Foundation

struct RGB: Codable, Equatable {
    var r: Double
    var g: Double
    var b: Double

    init(_ r: Double, _ g: Double, _ b: Double) {
        self.r = min(1, max(0, r)); self.g = min(1, max(0, g)); self.b = min(1, max(0, b))
    }

    var red: Int { Int((r * 255).rounded()) }
    var green: Int { Int((g * 255).rounded()) }
    var blue: Int { Int((b * 255).rounded()) }
    var hex: String { String(format: "#%02X%02X%02X", red, green, blue) }
    var rgb: String { "rgb(\(red), \(green), \(blue))" }
    var hsl: String {
        let maxV = max(r, g, b), minV = min(r, g, b), d = maxV - minV
        let light = (maxV + minV) / 2
        var hue = 0.0, saturation = 0.0
        if d > 0.000001 {
            saturation = d / (1 - abs(2 * light - 1))
            if maxV == r { hue = ((g - b) / d).truncatingRemainder(dividingBy: 6) }
            else if maxV == g { hue = (b - r) / d + 2 }
            else { hue = (r - g) / d + 4 }
            hue *= 60
            if hue < 0 { hue += 360 }
        }
        return "hsl(\(Int(hue.rounded()) % 360)°, \(Int((saturation * 100).rounded()))%, \(Int((light * 100).rounded()))%)"
    }
    var cmyk: String {
        let k = 1 - max(r, g, b)
        if k > 0.999999 { return "0%, 0%, 0%, 100%" }
        let c = (1 - r - k) / (1 - k), m = (1 - g - k) / (1 - k), y = (1 - b - k) / (1 - k)
        return [c, m, y, k].map { "\(Int(($0 * 100).rounded()))%" }.joined(separator: ", ")
    }
    var relativeLuminance: Double {
        func linear(_ x: Double) -> Double { x <= 0.04045 ? x / 12.92 : pow((x + 0.055) / 1.055, 2.4) }
        return 0.2126 * linear(r) + 0.7152 * linear(g) + 0.0722 * linear(b)
    }
    var contrastWithWhite: Double { 1.05 / (relativeLuminance + 0.05) }
    var contrastWithBlack: Double { (relativeLuminance + 0.05) / 0.05 }
    func distance(to other: RGB) -> Double {
        max(abs(r - other.r), abs(g - other.g), abs(b - other.b))
    }
    func blended(with other: RGB, weight: Double) -> RGB {
        RGB(r + (other.r - r) * weight, g + (other.g - g) * weight, b + (other.b - b) * weight)
    }
    func corrected(using white: RGB?) -> RGB {
        guard let w = white else { return self }
        return RGB(r / max(w.r, 0.20), g / max(w.g, 0.20), b / max(w.b, 0.20))
    }
}

enum ScanPhase: Equatable {
    case warming, ready, scanning(Double), captured
}

struct ScanTracker {
    private(set) var phase: ScanPhase = .warming
    private var background: RGB?
    private var reference: RGB?
    private var candidate: RGB?
    private var candidateStart: TimeInterval = 0
    private var warmStart: TimeInterval?
    private var manual = false

    mutating func reset() { self = ScanTracker() }
    mutating func requestScan() {
        manual = true; candidate = nil; phase = .scanning(0)
    }

    mutating func ingest(_ value: RGB, at now: TimeInterval, automatic: Bool,
                         threshold: Double, hold: Double) -> RGB? {
        if background == nil && !manual {
            if warmStart == nil { warmStart = now }
            if reference == nil { reference = value }
            else { reference = reference!.blended(with: value, weight: 0.25) }
            if now - (warmStart ?? now) >= 1.1 {
                background = reference; phase = .ready
            }
            return nil
        }
        if !automatic && !manual {
            candidate = nil
            if case .captured = phase {} else { phase = .ready }
            return nil
        }
        if !manual, let background, value.distance(to: background) < threshold * 0.55 {
            reference = background
            candidate = nil; phase = .ready
            return nil
        }
        if !manual, let reference, value.distance(to: reference) < threshold {
            candidate = nil
            if case .captured = phase {} else { phase = .ready }
            return nil
        }
        let tolerance = min(0.045, threshold * 0.45)
        if let candidate, candidate.distance(to: value) <= tolerance {
            self.candidate = candidate.blended(with: value, weight: 0.16)
        } else {
            candidate = value; candidateStart = now
        }
        let progress = min(1, max(0, (now - candidateStart) / max(hold, 0.25)))
        phase = .scanning(progress)
        guard progress >= 1, let result = candidate else { return nil }
        reference = result
        if background == nil { background = result }
        candidate = nil; manual = false; phase = .captured
        return result
    }
}
