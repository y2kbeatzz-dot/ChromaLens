import Foundation
import CoreGraphics

extension RGB {
    init?(hex: String) {
        let cleaned = hex.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "#", with: "")
        guard cleaned.count == 6, let packed = UInt32(cleaned, radix: 16) else { return nil }
        self.init(Double((packed >> 16) & 255) / 255, Double((packed >> 8) & 255) / 255, Double(packed & 255) / 255)
    }
    var components: (h: Double, s: Double, l: Double) {
        let hi = max(r,g,b), lo = min(r,g,b), d = hi-lo, l = (hi+lo)/2
        if d < 0.000001 { return (0, 0, l) }
        let s = d / (1-abs(2*l-1))
        var h = 0.0
        if hi == r { h = ((g-b)/d).truncatingRemainder(dividingBy: 6) }
        else if hi == g { h = (b-r)/d+2 }
        else { h = (r-g)/d+4 }
        h = (h*60+360).truncatingRemainder(dividingBy: 360)
        return (h,s,l)
    }
    static func fromHSL(_ hue: Double, _ saturation: Double, _ lightness: Double) -> RGB {
        let h = (hue.truncatingRemainder(dividingBy: 360)+360).truncatingRemainder(dividingBy: 360)
        let s = min(1,max(0,saturation)), l = min(1,max(0,lightness))
        let c = (1-abs(2*l-1))*s, x = c*(1-abs((h/60).truncatingRemainder(dividingBy: 2)-1)), m = l-c/2
        switch h {
        case 0..<60: return RGB(c+m,x+m,m)
        case 60..<120: return RGB(x+m,c+m,m)
        case 120..<180: return RGB(m,c+m,x+m)
        case 180..<240: return RGB(m,x+m,c+m)
        case 240..<300: return RGB(x+m,m,c+m)
        default: return RGB(c+m,m,x+m)
        }
    }
    func metric(to other: RGB) -> Double { pow(r-other.r,2)+pow(g-other.g,2)+pow(b-other.b,2) }
    func contrast(with other: RGB) -> Double {
        (max(relativeLuminance,other.relativeLuminance)+0.05)/(min(relativeLuminance,other.relativeLuminance)+0.05)
    }
    var descriptiveName: String {
        let names: [(String,String)] = [
            ("Black","#101013"),("White","#FAFAFA"),("Charcoal","#34353B"),("Slate gray","#76808D"),
            ("Silver","#BFC4CA"),("Crimson","#B51D3B"),("Scarlet","#F3292C"),("Coral","#F87B68"),
            ("Rose","#DF759B"),("Blush","#F3B8C8"),("Peach","#F4B184"),("Orange","#F18B24"),
            ("Amber","#F0BB35"),("Lemon","#F4EB58"),("Cream","#F4E7C7"),("Sand","#C0A27D"),
            ("Brown","#754D35"),("Olive","#7E8238"),("Sage green","#92AA87"),("Forest green","#22583B"),
            ("Emerald","#21A76A"),("Lime","#A1D736"),("Mint","#9FE6BF"),("Teal","#1F8A91"),
            ("Turquoise","#34C9C8"),("Sky blue","#83C6F1"),("Royal blue","#375DCE"),("Midnight blue","#202C53"),
            ("Lavender","#B8A9E6"),("Violet","#8552C0"),("Plum","#673B6B"),("Magenta","#C937A5")
        ]
        return names.min { metric(to: RGB(hex: $0.1)!) < metric(to: RGB(hex: $1.1)!) }?.0 ?? "Custom color"
    }
}

enum PaletteExtractor {
    static func extract(_ image: CGImage, count: Int = 5) -> [RGB] {
        let size = 64
        var bytes = [UInt8](repeating: 0, count: size*size*4)
        let rendered = bytes.withUnsafeMutableBytes { ptr -> Bool in
            guard let space = CGColorSpace(name: CGColorSpace.sRGB),
                  let context = CGContext(data: ptr.baseAddress, width: size, height: size, bitsPerComponent: 8,
                    bytesPerRow: size*4, space: space, bitmapInfo: CGBitmapInfo.byteOrder32Big.rawValue | CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            context.interpolationQuality = .medium
            context.draw(image, in: CGRect(x: 0,y: 0,width: CGFloat(size),height: CGFloat(size)))
            return true
        }
        guard rendered else { return [] }
        var pixels: [RGB] = []
        for i in stride(from: 0, to: bytes.count, by: 4) {
            let alpha = Double(bytes[i+3])/255
            if alpha > 0.12 {
                pixels.append(RGB(Double(bytes[i])/255/alpha,Double(bytes[i+1])/255/alpha,Double(bytes[i+2])/255/alpha))
            }
        }
        guard !pixels.isEmpty else { return [] }
        var centers = [pixels[pixels.count/2]]
        for _ in 1..<max(1,min(8,count)) {
            guard let next = pixels.max(by: { left,right in
                (centers.map { $0.metric(to: left) }.min() ?? 0) < (centers.map { $0.metric(to: right) }.min() ?? 0)
            }), centers.allSatisfy({ $0.metric(to: next) > 0.001 }) else { break }
            centers.append(next)
        }
        var counts = [Int](repeating: 0, count: centers.count)
        for _ in 0..<8 {
            counts = [Int](repeating: 0, count: centers.count)
            var sums = [(Double,Double,Double)](repeating: (0,0,0), count: centers.count)
            for p in pixels {
                let i = centers.indices.min { centers[$0].metric(to: p) < centers[$1].metric(to: p) } ?? 0
                counts[i] += 1; sums[i].0 += p.r; sums[i].1 += p.g; sums[i].2 += p.b
            }
            for i in centers.indices where counts[i] > 0 {
                let n = Double(counts[i]); centers[i] = RGB(sums[i].0/n,sums[i].1/n,sums[i].2/n)
            }
        }
        return centers.indices.filter { counts[$0] > 0 }.sorted { counts[$0] > counts[$1] }.map { centers[$0] }
    }
}
