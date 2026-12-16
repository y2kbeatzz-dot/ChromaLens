import SwiftUI
import AppKit

struct LibraryPage: View {
    @ObservedObject var scanner: ScannerModel
    @ObservedObject var library: ScanLibrary
    @State private var query = ""
    @State private var collection = "All collections"
    @State private var selection: UUID?
    @State private var deleteItem: ScanRecord?
    @State private var confirmRemovePhotos = false
    private let background = Color(red: 0.09, green: 0.10, blue: 0.13)
    private let accent = Color(red: 0.48, green: 0.90, blue: 0.81)

    var filtered: [ScanRecord] {
        library.records.filter { item in
            let matchCollection = collection == "All collections" || item.collection == collection
            let search = query.trimmingCharacters(in: .whitespacesAndNewlines)
            let matchQuery = search.isEmpty || [item.name, item.rgb.hex, item.collection, item.notes, item.rgb.rgb].contains(where: {
                $0.localizedCaseInsensitiveContains(search)
            })
            return matchCollection && matchQuery
        }
    }
    var collections: [String] {
        ["All collections"] + Set(library.records.map(\.collection).filter { !$0.isEmpty }).sorted()
    }
    var active: ScanRecord? { filtered.first(where: { $0.id == selection }) ?? filtered.first }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                VStack(alignment: .leading, spacing: 5) {
                    Text("Scan Library").font(.system(size: 30, weight: .semibold))
                    Text("\(library.records.count) saved \(library.records.count == 1 ? "color" : "colors") · Stored on this Mac")
                        .font(.system(size: 13)).foregroundStyle(.secondary)
                }
                Spacer()
                Menu {
                    Button("Export CSV") { library.export(asJSON: false) }
                    Button("Export JSON (colors only)") { library.export(asJSON: true) }
                    if library.hasLegacySnapshots {
                        Divider()
                        Button("Remove previous camera photos", role: .destructive) { confirmRemovePhotos = true }
                    }
                    Divider()
                    Button("Show library folder") {
                        NSWorkspace.shared.open(library.storageURL.deletingLastPathComponent())
                    }
                } label: { Label("Export", systemImage: "square.and.arrow.up") }
                .disabled(library.records.isEmpty && library.error == nil)
            }
            HStack {
                HStack(spacing: 7) {
                    Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                    TextField("Search colors, names or notes", text: $query).textFieldStyle(.plain)
                }.padding(10).background(background, in: RoundedRectangle(cornerRadius: 10))
                Picker("Collection", selection: $collection) {
                    ForEach(collections, id: \.self) { Text($0).tag($0) }
                }.labelsHidden().frame(maxWidth: 180)
            }
            if let error = library.error {
                Label(error, systemImage: "exclamationmark.triangle").font(.caption).foregroundStyle(.orange)
            }
            if filtered.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "square.stack").font(.system(size: 44, weight: .light)).foregroundStyle(accent)
                    Text(library.records.isEmpty ? "Your palette starts here" : "No matching scans").font(.title2.weight(.semibold))
                    Text(library.records.isEmpty ? "Captured colors will appear here when you save them." : "Try another search or collection.")
                        .foregroundStyle(.secondary).font(.callout)
                }.frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(background, in: RoundedRectangle(cornerRadius: 18))
            } else {
                HStack(alignment: .top, spacing: 13) {
                    ScrollView {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 125), spacing: 12)], spacing: 12) {
                            ForEach(filtered) { item in
                                Button { selection = item.id } label: {
                                    VStack(alignment: .leading, spacing: 8) {
                                        ZStack(alignment: .bottomLeading) {
                                            RoundedRectangle(cornerRadius: 10).fill(item.rgb.color).frame(height: 87)
                                            Text(item.rgb.hex).font(.system(size: 13, weight: .bold, design: .monospaced))
                                                .foregroundStyle(item.rgb.foreground).padding(9)
                                        }
                                        Text(item.name).font(.system(size: 12, weight: .semibold)).lineLimit(1)
                                        Text(item.date, style: .date).font(.caption2).foregroundStyle(.secondary)
                                    }
                                    .padding(9).frame(maxWidth: .infinity, alignment: .leading)
                                    .background(background, in: RoundedRectangle(cornerRadius: 14))
                                    .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(active?.id == item.id ? accent : .white.opacity(0.06), lineWidth: active?.id == item.id ? 1.5 : 1))
                                }.buttonStyle(.plain)
                            }
                        }.padding(.bottom, 8)
                    }
                    if let active {
                        RecordDetail(item: active, library: library, scanner: scanner, onDelete: { deleteItem = active })
                            .id(active.id).frame(width: 285)
                    }
                }
            }
        }.padding(25).padding(.top, 17)
            .onChange(of: library.records) { _ in
                if !collections.contains(collection) { collection = "All collections" }
            }
            .confirmationDialog("Delete saved scan?", isPresented: Binding(get: { deleteItem != nil }, set: { if !$0 { deleteItem = nil } }), titleVisibility: .visible) {
                Button("Delete", role: .destructive) {
                    if let deleteItem { library.delete(deleteItem.id) }
                    deleteItem = nil
                }
                Button("Cancel", role: .cancel) { deleteItem = nil }
            } message: { Text("This removes the saved color and its notes from your local library.") }
            .alert("Remove previous camera photos?", isPresented: $confirmRemovePhotos) {
                Button("Remove photos", role: .destructive) { _ = library.removeLegacySnapshots() }
                Button("Cancel", role: .cancel) {}
            } message: { Text("This removes only images saved by older versions of ChromaLens. All saved colors, dates, names, notes, and collections are kept.") }
    }
}

