import Foundation

struct ScanRecord: Codable, Identifiable, Equatable {
    var id = UUID()
    var date = Date()
    var rgb: RGB
    var name: String
    var notes = ""
    var collection = ""
    var snapshot: Data?

    /// Preserve color metadata while excluding any legacy camera JPEG.
    var colorOnly: ScanRecord {
        var copy = self
        copy.snapshot = nil
        return copy
    }
}
