import SwiftUI
import AppKit
import UniformTypeIdentifiers
import Vision
import AVFoundation
import Combine

private let utilityPanel = Color(red: 0.09, green: 0.10, blue: 0.13)
private let utilityAccent = Color(red: 0.48, green: 0.90, blue: 0.81)

func chooseImage() -> CGImage? {
    let picker = NSOpenPanel()
    picker.allowedContentTypes = [.image]
    picker.allowsMultipleSelection = false
    guard picker.runModal() == .OK, let url = picker.url, let image = NSImage(contentsOf: url) else { return nil }
    var rect = CGRect(origin: .zero, size: image.size)
    return image.cgImage(forProposedRect: &rect, context: nil, hints: nil)
}

struct UtilityCamera: View {
    @ObservedObject var scanner: ScannerModel
    var importedImage: CGImage? = nil
    var body: some View {
        VStack(spacing: 9) {
            ZStack {
                RoundedRectangle(cornerRadius: 16).fill(scanner.settings.illumination ? Color(white: scanner.settings.lightLevel) : utilityPanel)
                if let importedImage {
                    Image(decorative: importedImage, scale: 1).resizable().scaledToFit()
                        .clipShape(RoundedRectangle(cornerRadius: 10)).padding(20)
                } else {
                    VStack(spacing: 9) {
                        Image(systemName: "eye.slash").font(.system(size: 32, weight: .light))
                        Text("Camera preview hidden").font(.headline)
                        Text(scanner.cameraError ?? (scanner.frame != nil ? "Camera active · ready to scan" : "Waiting for camera"))
                            .font(.caption).multilineTextAlignment(.center)
                        Text("Hold the item in front of the camera.").font(.caption2)
                    }.foregroundStyle(scanner.settings.illumination ? Color.black : .white).padding(18)
                }
            }.frame(height: 260)
            HStack {
                Picker("Camera", selection: $scanner.cameraID) {
                    if scanner.cameras.isEmpty { Text("No camera").tag("") }
                    ForEach(scanner.cameras, id: \.uniqueID) { Text($0.localizedName).tag($0.uniqueID) }
                }.labelsHidden().onChange(of: scanner.cameraID) { _ in scanner.startCamera() }
                Button { scanner.refreshDevices(); scanner.startCamera() } label: { Image(systemName: "arrow.clockwise") }
                    .help("Restart camera")
                Toggle("Light", isOn: $scanner.settings.illumination).toggleStyle(.switch).tint(utilityAccent)
            }.font(.caption)
        }
    }
}

