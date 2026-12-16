import SwiftUI
import Vision
import AppKit
import AVFoundation
import Combine
import ImageIO

private let musicPanel = Color(red: 0.09, green: 0.10, blue: 0.13)
private let musicAccent = Color(red: 0.48, green: 0.90, blue: 0.81)

enum CatalogMode: String, CaseIterable {
    case albums = "Albums", songs = "Songs", artists = "Artists", podcasts = "Podcasts", movies = "Movies", audiobooks = "Audiobooks"
    var media: String {
        switch self {
        case .albums, .songs, .artists: return "music"
        case .podcasts: return "podcast"
        case .movies: return "movie"
        case .audiobooks: return "audiobook"
        }
    }
    var entity: String {
        switch self {
        case .albums: return "album"
        case .songs: return "song"
        case .artists: return "musicArtist"
        case .podcasts: return "podcast"
        case .movies: return "movie"
        case .audiobooks: return "audiobook"
        }
    }
}

struct CatalogItem: Codable, Identifiable {
    let wrapperType: String?
    let kind: String?
    let collectionType: String?
    let collectionId: Int?
    let trackId: Int?
    let artistId: Int?
    let collectionName: String?
    let trackName: String?
    let artistName: String?
    let artworkUrl100: URL?
    let artworkUrl60: URL?
    let collectionViewUrl: URL?
    let trackViewUrl: URL?
    let artistLinkUrl: URL?
    let primaryGenreName: String?
    let releaseDate: String?
    let trackCount: Int?
    let trackNumber: Int?
    let trackTimeMillis: Int?

    var id: String {
        if let trackId { return "track-\(trackId)" }
        if let collectionId { return "collection-\(collectionId)" }
        if let artistId { return "artist-\(artistId)" }
        return title + "|" + subtitle
    }
    var title: String { trackName ?? collectionName ?? artistName ?? "Untitled" }
    var subtitle: String { artistName ?? collectionName ?? primaryGenreName ?? "" }
    var artwork: URL? { artworkUrl100 ?? artworkUrl60 }
    var storeURL: URL? { trackViewUrl ?? collectionViewUrl ?? artistLinkUrl }
    var spotifyQuery: String { subtitle == title || subtitle.isEmpty ? title : subtitle + " " + title }
    var isAlbum: Bool { collectionId != nil && trackId == nil && collectionType?.lowercased() == "album" }
    var year: String? { releaseDate.map { String($0.prefix(4)) } }
    var duration: String? {
        guard let trackTimeMillis else { return nil }
        let s = trackTimeMillis / 1000
        return String(format: "%d:%02d", s/60, s%60)
    }
}
private struct CatalogResponse: Codable { let results: [CatalogItem] }

enum MusicCatalog {
    static func url(path: String, parameters: [URLQueryItem]) -> URL? {
        var components = URLComponents(string: "https://itunes.apple.com/\(path)")
        components?.queryItems = parameters + [URLQueryItem(name: "country", value: Locale.current.regionCode ?? "US")]
        return components?.url
    }
    static func spotifySearch(_ text: String) -> URL? {
        let term = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !term.isEmpty, let encoded = term.addingPercentEncoding(withAllowedCharacters: CharacterSet.urlPathAllowed.subtracting(CharacterSet(charactersIn: "/?#%"))) else { return nil }
        return URL(string: "https://open.spotify.com/search/" + encoded)
    }
    static func imageFromData(_ data: Data) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        return CGImageSourceCreateThumbnailAtIndex(source, 0, [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceThumbnailMaxPixelSize: 512,
            kCGImageSourceCreateThumbnailWithTransform: true
        ] as CFDictionary)
    }
    static func featurePrint(_ image: CGImage) -> VNFeaturePrintObservation? {
        let side = min(image.width,image.height)
        guard side > 0 else { return nil }
        let crop = image.cropping(to: CGRect(x: CGFloat(image.width-side)/2,y: CGFloat(image.height-side)/2,width: CGFloat(side),height: CGFloat(side))) ?? image
        let request = VNGenerateImageFeaturePrintRequest()
        do {
            try VNImageRequestHandler(cgImage: crop, options: [:]).perform([request])
            return request.results?.first as? VNFeaturePrintObservation
        } catch { return nil }
    }
    static func trustedArtwork(_ url: URL) -> Bool {
        let host = url.host?.lowercased() ?? ""
        return url.scheme == "https" && (host == "mzstatic.com" || host.hasSuffix(".mzstatic.com"))
    }
}

