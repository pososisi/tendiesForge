import Foundation

enum PlistBuilder {

    static func writeWallpaperPlist(to url: URL, project: WallpaperProject) throws {
        let dict: [String: Any] = [
            "CFBundleIdentifier": project.identifier,
            "displayName": project.name,
            "version": 1
        ]
        try write(dict, to: url)
    }

    static func writeProviderInfo(to url: URL, project: WallpaperProject) throws {
        let dict: [String: Any] = [
            "providerIdentifier": "com.apple.WallpaperKit.CollectionsPoster",
            "wallpaperIdentifier": project.identifier
        ]
        try write(dict, to: url)
    }

    private static func write(_ dict: [String: Any], to url: URL) throws {
        let data = try PropertyListSerialization.data(fromPropertyList: dict, format: .xml, options: 0)
        try data.write(to: url)
    }
}
