import Foundation

/// A minimal, dependency-free ZIP writer (store method, no compression).
///
/// Exists so this hand-assembled Xcode project doesn't need a Swift
/// Package dependency (ZIPFoundation) — one less moving part that could
/// fail to resolve on a CI machine for a project that was never opened
/// in Xcode to let SPM lock itself in.
enum MiniZip {

    enum MiniZipError: Error { case readFailed }

    private struct Entry {
        let path: String
        let data: Data
    }

    static func zipDirectory(at directoryURL: URL, to destinationURL: URL) throws {
        let entries = try collectEntries(in: directoryURL, baseURL: directoryURL)
        try write(entries: entries, to: destinationURL)
    }

    private static func collectEntries(in dir: URL, baseURL: URL) throws -> [Entry] {
        let fm = FileManager.default
        var result: [Entry] = []
        let contents = try fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.isDirectoryKey])
        for item in contents.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) {
            var isDir: ObjCBool = false
            fm.fileExists(atPath: item.path, isDirectory: &isDir)
            if isDir.boolValue {
                result.append(contentsOf: try collectEntries(in: item, baseURL: baseURL))
            } else {
                guard let data = try? Data(contentsOf: item) else { throw MiniZipError.readFailed }
                let relative = String(item.path.dropFirst(baseURL.path.count + 1))
                result.append(Entry(path: relative, data: data))
            }
        }
        return result
    }

    private static func write(entries: [Entry], to url: URL) throws {
        var fileData = Data()
        var centralDirectory = Data()
        var offset: UInt32 = 0

        for entry in entries {
            let nameData = Array(entry.path.utf8)
            let crc = crc32(entry.data)
            let size = UInt32(entry.data.count)

            var local = Data()
            local.append(contentsOf: [0x50, 0x4B, 0x03, 0x04]) // local file header signature
            local.appendLE(UInt16(20))   // version needed to extract
            local.appendLE(UInt16(0))    // general purpose flags
            local.appendLE(UInt16(0))    // compression method: stored
            local.appendLE(UInt16(0))    // mod time
            local.appendLE(UInt16(0))    // mod date
            local.appendLE(crc)
            local.appendLE(size)         // compressed size
            local.appendLE(size)         // uncompressed size
            local.appendLE(UInt16(nameData.count))
            local.appendLE(UInt16(0))    // extra field length
            local.append(contentsOf: nameData)
            local.append(entry.data)

            var central = Data()
            central.append(contentsOf: [0x50, 0x4B, 0x01, 0x02]) // central dir header signature
            central.appendLE(UInt16(20)) // version made by
            central.appendLE(UInt16(20)) // version needed
            central.appendLE(UInt16(0))  // flags
            central.appendLE(UInt16(0))  // method
            central.appendLE(UInt16(0))  // mod time
            central.appendLE(UInt16(0))  // mod date
            central.appendLE(crc)
            central.appendLE(size)
            central.appendLE(size)
            central.appendLE(UInt16(nameData.count))
            central.appendLE(UInt16(0))  // extra length
            central.appendLE(UInt16(0))  // comment length
            central.appendLE(UInt16(0))  // disk number start
            central.appendLE(UInt16(0))  // internal attributes
            central.appendLE(UInt32(0))  // external attributes
            central.appendLE(offset)     // relative offset of local header
            central.append(contentsOf: nameData)

            fileData.append(local)
            centralDirectory.append(central)
            offset += UInt32(local.count)
        }

        var end = Data()
        end.append(contentsOf: [0x50, 0x4B, 0x05, 0x06]) // end of central dir signature
        end.appendLE(UInt16(0))                    // disk number
        end.appendLE(UInt16(0))                    // disk with central dir
        end.appendLE(UInt16(entries.count))         // entries on this disk
        end.appendLE(UInt16(entries.count))         // total entries
        end.appendLE(UInt32(centralDirectory.count))
        end.appendLE(offset)                        // offset of central dir
        end.appendLE(UInt16(0))                     // comment length

        var full = Data()
        full.append(fileData)
        full.append(centralDirectory)
        full.append(end)
        try full.write(to: url)
    }

    private static func crc32(_ data: Data) -> UInt32 {
        var crc: UInt32 = 0xFFFFFFFF
        for byte in data {
            crc ^= UInt32(byte)
            for _ in 0..<8 {
                let mask = UInt32(bitPattern: -Int32(crc & 1))
                crc = (crc >> 1) ^ (0xEDB88320 & mask)
            }
        }
        return crc ^ 0xFFFFFFFF
    }
}

private extension Data {
    mutating func appendLE(_ value: UInt16) {
        append(UInt8(value & 0xFF))
        append(UInt8((value >> 8) & 0xFF))
    }
    mutating func appendLE(_ value: UInt32) {
        append(UInt8(value & 0xFF))
        append(UInt8((value >> 8) & 0xFF))
        append(UInt8((value >> 16) & 0xFF))
        append(UInt8((value >> 24) & 0xFF))
    }
}