final class MusicFinder: ObservableObject {
    @Published var mode: CatalogMode = .albums
    @Published var query = ""
    @Published var barcode = ""
    @Published var status = "Hold up an album cover or its barcode."
    @Published var results: [CatalogItem] = []
    @Published var busy = false
    @Published var recognizing = false
    @Published var recognizedText = ""
    @Published var suggestions: [String] = []
    @Published var compareArtwork = true
    @Published var visualRanked = false
    @Published var tracks: [CatalogItem] = []
    @Published var selectedAlbum: CatalogItem?
    @Published var trackStatus = ""
    @Published private(set) var saved: [CatalogItem] = []
    @Published private(set) var sourceImage: CGImage?
    @Published private(set) var foundCandidate = false
    private var generation = 0
    private var trackGeneration = 0
    private var lastOCR = 0.0

    init() {
        if let data = UserDefaults.standard.data(forKey: "ChromaLens.SavedMedia"),
           let stored = try? JSONDecoder().decode([CatalogItem].self, from: data) { saved = stored }
    }

    func resetCapture() {
        generation += 1; sourceImage = nil; foundCandidate = false
        recognizing = false; busy = false; recognizedText = ""; suggestions = []; barcode = ""; visualRanked = false
        status = "Hold up an album cover or its barcode."
    }

    func recognize(_ image: CGImage, automatic: Bool = false) {
        let now = ProcessInfo.processInfo.systemUptime
        guard !recognizing, !busy, !automatic || (!foundCandidate && now-lastOCR > 2.0) else { return }
        lastOCR = now; generation += 1; let job = generation
        recognizing = true; status = "Reading cover text and barcodes on-device…"
        DispatchQueue.global(qos: .userInitiated).async {
            let textRequest = VNRecognizeTextRequest()
            textRequest.recognitionLevel = .accurate
            textRequest.usesLanguageCorrection = true
            textRequest.automaticallyDetectsLanguage = true
            let codeRequest = VNDetectBarcodesRequest()
            do {
                try VNImageRequestHandler(cgImage: image, options: [:]).perform([textRequest, codeRequest])
                let lines = (textRequest.results ?? []).compactMap { $0.topCandidates(1).first?.string }
                let clean = MusicTextTools.cleanedLines(lines)
                let codes = (codeRequest.results ?? []).compactMap(\.payloadStringValue)
                let upc = codes.first(where: MusicTextTools.isUPC) ?? ""
                let combined = clean.prefix(3).joined(separator: " ")
                var choices = [combined] + Array(clean.prefix(4))
                var unique = Set<String>()
                choices = choices.filter { !$0.isEmpty && unique.insert($0.lowercased()).inserted }
                DispatchQueue.main.async {
                    guard self.generation == job else { return }
                    self.recognizing = false
                    self.recognizedText = lines.joined(separator: "\n")
                    self.suggestions = choices; self.barcode = upc
                    let candidate = !upc.isEmpty || !choices.isEmpty
                    if candidate || !automatic {
                        self.sourceImage = image
                        self.foundCandidate = candidate
                        if !combined.isEmpty { self.query = combined }
                        self.status = !upc.isEmpty ? "Album barcode detected. Look it up or search the text." :
                            choices.isEmpty ? "No legible text. Try the barcode or enter the album title." : "Text detected. Choose a suggestion or edit the search."
                    } else {
                        self.status = "Waiting for readable text or a barcode…"
                    }
                }
            } catch {
                DispatchQueue.main.async {
                    guard self.generation == job else { return }
                    self.recognizing = false; self.status = "Could not read image. Try better lighting or a sharper view."
                }
            }
        }
    }

