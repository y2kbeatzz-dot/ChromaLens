import SwiftUI
import AppKit

private let canvas = Color(red: 0.055, green: 0.061, blue: 0.082)
private let panel = Color(red: 0.09, green: 0.10, blue: 0.13)
private let ink = Color(red: 0.15, green: 0.17, blue: 0.22)
private let aqua = Color(red: 0.48, green: 0.90, blue: 0.81)

@main
struct ChromaLensApp: App {
    @StateObject private var scanner = ScannerModel()
    var body: some Scene {
        WindowGroup("ChromaLens") {
            MainView(scanner: scanner, library: scanner.library)
                .frame(minWidth: 860, minHeight: 620)
                .preferredColorScheme(.dark)
        }
        .defaultSize(width: 1180, height: 780)
        .windowStyle(.hiddenTitleBar)
        .commands {
            CommandMenu("Scanner") {
                Button("Scan Now") { scanner.manualScan() }.keyboardShortcut("s", modifiers: [.command, .shift])
                Button("Save Current Color") { scanner.saveCurrent() }.keyboardShortcut("s", modifiers: .command)
                Button("Copy HEX") {
                    if let item = scanner.current { scanner.copy(item.rgb.hex, label: "HEX") }
                }.keyboardShortcut("c", modifiers: [.command, .shift])
            }
        }
    }
}

enum Page: String, CaseIterable {
    case scanner = "Color Scanner", studio = "Palette Studio", codes = "QR & Barcodes", albums = "Music & Media", library = "Scan Library", settings = "Settings"
    var icon: String {
        switch self {
        case .scanner: return "viewfinder"
        case .studio: return "paintpalette"
        case .codes: return "qrcode.viewfinder"
        case .albums: return "music.note.list"
        case .library: return "square.stack"
        case .settings: return "slider.horizontal.3"
        }
    }
}

struct MainView: View {
    @ObservedObject var scanner: ScannerModel
    @ObservedObject var library: ScanLibrary
    @State private var page = Page.scanner
    @StateObject private var codeHistory = CodeHistory()

    var body: some View {
        HStack(spacing: 0) {
            sidebar
            Rectangle().fill(.white.opacity(0.07)).frame(width: 1)
            Group {
                switch page {
                case .scanner: ScannerPage(scanner: scanner, library: library)
                case .studio: PaletteStudio(scanner: scanner, library: library)
                case .codes: CodesPage(scanner: scanner, history: codeHistory)
                case .albums: AlbumPage(scanner: scanner)
                case .library: LibraryPage(scanner: scanner, library: library)
                case .settings: SettingsPage(scanner: scanner)
                }
            }.frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(canvas)
        .onAppear { scanner.startCamera() }
        .onDisappear { scanner.stopCamera() }
        .onChange(of: page) { newPage in
            if [.scanner, .studio, .codes, .albums].contains(newPage) {
                scanner.refreshDevices(); scanner.startCamera(colorScanning: newPage == .scanner)
            } else { scanner.stopCamera() }
        }
    }

    var sidebar: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                Image(systemName: "camera.aperture")
                    .font(.system(size: 28, weight: .medium))
                    .foregroundStyle(aqua)
                    .frame(width: 42, height: 43)
                    .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 13))
                VStack(alignment: .leading, spacing: 2) {
                    Text("ChromaLens").font(.system(size: 16, weight: .bold))
                    Text("SCAN STUDIO").font(.system(size: 9, weight: .semibold, design: .monospaced)).foregroundStyle(.secondary)
                }
            }.padding(.bottom, 19)

            ForEach(Page.allCases, id: \.self) { destination in
                Button { page = destination } label: {
                    HStack(spacing: 11) {
                        Image(systemName: destination.icon).font(.system(size: 15)).frame(width: 21)
                        Text(destination.rawValue).font(.system(size: 13, weight: .medium))
                        Spacer(minLength: 0)
                        if destination == .library && library.records.count > 0 {
                            Text("\(library.records.count)").font(.system(size: 11, design: .monospaced)).foregroundStyle(.secondary)
                        }
                    }
                    .padding(11)
                    .foregroundStyle(page == destination ? aqua : Color.secondary)
                    .background(page == destination ? aqua.opacity(0.11) : Color.clear, in: RoundedRectangle(cornerRadius: 11))
                }.buttonStyle(.plain)
            }
            Spacer()
            if [.scanner, .studio, .codes, .albums].contains(page) {
                HStack(spacing: 7) {
                    Circle().fill(scanner.frame != nil ? aqua : Color.gray).frame(width: 7, height: 7)
                    Text(scanner.frame != nil ? "Camera active" : "Camera offline").font(.caption)
                }.foregroundStyle(.secondary)
            }
            Divider()
            Text("ChromaLens 0.3.1").font(.caption2).foregroundStyle(.secondary)
            Text("by Ksyusha (Ксюша)").font(.caption2).foregroundStyle(.secondary)
        }
        .padding(.horizontal, 16).padding(.top, 48).padding(.bottom, 22)
        .frame(width: 195)
        .background(panel.opacity(0.57))
    }
}

