import SwiftUI
import Vision
import AppKit
import Combine

private let recognitionPanel = Color(red: 0.09, green: 0.10, blue: 0.13)
private let recognitionAccent = Color(red: 0.48, green: 0.90, blue: 0.81)

struct DecodedCode: Identifiable, Codable, Equatable {
    var id = UUID()
    let text: String
    let kind: String
    var date = Date()
    var webURL: URL? {
        guard let url = URL(string: text.trimmingCharacters(in: .whitespacesAndNewlines)),
              let scheme = url.scheme?.lowercased(), ["https","http"].contains(scheme), url.host != nil else { return nil }
        return url
    }
}

final class CodeHistory: ObservableObject {
    @Published private(set) var saved: [DecodedCode] = []
    @Published var error: String?
    init() {
        if let data = UserDefaults.standard.data(forKey: "ChromaLens.BarcodeHistory"),
           let decoded = try? JSONDecoder().decode([DecodedCode].self, from: data) { saved = decoded }
    }
    func save(_ code: DecodedCode) {
        if !saved.contains(where: { $0.text == code.text && $0.kind == code.kind }) {
            saved.insert(code, at: 0); persist()
        }
    }
    func delete(_ id: UUID) { saved.removeAll { $0.id == id }; persist() }
    private func persist() {
        do { UserDefaults.standard.set(try JSONEncoder().encode(saved), forKey: "ChromaLens.BarcodeHistory"); error = nil }
        catch { self.error = "Could not save code history." }
    }
}

final class CodeDetector: ObservableObject {
    @Published private(set) var results: [DecodedCode] = []
    @Published var status = "Point the camera at a QR code or barcode"
    private var busy = false
    private var last = 0.0
    private var generation = 0

    func reset() {
        generation += 1
        results = []; status = "Ready to scan"
    }
    func analyze(_ image: CGImage, sound: Bool, force: Bool = false) {
        let now = ProcessInfo.processInfo.systemUptime
        guard !busy, force || now-last > 0.55 else { return }
        last = now; busy = true
        let job = generation
        DispatchQueue.global(qos: .userInitiated).async {
            let request = VNDetectBarcodesRequest()
            do {
                try VNImageRequestHandler(cgImage: image, options: [:]).perform([request])
                let decoded: [DecodedCode] = (request.results ?? []).compactMap { observation in
                    guard let payload = observation.payloadStringValue, !payload.isEmpty else { return nil }
                    return DecodedCode(text: payload, kind: observation.symbology.rawValue)
                }
                DispatchQueue.main.async {
                    self.busy = false
                    guard job == self.generation else { return }
                    let newCodes = decoded.filter { item in !self.results.contains(where: { $0.text == item.text && $0.kind == item.kind }) }
                    if !newCodes.isEmpty {
                        self.results.insert(contentsOf: newCodes, at: 0)
                        self.status = "Code detected"
                        if sound { NSSound(named: NSSound.Name("Glass"))?.play() }
                    } else if force { self.status = decoded.isEmpty ? "No readable code in this image" : "Already detected" }
                }
            } catch {
                DispatchQueue.main.async { self.busy = false; self.status = "Could not scan image: \(error.localizedDescription)" }
            }
        }
    }
}

struct CodesPage: View {
    @ObservedObject var scanner: ScannerModel
    @ObservedObject var history: CodeHistory
    @StateObject private var detector = CodeDetector()
    @State private var live = true
    @State private var imported: CGImage?
    @State private var copied = ""
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("QR & Barcodes").font(.system(size: 30, weight: .semibold))
                Text("QR, EAN, UPC-compatible, Code 128, Data Matrix, PDF417 and other supported formats.").foregroundStyle(.secondary).font(.caption)
                HStack(alignment: .top, spacing: 18) {
                    VStack(alignment: .leading, spacing: 12) {
                        UtilityCamera(scanner: scanner, importedImage: imported)
                        HStack {
                            Toggle("Live detection", isOn: $live).toggleStyle(.switch).tint(recognitionAccent)
                                .onChange(of: live) { value in if value { imported = nil } }
                            Spacer()
                            Button("Import image") {
                                if let image = chooseImage() {
                                    live = false; imported = image; detector.analyze(image, sound: scanner.settings.sound, force: true)
                                }
                            }
                            Button("Clear") { detector.reset(); copied = "" }
                        }.font(.caption)
                        Label(detector.status, systemImage: "qrcode.viewfinder").foregroundStyle(.secondary).font(.caption)
                        Text("Decoded contents are processed locally. Links are never opened automatically. Save only codes you want to keep.").font(.caption).foregroundStyle(.secondary)
                    }
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Detected codes").font(.headline)
                        if detector.results.isEmpty { Text("Scanned data appears here.").font(.caption).foregroundStyle(.secondary) }
                        ForEach(detector.results) { item in
                            codeCard(item, saved: false)
                        }
                        Divider()
                        Text("Saved codes").font(.headline)
                        if history.saved.isEmpty { Text("No saved codes.").font(.caption).foregroundStyle(.secondary) }
                        ForEach(history.saved) { item in codeCard(item, saved: true) }
                        if let error = history.error { Text(error).font(.caption).foregroundStyle(.orange) }
                    }.padding(15).frame(width: 300, alignment: .leading).background(recognitionPanel, in: RoundedRectangle(cornerRadius: 15))
                }
            }.padding(25).padding(.top, 17)
        }
        .onReceive(scanner.$frame) { frame in if live, let frame { detector.analyze(frame, sound: scanner.settings.sound) } }
        .onDisappear { detector.reset() }
    }
    func codeCard(_ code: DecodedCode, saved: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(code.kind.replacingOccurrences(of: "VNBarcodeSymbology", with: "")).font(.caption2.weight(.bold)).foregroundStyle(recognitionAccent)
            Text(code.text).font(.system(.caption, design: .monospaced)).textSelection(.enabled).lineLimit(8)
            HStack {
                Button(copied == code.text ? "Copied" : "Copy") { scanner.copy(code.text, label: "code"); copied = code.text }
                if let url = code.webURL { Link("Open link", destination: url).font(.caption) }
                Spacer()
                if saved {
                    Button(role: .destructive) { history.delete(code.id) } label: { Image(systemName: "trash") }.buttonStyle(.plain)
                } else {
                    Button("Save") { history.save(code) }.disabled(history.saved.contains(where: { $0.text == code.text && $0.kind == code.kind }))
                }
            }.font(.caption)
        }.padding(10).background(.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 10))
    }
}