    func search(useBarcode: Bool = false) {
        let input = useBarcode ? barcode.trimmingCharacters(in: .whitespacesAndNewlines) : query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !input.isEmpty else { status = "Enter a title, artist, or barcode."; return }
        if useBarcode && !MusicTextTools.isUPC(input) { status = "Enter a valid 12-digit UPC or 13-digit EAN barcode."; return }
        let params: [URLQueryItem] = useBarcode
            ? [URLQueryItem(name: "upc", value: input)]
            : [URLQueryItem(name: "term", value: input), URLQueryItem(name: "media", value: mode.media),
               URLQueryItem(name: "entity", value: mode.entity), URLQueryItem(name: "limit", value: "25")]
        guard let url = MusicCatalog.url(path: useBarcode ? "lookup" : "search", parameters: params) else { status = "Invalid search."; return }
        generation += 1; let job = generation
        recognizing = false; busy = true; results = []; visualRanked = false; selectedAlbum = nil; tracks = []; trackGeneration += 1
        status = useBarcode ? "Looking up the product barcode…" : "Searching the Apple catalog…"
        let imageToCompare = compareArtwork && !useBarcode && mode == .albums ? sourceImage : nil
        URLSession.shared.dataTask(with: url) { data, response, error in
            let ok = (response as? HTTPURLResponse).map { (200..<300).contains($0.statusCode) } ?? false
            let decoded = data.flatMap { try? JSONDecoder().decode(CatalogResponse.self, from: $0) }
            DispatchQueue.main.async {
                guard self.generation == job else { return }
                guard error == nil, ok, let decoded else {
                    self.busy = false; self.status = "Catalog unavailable. Check your internet connection, then try again."; return
                }
                var ids = Set<String>()
                self.results = decoded.results.filter { $0.title != "Untitled" && ids.insert($0.id).inserted }
                if self.results.isEmpty {
                    self.busy = false
                    self.status = useBarcode ? "No catalog match for this barcode. Try the album title or artist." : "No matches. Try a shorter title, a different suggestion, or a barcode."
                    return
                }
                if let imageToCompare { self.rankArtwork(imageToCompare, candidates: self.results, job: job) }
                else { self.busy = false; self.status = "Found \(self.results.count) possible matches. Choose the correct result." }
            }
        }.resume()
    }

    private func rankArtwork(_ source: CGImage, candidates: [CatalogItem], job: Int) {
        status = "Comparing catalog artwork locally…"
        DispatchQueue.global(qos: .userInitiated).async {
            guard let reference = MusicCatalog.featurePrint(source) else {
                DispatchQueue.main.async {
                    guard self.generation == job else { return }
                    self.busy = false; self.status = "Results found; artwork comparison was unavailable."
                }
                return
            }
            let group = DispatchGroup()
            let lock = NSLock()
            var scores: [String: Float] = [:]
            for item in candidates.prefix(12) {
                guard let artwork = item.artwork, MusicCatalog.trustedArtwork(artwork) else { continue }
                group.enter()
                var request = URLRequest(url: artwork); request.timeoutInterval = 8
                URLSession.shared.dataTask(with: request) { data,response,error in
                    defer { group.leave() }
                    guard error == nil, let data, data.count < 3_000_000,
                          let image = MusicCatalog.imageFromData(data),
                          let observation = MusicCatalog.featurePrint(image) else { return }
                    lock.lock(); defer { lock.unlock() }
                    var distance: Float = 0
                    do { try reference.computeDistance(&distance, to: observation); scores[item.id] = distance } catch {}
                }.resume()
            }
            group.notify(queue: .main) {
                guard self.generation == job else { return }
                lock.lock(); let ranked = scores; lock.unlock()
                self.results = candidates.enumerated().sorted {
                    let a = ranked[$0.element.id] ?? Float.greatestFiniteMagnitude
                    let b = ranked[$1.element.id] ?? Float.greatestFiniteMagnitude
                    return a == b ? $0.offset < $1.offset : a < b
                }.map(\.element)
                self.visualRanked = !ranked.isEmpty
                self.busy = false
                self.status = ranked.isEmpty ? "Matches found. Artwork comparison unavailable." : "Sorted \(ranked.count) candidates by cover similarity. Visually confirm the match."
            }
        }
    }