struct PaletteStudio: View {
    @ObservedObject var scanner: ScannerModel
    @ObservedObject var library: ScanLibrary
    @State private var selected = RGB(0.37,0.70,0.65)
    @State private var palette: [RGB] = []
    @State private var contrastColor = RGB(0.06,0.07,0.10)
    @State private var imported: CGImage?
    @State private var hex = "#5EB3A6"
    @State private var comparison = "#101219"
    @State private var sampler: NSColorSampler?
    @State private var message = ""
    @State private var busy = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("Palette Studio").font(.system(size: 30, weight: .semibold))
                HStack(alignment: .top, spacing: 18) {
                    VStack(alignment: .leading, spacing: 12) {
                        UtilityCamera(scanner: scanner, importedImage: imported)
                        HStack {
                            Button("Camera palette") {
                                if let frame = scanner.frame { imported = nil; extract(frame) }
                            }.disabled(scanner.frame == nil || busy)
                            Button("Import image") {
                                if let image = chooseImage() { imported = image; extract(image) }
                            }.disabled(busy)
                            Spacer()
                            Button {
                                let picker = NSColorSampler(); sampler = picker
                                picker.show { result in
                                    DispatchQueue.main.async {
                                        if let c = result?.usingColorSpace(.sRGB) {
                                            choose(RGB(Double(c.redComponent),Double(c.greenComponent),Double(c.blueComponent)))
                                            message = "Screen color picked"
                                        }
                                        sampler = nil
                                    }
                                }
                            } label: { Label("Eyedropper", systemImage: "eyedropper") }
                        }
                        if busy { ProgressView("Extracting palette…").controlSize(.small) }
                        Text("Dominant colors").font(.headline)
                        if palette.isEmpty { Text("Capture a frame or import an image to extract a palette.").font(.caption).foregroundStyle(.secondary) }
                        else {
                            swatches(palette)
                            Button("Copy palette") { scanner.copy(palette.map(\.hex).joined(separator: ", "), label: "palette"); message = "Palette copied" }
                            Button("Save palette to library") {
                                let group = "Palette " + Date().formatted(date: .numeric, time: .shortened)
                                var saved = 0
                                for color in palette { if library.save(ScanRecord(rgb: color, name: color.descriptiveName, collection: group)) { saved += 1 } }
                                message = "Saved \(saved) of \(palette.count) colors"
                            }
                        }
                        Text("Color harmony").font(.headline)
                        let h = selected.components
                        swatches([selected, RGB.fromHSL(h.h+180,h.s,h.l), RGB.fromHSL(h.h+30,h.s,h.l), RGB.fromHSL(h.h-30,h.s,h.l), RGB.fromHSL(h.h+120,h.s,h.l)])
                        Text(message).font(.caption).foregroundStyle(.secondary)
                    }
                    VStack(alignment: .leading, spacing: 14) {
                        RoundedRectangle(cornerRadius: 14).fill(selected.color).frame(height: 104)
                            .overlay(VStack { Text(selected.hex).font(.system(size: 26, weight: .bold, design: .monospaced)); Text(selected.descriptiveName).font(.caption) }.foregroundStyle(selected.foreground))
                        HStack {
                            TextField("HEX", text: $hex).font(.system(.body, design: .monospaced))
                            Button("Use") { if let value = RGB(hex: hex) { choose(value) } else { message = "Enter a six-digit HEX code." } }
                            Button { scanner.copy(selected.hex, label: "HEX"); message = "Copied HEX" } label: { Image(systemName: "doc.on.doc") }
                        }
                        ForEach(selected.codes.indices, id: \.self) { index in
                            let code = selected.codes[index]
                            HStack {
                                Text(code.0).font(.caption2).foregroundStyle(.secondary)
                                Spacer()
                                Text(code.1).font(.system(size: 10, design: .monospaced)).textSelection(.enabled)
                                Button { scanner.copy(code.1, label: code.0); message = "Copied \(code.0)" } label: { Image(systemName: "doc.on.doc") }.buttonStyle(.plain)
                            }
                        }
                        adjust("Hue", key: 0, range: 0...360)
                        adjust("Saturation", key: 1, range: 0...1)
                        adjust("Lightness", key: 2, range: 0...1)
                        Button("Save color") {
                            message = library.save(ScanRecord(rgb: selected, name: selected.descriptiveName)) ? "Color saved" : "Unable to save color"
                        }.buttonStyle(.borderedProminent).tint(utilityAccent).foregroundStyle(.black)
                        if let closest = library.records.min(by: { selected.metric(to: $0.rgb) < selected.metric(to: $1.rgb) }) {
                            Divider()
                            Text("Closest saved color").font(.headline)
                            HStack {
                                RoundedRectangle(cornerRadius: 7).fill(closest.rgb.color).frame(width: 38,height: 38)
                                VStack(alignment: .leading) { Text(closest.name).font(.caption); Text(closest.rgb.hex).font(.caption2).foregroundStyle(.secondary) }
                                Spacer()
                                Button("Use") { choose(closest.rgb) }
                            }
                        }
                        Divider()
                        Text("Contrast checker").font(.headline)
                        HStack {
                            TextField("Background HEX", text: $comparison).font(.system(.caption, design: .monospaced))
                            Button("Check") { if let v = RGB(hex: comparison) { contrastColor = v } else { message = "Enter a six-digit background HEX code." } }
                        }
                        let ratio = selected.contrast(with: contrastColor)
                        RoundedRectangle(cornerRadius: 9).fill(contrastColor.color).frame(height: 63)
                            .overlay(Text("Aa  Preview").font(.title2.bold()).foregroundStyle(selected.color))
                        Text(String(format: "%.2f:1 · %@", ratio, ratio >= 4.5 ? "AA normal text" : ratio >= 3 ? "AA large text" : "Low contrast")).font(.caption)
                    }.padding(15).frame(width: 280).background(utilityPanel, in: RoundedRectangle(cornerRadius: 16))
                }
            }.padding(25).padding(.top, 17)
        }
    }

    func choose(_ color: RGB) { selected = color; hex = color.hex }
    func extract(_ image: CGImage) {
        busy = true; message = ""
        DispatchQueue.global(qos: .userInitiated).async {
            let colors = PaletteExtractor.extract(image)
            DispatchQueue.main.async { palette = colors; if let first = colors.first { choose(first) }; busy = false }
        }
    }
    func swatches(_ colors: [RGB]) -> some View {
        HStack(spacing: 6) {
            ForEach(colors.indices, id: \.self) { i in
                Button { choose(colors[i]) } label: {
                    VStack(spacing: 5) {
                        RoundedRectangle(cornerRadius: 8).fill(colors[i].color).frame(height: 55)
                        Text(colors[i].hex).font(.system(size: 9, design: .monospaced)).lineLimit(1)
                    }.frame(maxWidth: .infinity)
                }.buttonStyle(.plain)
            }
        }
    }
    func adjust(_ title: String, key: Int, range: ClosedRange<Double>) -> some View {
        VStack(alignment: .leading,spacing: 2) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Slider(value: Binding(get: { let h = selected.components; return [h.h,h.s,h.l][key] }, set: { v in
                var h = selected.components
                if key == 0 { h.h = v } else if key == 1 { h.s = v } else { h.l = v }
                choose(RGB.fromHSL(h.h,h.s,h.l))
            }), in: range).tint(utilityAccent)
        }
    }
}