struct ScannerPage: View {
    @ObservedObject var scanner: ScannerModel
    @ObservedObject var library: ScanLibrary
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                VStack(alignment: .leading, spacing: 5) {
                    Text("Capture color").font(.system(size: 30, weight: .semibold))
                    Text("Hold an object over the target. ChromaLens does the rest.")
                        .font(.system(size: 13)).foregroundStyle(.secondary)
                }
                Spacer()
                Toggle("Auto scan", isOn: $scanner.settings.autoScan).toggleStyle(.switch).tint(aqua)
                    .font(.system(size: 12, weight: .semibold))
            }
            HStack(alignment: .top, spacing: 18) {
                VStack(spacing: 12) {
                    CaptureStage(scanner: scanner)
                    HStack(spacing: 10) {
                        Button {
                            scanner.refreshDevices(); scanner.startCamera()
                        } label: { Image(systemName: "arrow.clockwise").frame(width: 23, height: 23) }
                        .help("Restart camera")
                        Picker("Camera", selection: $scanner.cameraID) {
                            if scanner.cameras.isEmpty { Text("No camera").tag("") }
                            ForEach(scanner.cameras, id: \.uniqueID) { device in Text(device.localizedName).tag(device.uniqueID) }
                        }.labelsHidden().frame(maxWidth: 190)
                        .onChange(of: scanner.cameraID) { _ in scanner.startCamera() }
                        Spacer(minLength: 4)
                        Button("Rearm") { scanner.resetScanner() }
                        Button {
                            scanner.manualScan()
                        } label: {
                            Label("Scan now", systemImage: "viewfinder").padding(.horizontal, 6).padding(.vertical, 5)
                        }.buttonStyle(.borderedProminent).tint(aqua).foregroundStyle(.black)
                        .disabled(scanner.frame == nil)
                    }.controlSize(.regular)
                    HStack {
                        Image(systemName: "lightbulb.max").foregroundStyle(.secondary)
                        Toggle("Screen light", isOn: $scanner.settings.illumination).toggleStyle(.switch).tint(aqua)
                        Slider(value: $scanner.settings.lightLevel, in: 0.50...1.0)
                            .disabled(!scanner.settings.illumination).tint(aqua)
                        Text("\(Int(scanner.settings.lightLevel * 100))%").font(.system(size: 11, design: .monospaced)).foregroundStyle(.secondary)
                        Button("Calibrate") { scanner.calibrate() }.disabled(scanner.frame == nil)
                            .help("Hold a neutral white card over the target, then calibrate")

                    }.font(.caption).padding(12).background(panel, in: RoundedRectangle(cornerRadius: 12))
                }.frame(maxWidth: .infinity, maxHeight: .infinity)
                Inspector(scanner: scanner, library: library)
                    .frame(width: 268)
            }
        }
        .padding(25).padding(.top, 17)
    }
}