    func loadTracks(_ item: CatalogItem) {
        guard let id = item.collectionId, item.isAlbum,
              let url = MusicCatalog.url(path: "lookup", parameters: [URLQueryItem(name: "id", value: String(id)),URLQueryItem(name: "entity", value: "song")]) else { return }
        trackGeneration += 1; let job = trackGeneration
        selectedAlbum = item; tracks = []; trackStatus = "Loading tracks…"
        URLSession.shared.dataTask(with: url) { data, response, error in
            let decoded = data.flatMap { try? JSONDecoder().decode(CatalogResponse.self, from: $0) }
            DispatchQueue.main.async {
                guard self.trackGeneration == job else { return }
                guard error == nil, let decoded else { self.trackStatus = "Could not load track list."; return }
                self.tracks = decoded.results.filter { $0.trackId != nil && $0.kind == "song" }
                self.trackStatus = self.tracks.isEmpty ? "No tracks returned by the catalog." : "\(self.tracks.count) tracks"
            }
        }.resume()
    }

    func toggleSaved(_ item: CatalogItem) {
        if saved.contains(where: { $0.id == item.id }) { saved.removeAll { $0.id == item.id } }
        else { saved.insert(item, at: 0) }
        if let data = try? JSONEncoder().encode(saved) { UserDefaults.standard.set(data, forKey: "ChromaLens.SavedMedia") }
    }
}