struct RecordDetail: View {
    let item: ScanRecord
    @ObservedObject var library: ScanLibrary
    @ObservedObject var scanner: ScannerModel
    let onDelete: () -> Void
    @State private var name: String
    @State private var collection: String
    @State private var notes: String
    @State private var copied = ""
    @State private var saved = false

    init(item: ScanRecord, library: ScanLibrary, scanner: ScannerModel, onDelete: @escaping () -> Void) {
        self.item = item; self.library = library; self.scanner = scanner; self.onDelete = onDelete
        _name = State(initialValue: item.name); _collection = State(initialValue: item.collection); _notes = State(initialValue: item.notes)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Scan details").font(.headline)
                    Spacer()
                    Button(role: .destructive, action: onDelete) { Image(systemName: "trash") }.buttonStyle(.plain).foregroundStyle(.secondary)
                }
                RoundedRectangle(cornerRadius: 11).fill(item.rgb.color).frame(height: 112)
                    .overlay(Text(item.rgb.hex).font(.system(size: 20, weight: .semibold, design: .monospaced)).foregroundStyle(item.rgb.foreground))
                Text(item.date.formatted(date: .abbreviated, time: .shortened)).font(.caption).foregroundStyle(.secondary)
                ForEach(item.rgb.codes.indices, id: \.self) { index in
                    let code = item.rgb.codes[index]
                    HStack {
                        Text(code.0).font(.caption2.weight(.bold)).foregroundStyle(.secondary)
                        Spacer()
                        Text(code.1).font(.system(size: 11, design: .monospaced)).textSelection(.enabled)
                        Button { scanner.copy(code.1, label: code.0); copied = code.0 } label: {
                            Image(systemName: copied == code.0 ? "checkmark" : "doc.on.doc")
                        }.buttonStyle(.plain).help("Copy \(code.0)")
                    }
                }
                Button { scanner.copy(item.rgb.allCodes, label: "all codes"); copied = "all" } label: {
                    Label(copied == "all" ? "Copied all codes" : "Copy all codes", systemImage: "doc.on.doc").frame(maxWidth: .infinity)
                }
                Divider()
                Text("Name").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                TextField("Scan name", text: $name)
                Text("Collection").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                TextField("e.g. Room, Design, Paint", text: $collection)
                Text("Notes").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                TextEditor(text: $notes).font(.body).frame(minHeight: 65).padding(5)
                    .background(.black.opacity(0.12), in: RoundedRectangle(cornerRadius: 7))
                Button {
                    var updated = item
                    updated.name = name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? item.rgb.hex : name
                    updated.collection = collection.trimmingCharacters(in: .whitespacesAndNewlines)
                    updated.notes = notes
                    saved = library.save(updated)
                } label: { Text(saved ? "Changes saved" : "Save notes & details").frame(maxWidth: .infinity) }
                    .buttonStyle(.borderedProminent).tint(Color(red: 0.48, green: 0.90, blue: 0.81)).foregroundStyle(.black)
            }.padding(15)
        }.background(Color(red: 0.09, green: 0.10, blue: 0.13), in: RoundedRectangle(cornerRadius: 16))
    }
}

