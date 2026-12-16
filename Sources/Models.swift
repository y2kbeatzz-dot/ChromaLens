import SwiftUI
import AppKit
import AVFoundation

extension RGB {
    var color: Color { Color(red: r, green: g, blue: b) }
    var foreground: Color { contrastWithBlack >= contrastWithWhite ? .black : .white }
    var codes: [(String, String)] { [("HEX", hex), ("RGB", rgb), ("HSL", hsl), ("CMYK", cmyk)] }
    var allCodes: String { codes.map { "\($0.0): \($0.1)" }.joined(separator: "\n") }
}

struct ScanRecord: Codable, Identifiable, Equatable {
    var id = UUID()
    var date = Date()
    var rgb: RGB
    var name: String
    var notes = ""
    var collection = ""
    var snapshot: Data?
}

struct Preferences: Codable, Equatable {
    var autoScan = true
    var autoSave = true
    var snapshots = true
    var sound = true
    var illumination = true
    var lightLevel = 1.0
    var threshold = 0.12
    var hold = 0.85
    var sampleFraction = 0.10
    var whiteReference: RGB?
}

final class ScanLibrary: ObservableObject {
    @Published private(set) var records: [ScanRecord] = []
    @Published var error: String?
    let storageURL: URL

    init() {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let folder = base.appendingPathComponent("ChromaLens", isDirectory: true)
        storageURL = folder.appendingPathComponent("Scans.json")
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            if FileManager.default.fileExists(atPath: storageURL.path) {
                records = try JSONDecoder().decode([ScanRecord].self, from: Data(contentsOf: storageURL))
            }
        } catch {
            self.error = "Could not load your library. The existing file was not replaced: \(error.localizedDescription)"
        }
    }

    @discardableResult func save(_ item: ScanRecord) -> Bool {
        var proposed = records
        if let index = proposed.firstIndex(where: { $0.id == item.id }) { proposed[index] = item }
        else { proposed.insert(item, at: 0) }
        return persist(proposed)
    }

    func delete(_ id: UUID) { _ = persist(records.filter { $0.id != id }) }

    private func persist(_ proposed: [ScanRecord]) -> Bool {
        guard error == nil || !FileManager.default.fileExists(atPath: storageURL.path) || !records.isEmpty else { return false }
        do {
            let data = try JSONEncoder().encode(proposed)
            try FileManager.default.createDirectory(at: storageURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            try data.write(to: storageURL, options: .atomic)
            records = proposed; error = nil
            return true
        } catch {
            self.error = "Could not save library: \(error.localizedDescription)"
            return false
        }
    }

    func export(asJSON: Bool) {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = asJSON ? "ChromaLens-Scans.json" : "ChromaLens-Scans.csv"
        panel.canCreateDirectories = true
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            if asJSON {
                let encoder = JSONEncoder(); encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
                encoder.dateEncodingStrategy = .iso8601
                try encoder.encode(records).write(to: url, options: .atomic)
            } else {
                func field(_ text: String) -> String { "\"" + text.replacingOccurrences(of: "\"", with: "\"\"") + "\"" }
                let header = "Name,Collection,HEX,RGB,HSL,CMYK,Date,Notes"
                let formatter = ISO8601DateFormatter()
                let rows = records.map { item in
                    [item.name, item.collection, item.rgb.hex, item.rgb.rgb, item.rgb.hsl, item.rgb.cmyk,
                     formatter.string(from: item.date), item.notes].map(field).joined(separator: ",")
                }
                try ([header] + rows).joined(separator: "\n").write(to: url, atomically: true, encoding: .utf8)
            }
        } catch { self.error = "Export failed: \(error.localizedDescription)" }
    }
}

final class ScannerModel: ObservableObject {
    let library = ScanLibrary()
    private let engine = CameraEngine()
    private var tracker = ScanTracker()
    private var rawSample: RGB?
    private var active = false
    private var colorScanning = true
    @Published private(set) var frame: CGImage?
    @Published private(set) var liveColor: RGB?
    @Published private(set) var current: ScanRecord?
    @Published private(set) var phase: ScanPhase = .warming
    @Published var cameraError: String?
    @Published var notice = ""
    @Published var target = CGPoint(x: 0.5, y: 0.5)
    @Published var cameraID = ""
    @Published var cameras: [AVCaptureDevice] = []
    @Published var settings = Preferences() {
        didSet {
            if let encoded = try? JSONEncoder().encode(settings) { UserDefaults.standard.set(encoded, forKey: "ChromaLens.Preferences") }
            if oldValue.sampleFraction != settings.sampleFraction {
                engine.setTarget(target, fraction: settings.sampleFraction)
                tracker.reset(); phase = tracker.phase
            }
            if oldValue.lightLevel != settings.lightLevel || oldValue.illumination != settings.illumination || oldValue.whiteReference != settings.whiteReference {
                tracker.reset(); phase = tracker.phase
            }
        }
    }

