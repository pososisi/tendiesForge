import Foundation

/// A single wallpaper-in-progress: source video plus the two time ranges
/// that get turned into the two CAML layers (idle loop + unlock-once).
struct WallpaperProject: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var name: String = "New Wallpaper"

    /// Local file URL of the imported video (copied into app sandbox).
    var videoURL: URL

    /// Total duration of the source video, in seconds.
    var duration: Double

    /// The segment that loops forever on the lock screen while idle.
    var loopStart: Double
    var loopEnd: Double

    /// The segment that plays once, right after the phone is unlocked,
    /// before the view falls back to the idle loop above.
    var unlockStart: Double
    var unlockEnd: Double

    /// Export settings.
    var fps: Int = 24
    var targetWidth: Int = 1290   // iPhone 15 Pro / 15 Pro Max class, @3x
    var targetHeight: Int = 2796

    var identifier: String {
        "com.tendiesforge.\(id.uuidString.lowercased())"
    }
}
