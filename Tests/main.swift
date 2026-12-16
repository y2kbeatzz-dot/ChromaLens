import Foundation
func expect(_ condition: @autoclosure () -> Bool, _ description: String) {
    if !condition() { fatalError("Failed: " + description) }
}
expect(RGB(1, 0, 0).hex == "#FF0000", "hex red")
expect(RGB(0.5, 0, 1).rgb == "rgb(128, 0, 255)", "RGB rounding")
expect(RGB(0, 1, 0).hsl == "hsl(120°, 100%, 50%)", "HSL green")
expect(RGB(0, 0, 0).cmyk == "0%, 0%, 0%, 100%", "CMYK black")
expect(RGB(1, 1, 1).cmyk == "0%, 0%, 0%, 0%", "CMYK white")
expect(RGB(0, 0, 0).contrastWithWhite == 21, "black-white contrast")
var tracker = ScanTracker()
let background = RGB(0.5, 0.5, 0.5), red = RGB(0.8, 0.1, 0.1)
func tick(_ color: RGB, _ time: Double, auto: Bool = true) -> RGB? {
    tracker.ingest(color, at: time, automatic: auto, threshold: 0.10, hold: 0.7)
}
expect(tick(background, 0) == nil, "warming")
expect(tick(background, 1.2) == nil && tracker.phase == .ready, "armed")
expect(tick(red, 2) == nil, "candidate")
expect(tick(red, 2.8) != nil, "stable capture")
expect(tick(red, 3.8) == nil, "no duplicate")
expect(tick(background, 4) == nil, "background rearm")
expect(tick(red, 5) == nil, "new object")
expect(tick(red, 5.8) != nil, "repeat after removal")
tracker.reset()
tracker.requestScan()
expect(tick(red, 6, auto: false) == nil, "manual starts")
expect(tick(red, 6.8, auto: false) != nil, "manual locks")
print("Color conversions and scan tracker tests passed.")

expect(RGB(hex: "#33CC99")?.hex == "#33CC99", "parse hex")
expect(RGB(hex: "not-a-color") == nil, "reject malformed hex")
expect(RGB.fromHSL(120, 1, 0.5).hex == "#00FF00", "HSL creation")
expect(RGB.fromHSL(-120, 1, 0.5).hex == "#0000FF", "Hue wrap")
expect(RGB(1, 1, 1).contrast(with: RGB(0, 0, 0)) == 21, "contrast ratio")
expect(RGB(hex: "#202C53")!.descriptiveName == "Midnight blue", "approximate color name")
print("Palette studio tests passed.")

let legacyRecord = ScanRecord(rgb: RGB(0.2, 0.4, 0.6), name: "Ocean", notes: "Sample", collection: "Design", snapshot: Data([1, 2, 3]))
let cleanRecord = legacyRecord.colorOnly
expect(cleanRecord.snapshot == nil, "strip legacy image")
expect(cleanRecord.id == legacyRecord.id && cleanRecord.date == legacyRecord.date && cleanRecord.rgb == legacyRecord.rgb && cleanRecord.name == "Ocean" && cleanRecord.notes == "Sample" && cleanRecord.collection == "Design", "preserve all color metadata")
expect(legacyRecord.snapshot != nil, "color-only export doesn't silently remove existing photos")
let encodedClean = try! JSONEncoder().encode([cleanRecord])
expect(!String(decoding: encodedClean, as: UTF8.self).contains("\"snapshot\""), "encoded color-only export has no snapshot key")
expect(ScanRecord(rgb: RGB(0.1, 0.1, 0.1), name: "New").snapshot == nil, "new scans contain no image")
print("Color-only library privacy tests passed.")

expect(MusicTextTools.isUPC("720642462928"), "valid album UPC")
expect(MusicTextTools.isUPC("0720642462928"), "valid EAN")
expect(!MusicTextTools.isUPC("720642462929"), "reject invalid check digit")
expect(!MusicTextTools.isUPC("abc123"), "reject non-barcode text")
expect(MusicTextTools.cleanedLines(["  Artist  ", "Album", "PARENTAL ADVISORY", "Artist", "720642462928"]) == ["Artist", "Album"], "clean cover OCR suggestions")
print("Music barcode and OCR text tests passed.")