struct AlbumPage: View {
    @ObservedObject var scanner: ScannerModel
    @StateObject private var finder = MusicFinder()
    @State private var captured: CGImage?
    @State private var importedCover: CGImage?
    @State private var showText = false
    @State private var autoRead = false
    @State private var showSaved = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Music & Media").font(.system(size: 30, weight: .semibold))
                        Text("Scan album text or a barcode, then find the matching release.").font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button { showSaved.toggle() } label: { Label(showSaved ? "Search results" : "Saved media", systemImage: showSaved ? "magnifyingglass" : "bookmark") }
                }
                HStack(alignment: .top, spacing: 18) {
                    capturePanel
                    searchPanel.frame(width: 290)
                }
                roomMusicPanel
                if !showSaved, let selected = finder.selectedAlbum {
                    trackPanel(selected)
                }
                let items = showSaved ? finder.saved : finder.results
                if showSaved && items.isEmpty { Text("Save an album, song or other result to see it here.").foregroundStyle(.secondary).font(.callout) }
                if !items.isEmpty {
                    HStack {
                        Text(showSaved ? "Saved media" : "Catalog matches").font(.headline)
                        Spacer()
                        if finder.visualRanked && !showSaved { Label("Artwork ranked", systemImage: "photo.on.rectangle.angled").foregroundStyle(musicAccent).font(.caption) }
                    }
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 13)], spacing: 13) {
                        ForEach(items) { item in resultCard(item) }
                    }
                }
            }.padding(25).padding(.top, 17)
        }
        .onReceive(scanner.$frame) { frame in
            if autoRead, captured == nil, let frame { finder.recognize(frame, automatic: true) }
        }
        .onChange(of: finder.foundCandidate) { found in
            if found, autoRead { captured = finder.sourceImage; autoRead = false }
        }
    }

    var capturePanel: some View {
        VStack(alignment: .leading, spacing: 11) {
            UtilityCamera(scanner: scanner, importedImage: importedCover)
            HStack {
                Button {
                    if let frame = scanner.frame { autoRead = false; importedCover = nil; captured = frame; finder.recognize(frame) }
                } label: { Label("Read cover", systemImage: "viewfinder") }
                .buttonStyle(.borderedProminent).tint(musicAccent).foregroundStyle(.black).disabled(scanner.frame == nil || finder.busy || finder.recognizing)
                Button("Import image") {
                    if let image = chooseImage() { importedCover = image; captured = image; autoRead = false; finder.recognize(image) }
                }.disabled(finder.busy || finder.recognizing)
                Spacer()
                Button("Resume scanning") { importedCover = nil; captured = nil; finder.resetCapture() }
            }
            Toggle("Automatically read visible text and barcodes", isOn: $autoRead).toggleStyle(.switch).tint(musicAccent)
                .font(.caption).onChange(of: autoRead) { enabled in if enabled { importedCover = nil; captured = nil; finder.resetCapture() } }
            if !finder.recognizedText.isEmpty {
                DisclosureGroup("Detected text", isExpanded: $showText) {
                    Text(finder.recognizedText).font(.caption).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading)
                    Button("Copy all text") { scanner.copy(finder.recognizedText, label: "text") }.font(.caption)
                }.font(.caption)
            }
            Text("Hold the cover directly in front of the camera, with the art and text facing the lens. The camera image stays hidden. For textless art, scan the barcode or enter a title.").font(.caption).foregroundStyle(.secondary)
        }
    }

    var searchPanel: some View {
        VStack(alignment: .leading, spacing: 11) {
            Text("Search catalog").font(.headline)
            Picker("Type", selection: $finder.mode) {
                ForEach(CatalogMode.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
            TextField("Artist, title, or both", text: $finder.query).onSubmit { if !finder.busy { finder.search() } }
            if !finder.suggestions.isEmpty {
                Text("Text suggestions").font(.caption2).foregroundStyle(.secondary)
                ForEach(finder.suggestions, id: \.self) { suggestion in
                    Button { finder.query = suggestion } label: {
                        HStack { Text(suggestion).lineLimit(1); Spacer(); Image(systemName: "arrow.up.left") }.font(.caption)
                    }.buttonStyle(.plain).foregroundStyle(musicAccent)
                }
            }
            if finder.mode == .albums {
                Toggle("Compare cover artwork", isOn: $finder.compareArtwork).font(.caption).toggleStyle(.switch).tint(musicAccent)
            }
            Button("Search Apple catalog") { showSaved = false; finder.search() }
                .buttonStyle(.borderedProminent).tint(musicAccent).foregroundStyle(.black).disabled(finder.busy || finder.query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            if let spotify = MusicCatalog.spotifySearch(finder.query) {
                Link(destination: spotify) { Label("Search on Spotify", systemImage: "arrow.up.right.square") }.font(.caption).foregroundStyle(.green)
            }
            Divider()
            Text("Album barcode").font(.caption.weight(.semibold))
            TextField("UPC (12) or EAN (13)", text: $finder.barcode)
            Button("Look up barcode") { showSaved = false; finder.search(useBarcode: true) }.disabled(finder.busy || finder.barcode.isEmpty)
            if finder.busy || finder.recognizing { ProgressView().controlSize(.small) }
            Text(finder.status).font(.caption).foregroundStyle(.secondary)
            Text("Images stay on your Mac; only the submitted text or barcode is sent to the catalog. Artwork sorting compares returned candidates, not the entire music catalog.").font(.caption2).foregroundStyle(.secondary)
        }.padding(15).background(musicPanel, in: RoundedRectangle(cornerRadius: 15))
    }

    var roomMusicPanel: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "waveform.circle.fill").font(.system(size: 28)).foregroundStyle(musicAccent)
            VStack(alignment: .leading, spacing: 7) {
                Text("Identify music playing nearby").font(.headline)
                Text("Use Recognize Music in macOS Control Center, or ask Siri to identify the song. Copy the result title and artist, then paste it here to find and save the track.").font(.caption).foregroundStyle(.secondary)
                HStack {
                    Link("Set up Music Recognition", destination: URL(string: "https://support.apple.com/guide/shazam/identify-a-song-on-mac-devfa00a0eb5/web")!)
                    Button("Paste song & search") {
                        if let title = NSPasteboard.general.string(forType: .string), !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            finder.mode = .songs; finder.query = title; showSaved = false; finder.search()
                        } else { finder.status = "Copy a song title and artist first." }
                    }.disabled(finder.busy)
                }.font(.caption)
                Text("System-assisted recognition; native microphone matching requires an enabled ShazamKit App ID.").font(.caption2).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }.padding(15).frame(maxWidth: .infinity, alignment: .leading).background(musicPanel, in: RoundedRectangle(cornerRadius: 15))
    }

    func resultCard(_ item: CatalogItem) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            AsyncImage(url: item.artwork) { phase in
                if let image = phase.image { image.resizable().scaledToFit() }
                else { RoundedRectangle(cornerRadius: 9).fill(.white.opacity(0.05)).overlay(Image(systemName: "music.note").font(.title2)) }
            }.aspectRatio(1, contentMode: .fit).clipShape(RoundedRectangle(cornerRadius: 9))
            Text(item.title).font(.system(size: 12, weight: .semibold)).lineLimit(2)
            Text(item.subtitle).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            if let year = item.year { Text(year + (item.primaryGenreName.map { " · " + $0 } ?? "")).font(.caption2).foregroundStyle(.secondary).lineLimit(1) }
            HStack {
                if let url = item.storeURL { Link("Open in Store", destination: url).font(.caption) }
                Spacer()
                Button { finder.toggleSaved(item) } label: {
                    Image(systemName: finder.saved.contains(where: { $0.id == item.id }) ? "bookmark.fill" : "bookmark")
                }.buttonStyle(.plain).foregroundStyle(musicAccent).help("Save media")
            }
            if let spotify = MusicCatalog.spotifySearch(item.spotifyQuery) {
                Link("Find on Spotify", destination: spotify).font(.caption).foregroundStyle(.green)
            }
            HStack {
                Button("Copy") { scanner.copy(item.subtitle.isEmpty ? item.title : item.subtitle + " — " + item.title, label: "media title") }.font(.caption)
                if item.isAlbum { Button("Tracks") { showSaved = false; finder.loadTracks(item) }.font(.caption) }
            }
        }.padding(10).background(musicPanel, in: RoundedRectangle(cornerRadius: 13))
    }

    func trackPanel(_ item: CatalogItem) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                VStack(alignment: .leading) {
                    Text(item.title).font(.headline)
                    Text(item.subtitle + " · " + finder.trackStatus).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Button("Close") { finder.selectedAlbum = nil }
            }
            ForEach(finder.tracks) { track in
                HStack {
                    Text(track.trackNumber.map { "\($0)" } ?? "–").font(.caption).foregroundStyle(.secondary).frame(width: 24)
                    Text(track.title).lineLimit(1)
                    Spacer()
                    if let duration = track.duration { Text(duration).font(.caption.monospacedDigit()).foregroundStyle(.secondary) }
                    if let url = track.storeURL { Link("Apple", destination: url).font(.caption) }
                    if let url = MusicCatalog.spotifySearch(track.spotifyQuery) { Link("Spotify", destination: url).font(.caption).foregroundStyle(.green) }
                    Button { scanner.copy(track.title, label: "track") } label: { Image(systemName: "doc.on.doc") }.buttonStyle(.plain)
                }
            }
        }.padding(15).background(musicPanel, in: RoundedRectangle(cornerRadius: 15))
    }
}