struct SettingsPage: View {
    @ObservedObject var scanner: ScannerModel
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("Settings").font(.system(size: 30, weight: .semibold))
                section("Scanning", systemImage: "viewfinder") {
                    Toggle("Automatic object color detection", isOn: $scanner.settings.autoScan)
                    Toggle("Play completion chime", isOn: $scanner.settings.sound)
                    slider("Stability time", value: $scanner.settings.hold, range: 0.4...2.0, label: String(format: "%.2f s", scanner.settings.hold))
                    slider("Color-change threshold", value: $scanner.settings.threshold, range: 0.04...0.35, label: "\(Int(scanner.settings.threshold * 100))%")
                    slider("Target sample area", value: $scanner.settings.sampleFraction, range: 0.025...0.25, label: "\(Int(scanner.settings.sampleFraction * 100))%")
                    Text("Lower thresholds detect more subtle differences but can be triggered by lighting changes.").font(.caption).foregroundStyle(.secondary)
                }
                section("Illumination & calibration", systemImage: "lightbulb.max") {
                    Toggle("White screen illumination", isOn: $scanner.settings.illumination)
                    slider("White panel intensity", value: $scanner.settings.lightLevel, range: 0.50...1, label: "\(Int(scanner.settings.lightLevel * 100))%")
                    HStack {
                        Text(scanner.settings.whiteReference == nil ? "White reference not set" : "White reference active")
                        Spacer()
                        Button("Reset calibration") { scanner.settings.whiteReference = nil }
                            .disabled(scanner.settings.whiteReference == nil)
                    }
                    Text("To calibrate, return to Scanner, hold a neutral white card in front of the target, and use the calibration button. Keep lighting consistent. Disable Night Shift or True Tone manually for better color consistency.").font(.caption).foregroundStyle(.secondary)
                }
                section("Scan Library & privacy", systemImage: "lock.shield") {
                    Toggle("Automatically save completed scans", isOn: $scanner.settings.autoSave)
                    Text("The Scan Library stores only color values, dates, names, collections and notes for new scans. Live camera video and captured camera photos are hidden in every workspace. The camera is paused while Library or Settings is open; no camera images are included in exports. Older photos can be removed from the Library export menu. Media lookup sends only the submitted title or barcode when requested. Spotify links open a search. Listening uses the macOS Music Recognition handoff, not in-app microphone recording.").font(.caption).foregroundStyle(.secondary)
                }
                section("About ChromaLens", systemImage: "info.circle") {
                    Text("Version 0.3.1 · Created by Ksyusha (Ксюша)").font(.callout.weight(.medium))
                    Text("Camera measurements are approximate sRGB values. CMYK is a simple conversion, not a calibrated print profile. Screen illumination is app-controlled, not system brightness.").font(.caption).foregroundStyle(.secondary)
                    Link("GitHub repository", destination: URL(string: "https://github.com/y2kbeatzz-dot/ChromaLens")!).foregroundStyle(.mint)
                }
                Button("Restore default settings") { scanner.settings = Preferences() }
            }.padding(25).padding(.top, 17)
        }
    }

    func section<Content: View>(_ title: String, systemImage: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 13) {
            Label(title, systemImage: systemImage).font(.headline)
            Divider()
            content()
        }.padding(17).frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(red: 0.09, green: 0.10, blue: 0.13), in: RoundedRectangle(cornerRadius: 16))
    }

    func slider(_ title: String, value: Binding<Double>, range: ClosedRange<Double>, label: String) -> some View {
        HStack {
            Text(title)
            Spacer()
            Slider(value: value, in: range).frame(maxWidth: 190).tint(.mint)
            Text(label).font(.system(size: 11, design: .monospaced)).frame(width: 58, alignment: .trailing)
        }
    }
}