struct CaptureStage: View {
    @ObservedObject var scanner: ScannerModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pulse = false
    var isScanning: Bool {
        if case .scanning = scanner.phase { return true }; return false
    }
    var progress: Double {
        if case .scanning(let p) = scanner.phase { return p }
        if case .captured = scanner.phase { return 1 }
        return 0
    }
    var status: String {
        if scanner.cameraError != nil { return "Camera unavailable" }
        if scanner.frame == nil { return "Starting camera" }
        switch scanner.phase {
        case .warming: return "Calibrating scene"
        case .ready: return scanner.settings.autoScan ? "Ready for an object" : "Manual mode"
        case .scanning: return "Hold still · sampling"
        case .captured: return "Color captured"
        }
    }
    var body: some View {
        GeometryReader { geo in
            let light = scanner.settings.illumination
            VStack(spacing: 15) {
                HStack {
                    Circle().fill(scanner.frame != nil ? Color.green : Color.gray).frame(width: 7, height: 7)
                    Text("PRIVATE LIVE SCAN").font(.system(size: 10, weight: .bold, design: .monospaced))
                    Spacer()
                    if let color = scanner.liveColor {
                        RoundedRectangle(cornerRadius: 4).fill(color.color).frame(width: 17, height: 17)
                            .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(.gray.opacity(0.5)))
                        Text(color.hex).font(.system(size: 11, weight: .medium, design: .monospaced))
                    }
                    Text(status).font(.system(size: 11, weight: .medium))
                }.foregroundStyle(light ? .black.opacity(0.75) : .white.opacity(0.8))
                Spacer(minLength: 5)
                if let frame = scanner.frame {
                    let aspect = CGFloat(frame.width) / CGFloat(max(1, frame.height))
                    let availableW = max(80, geo.size.width - 100)
                    let availableH = max(80, geo.size.height - 146)
                    let w = min(availableW, availableH * aspect)
                    let h = w / aspect
                    ZStack {
                        RoundedRectangle(cornerRadius: 15)
                            .fill(light ? Color.black.opacity(0.035) : Color.white.opacity(0.035))
                        Rectangle().fill(Color.clear).contentShape(Rectangle())
                            .gesture(DragGesture(minimumDistance: 0).onEnded { value in
                                scanner.retarget(CGPoint(x: min(1, max(0, value.location.x / w)), y: min(1, max(0, value.location.y / h))))
                            })
                        let size = max(33, min(w,h) * scanner.settings.sampleFraction)
                        ZStack {
                            RoundedRectangle(cornerRadius: 8).stroke(.gray.opacity(0.7), lineWidth: 4).frame(width: size, height: size)
                            RoundedRectangle(cornerRadius: 8).stroke(light ? Color.black : Color.white, lineWidth: 2).frame(width: size, height: size)
                            Circle().trim(from: 0, to: progress).stroke(aqua, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                                .frame(width: size + 24, height: size + 24).rotationEffect(.degrees(-90))
                            if isScanning {
                                Circle().stroke(aqua.opacity(pulse ? 0.08 : 0.8), lineWidth: 2)
                                    .frame(width: size + 32, height: size + 32)
                                    .scaleEffect(pulse ? 1.32 : 0.89)
                            }
                        }
                        .position(x: scanner.target.x * w, y: scanner.target.y * h)
                        .allowsHitTesting(false)
                    }
                    .frame(width: w, height: h)
                    .clipShape(RoundedRectangle(cornerRadius: 15))
                    .overlay(RoundedRectangle(cornerRadius: 15).stroke(.black.opacity(0.12), lineWidth: 1))
                    .shadow(color: .black.opacity(0.22), radius: 17, y: 5)
                } else {
                    VStack(spacing: 13) {
                        Image(systemName: "camera.aperture").font(.system(size: 46, weight: .light))
                        Text(scanner.cameraError ?? "Waiting for camera permission…")
                            .font(.system(size: 13)).multilineTextAlignment(.center)
                        if scanner.cameraError != nil {
                            Button("Open Camera Settings") {
                                if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Camera") { NSWorkspace.shared.open(url) }
                            }.buttonStyle(.borderedProminent).tint(.black)
                        }
                    }.foregroundStyle(light ? Color.black : Color.white).padding(18)
                }
                Spacer(minLength: 8)
                HStack(spacing: 7) {
                    if isScanning { ProgressView(value: progress).tint(.black).frame(width: 62) }
                    Image(systemName: "eye.slash")
                    Text("Camera preview hidden · Click guide to move target")
                }.font(.system(size: 11)).foregroundStyle(light ? .black.opacity(0.62) : .white.opacity(0.65))
            }
            .padding(19).frame(width: geo.size.width, height: geo.size.height)
        }
        .background(scanner.settings.illumination ? Color(white: scanner.settings.lightLevel) : ink, in: RoundedRectangle(cornerRadius: 21))
        .overlay(RoundedRectangle(cornerRadius: 21).strokeBorder(.white.opacity(0.1)))
        .onChange(of: isScanning) { scanning in
            pulse = false
            if scanning && !reduceMotion {
                withAnimation(.easeOut(duration: 0.65).repeatForever(autoreverses: true)) { pulse = true }
            }
        }
        .frame(minHeight: 250)
        .accessibilityLabel("Private color scanning guide and illumination")
    }
}