    init() {
        if let data = UserDefaults.standard.data(forKey: "ChromaLens.Preferences"), let decoded = try? JSONDecoder().decode(Preferences.self, from: data) {
            settings = decoded
        }
        refreshDevices()
        engine.onFrame = { [weak self] frame in self?.receive(frame) }
        engine.onStatus = { [weak self] error in
            guard let self, self.active else { return }
            self.cameraError = error
        }
    }

    func refreshDevices() {
        cameras = CameraEngine.devices()
        if !cameras.contains(where: { $0.uniqueID == cameraID }) {
            cameraID = AVCaptureDevice.default(for: .video)?.uniqueID ?? cameras.first?.uniqueID ?? ""
        }
    }

    func startCamera(colorScanning: Bool? = nil) {
        if let colorScanning { self.colorScanning = colorScanning }
        active = true
        cameraError = nil; frame = nil; rawSample = nil; liveColor = nil
        tracker.reset(); phase = tracker.phase
        if AVCaptureDevice.authorizationStatus(for: .video) == .notDetermined {
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                DispatchQueue.main.async {
                    guard let self, self.active else { return }
                    if granted { self.refreshDevices(); self.startCamera() }
                    else { self.cameraError = "Camera access was denied. Enable ChromaLens in System Settings." }
                }
            }
            return
        }
        engine.setTarget(target, fraction: settings.sampleFraction)
        engine.start(deviceID: cameraID, highResolution: !self.colorScanning)
    }

    func stopCamera() {
        active = false; engine.stop(); frame = nil; rawSample = nil; liveColor = nil
    }

    func retarget(_ point: CGPoint) {
        target = point
        engine.setTarget(point, fraction: settings.sampleFraction)
        tracker.reset(); phase = tracker.phase
    }

    func resetScanner() {
        tracker.reset(); phase = tracker.phase; current = nil; notice = "Rearming scanner. Keep the target clear."
    }

    func manualScan() {
        guard frame != nil, colorScanning else { return }
        tracker.requestScan(); phase = tracker.phase; notice = ""
    }

    func calibrate() {
        guard let rawSample, min(rawSample.r, rawSample.g, rawSample.b) >= 0.30 else {
            notice = "Hold a well-lit white card over the target before calibrating."
            return
        }
        settings.whiteReference = rawSample
        notice = "White reference saved. Remove the card and rearm before scanning."
    }

    private func receive(_ newFrame: CameraFrame) {
        guard active else { return }
        frame = newFrame.image
        rawSample = newFrame.sample
        let corrected = newFrame.sample.corrected(using: settings.whiteReference)
        liveColor = corrected
        guard colorScanning else { return }
        let result = tracker.ingest(corrected, at: newFrame.timestamp, automatic: settings.autoScan,
                                    threshold: settings.threshold, hold: settings.hold)
        if phase != tracker.phase { phase = tracker.phase }
        if let result {
            var snapshot: Data?
            if settings.snapshots {
                snapshot = NSBitmapImageRep(cgImage: newFrame.image).representation(using: .jpeg, properties: [.compressionFactor: 0.75])
            }
            let item = ScanRecord(rgb: result, name: result.hex, snapshot: snapshot)
            current = item
            notice = "Color captured"
            if settings.autoSave { saveCurrent() }
            if settings.sound {
                if let sound = NSSound(named: NSSound.Name("Glass")) { sound.play() } else { NSSound.beep() }
            }
        }
    }

    func saveCurrent() {
        guard let current else { return }
        notice = library.save(current) ? "Saved to Scan Library" : "Could not save. Check the library."
    }

    func copy(_ value: String, label: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(value, forType: .string)
        notice = "Copied \(label)"
    }
}
