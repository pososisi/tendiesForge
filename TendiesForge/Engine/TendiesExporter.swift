import Foundation
import AVFoundation
import UIKit
import ZIPFoundation // SPM: https://github.com/weichsel/ZIPFoundation

/// Turns a WallpaperProject into a .tendies file sitting in the app's
/// temp directory, ready for the iOS share sheet.
///
/// Layout produced (Nugget "descriptor" format, so IDs get randomized
/// on install and never collide with another wallpaper):
///
///   descriptors/<UUID>/version/1/bg.ca/main.caml      <- idle loop layer
///   descriptors/<UUID>/version/1/bg.ca/assets/0001.jpg ...
///   descriptors/<UUID>/version/1/fg.ca/main.caml      <- unlock-once layer
///   descriptors/<UUID>/version/1/fg.ca/assets/0001.jpg ...
///   descriptors/<UUID>/version/1/Wallpaper.plist
///   descriptors/<UUID>/version/1/providerInfo.plist
///
/// This mirrors the frame-sequence approach used by the open-source
/// mp4To.Tendies / Tendies Studio converters, extended with a second
/// (fg) layer for the "different moment after unlock" effect.
enum TendiesExporter {

    enum ExportError: Error { case frameExtractionFailed, zipFailed }

    struct Progress {
        var stage: String
        var fraction: Double
    }

    static func export(
        project: WallpaperProject,
        onProgress: @escaping (Progress) -> Void
    ) async throws -> URL {

        let workDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("tendies-\(project.id.uuidString)", isDirectory: true)
        try? FileManager.default.removeItem(at: workDir)
        try FileManager.default.createDirectory(at: workDir, withIntermediateDirectories: true)

        let uuid = project.id.uuidString.uppercased()
        let root = workDir
            .appendingPathComponent("descriptors")
            .appendingPathComponent(uuid)
            .appendingPathComponent("version")
            .appendingPathComponent("1")

        let bgDir = root.appendingPathComponent("bg.ca")
        let fgDir = root.appendingPathComponent("fg.ca")
        try FileManager.default.createDirectory(at: bgDir.appendingPathComponent("assets"), withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: fgDir.appendingPathComponent("assets"), withIntermediateDirectories: true)

        // 1. Extract frames for the idle loop.
        onProgress(.init(stage: "Извлекаю кадры лупа…", fraction: 0.05))
        let loopFrameCount = try await extractFrames(
            project: project,
            start: project.loopStart,
            end: project.loopEnd,
            into: bgDir.appendingPathComponent("assets"),
            progressStart: 0.05, progressEnd: 0.45,
            onProgress: onProgress
        )

        // 2. Extract frames for the unlock-once segment.
        onProgress(.init(stage: "Извлекаю кадры анлока…", fraction: 0.45))
        let unlockFrameCount = try await extractFrames(
            project: project,
            start: project.unlockStart,
            end: project.unlockEnd,
            into: fgDir.appendingPathComponent("assets"),
            progressStart: 0.45, progressEnd: 0.80,
            onProgress: onProgress
        )

        // 3. Write CAML for both layers.
        onProgress(.init(stage: "Пишу CAML…", fraction: 0.82))
        try CAMLBuilder.writeLoopLayer(
            to: bgDir.appendingPathComponent("main.caml"),
            frameCount: loopFrameCount, fps: project.fps,
            width: project.targetWidth, height: project.targetHeight
        )
        try CAMLBuilder.writeOnceLayer(
            to: fgDir.appendingPathComponent("main.caml"),
            frameCount: unlockFrameCount, fps: project.fps,
            width: project.targetWidth, height: project.targetHeight
        )

        // 4. Plists.
        try PlistBuilder.writeWallpaperPlist(to: root.appendingPathComponent("Wallpaper.plist"), project: project)
        try PlistBuilder.writeProviderInfo(to: root.appendingPathComponent("providerInfo.plist"), project: project)

        // 5. Zip it up and rename to .tendies.
        onProgress(.init(stage: "Упаковываю .tendies…", fraction: 0.92))
        let zipURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("\(sanitize(project.name)).tendies")
        try? FileManager.default.removeItem(at: zipURL)

        guard let archive = Archive(url: zipURL, accessMode: .create) else {
            throw ExportError.zipFailed
        }
        try addDirectoryRecursively(workDir, baseURL: workDir, to: archive)

        onProgress(.init(stage: "Готово", fraction: 1.0))
        return zipURL
    }

    // MARK: - Frame extraction

    private static func extractFrames(
        project: WallpaperProject,
        start: Double, end: Double,
        into dir: URL,
        progressStart: Double, progressEnd: Double,
        onProgress: @escaping (Progress) -> Void
    ) async throws -> Int {
        let asset = AVURLAsset(url: project.videoURL)
        let generator = AVAssetImageGenerator(asset: asset)
        generator.requestedTimeToleranceBefore = .zero
        generator.requestedTimeToleranceAfter = .zero
        generator.maximumSize = CGSize(width: project.targetWidth, height: project.targetHeight)

        let frameDuration = 1.0 / Double(project.fps)
        let count = max(1, Int(((end - start) / frameDuration).rounded(.down)))

        for i in 0..<count {
            let t = start + Double(i) * frameDuration
            let time = CMTime(seconds: t, preferredTimescale: 600)
            let cgImage = try generator.copyCGImage(at: time, actualTime: nil)
            let image = UIImage(cgImage: cgImage)
            guard let data = image.jpegData(compressionQuality: 0.82) else {
                throw ExportError.frameExtractionFailed
            }
            let name = String(format: "%04d.jpg", i + 1)
            try data.write(to: dir.appendingPathComponent(name))

            let frac = progressStart + (progressEnd - progressStart) * (Double(i) / Double(count))
            onProgress(.init(stage: "Кадр \(i + 1)/\(count)", fraction: frac))
        }
        return count
    }

    private static func addDirectoryRecursively(_ dir: URL, baseURL: URL, to archive: Archive) throws {
        let fm = FileManager.default
        let contents = try fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.isDirectoryKey])
        for item in contents {
            var isDir: ObjCBool = false
            fm.fileExists(atPath: item.path, isDirectory: &isDir)
            if isDir.boolValue {
                try addDirectoryRecursively(item, baseURL: baseURL, to: archive)
            } else {
                let relativePath = String(item.path.dropFirst(baseURL.path.count + 1))
                try archive.addEntry(with: relativePath, relativeTo: baseURL.deletingLastPathComponent())
            }
        }
    }

    private static func sanitize(_ name: String) -> String {
        name.components(separatedBy: CharacterSet.alphanumerics.inverted).joined(separator: "-")
    }
}