struct Inspector: View {
    @ObservedObject var scanner: ScannerModel
    @ObservedObject var library: ScanLibrary
    var color: RGB? { scanner.current?.rgb ?? scanner.liveColor }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 15) {
                HStack {
                    Text(scanner.current == nil ? "LIVE SAMPLE" : "CAPTURED COLOR")
                        .font(.system(size: 10, weight: .semibold, design: .monospaced)).foregroundStyle(.secondary)
                    Spacer()
                    if let color {
                        Circle().fill(color.color).frame(width: 10, height: 10)
                            .overlay(Circle().stroke(.white.opacity(0.25)))
                    }
                }
                ZStack(alignment: .bottomLeading) {
                    RoundedRectangle(cornerRadius: 15).fill(color?.color ?? ink)
                    VStack(alignment: .leading, spacing: 5) {
                        Text(color?.hex ?? "—").font(.system(size: 31, weight: .semibold, design: .monospaced))
                        Text(scanner.current == nil ? "Sample preview" : "sRGB color").font(.caption)
                    }.foregroundStyle(color?.foreground ?? .white).padding(15)
                }.frame(height: 133)
                    .animation(.easeInOut(duration: 0.28), value: color?.hex)
                if let color {
                    ForEach(color.codes.indices, id: \.self) { index in
                        let code = color.codes[index]
                        HStack {
                            VStack(alignment: .leading, spacing: 5) {
                                Text(code.0).font(.system(size: 10, weight: .bold, design: .monospaced)).foregroundStyle(.secondary)
                                Text(code.1).font(.system(size: 12, weight: .medium, design: .monospaced)).textSelection(.enabled)
                            }
                            Spacer(minLength: 4)
                            Button { scanner.copy(code.1, label: code.0) } label: {
                                Image(systemName: "doc.on.doc").frame(width: 23, height: 23)
                            }.buttonStyle(.plain).foregroundStyle(.secondary).help("Copy \(code.0)")
                        }.padding(10).background(ink.opacity(0.55), in: RoundedRectangle(cornerRadius: 10))
                    }
                    Button { scanner.copy(color.allCodes, label: "all codes") } label: {
                        Label("Copy all codes", systemImage: "doc.on.doc").frame(maxWidth: .infinity).padding(.vertical, 6)
                    }.buttonStyle(.bordered)
                } else {
                    Text("A live sample will appear once the camera starts.").font(.caption).foregroundStyle(.secondary)
                }
                if let item = scanner.current {
                    let saved = library.records.contains(where: { $0.id == item.id })
                    Button { scanner.saveCurrent() } label: {
                        Label(saved ? "Saved to library" : "Save scan", systemImage: saved ? "checkmark.circle.fill" : "square.and.arrow.down")
                            .frame(maxWidth: .infinity).padding(.vertical, 6)
                    }.buttonStyle(.borderedProminent).tint(aqua).foregroundStyle(.black).disabled(saved)
                }
                Text(scanner.notice.isEmpty ? "Camera-based colors are approximate." : scanner.notice)
                    .foregroundStyle(.secondary).font(.caption).fixedSize(horizontal: false, vertical: true)
                    .accessibilityLabel(scanner.notice)
            }.padding(15)
        }.background(panel, in: RoundedRectangle(cornerRadius: 19))
    }
}
