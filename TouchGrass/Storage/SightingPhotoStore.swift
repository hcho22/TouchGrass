import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Keeps Sighting photos as files in the app's own storage (`JRNL-11`).
///
/// Photos are written with location metadata removed (`PRIV-04`).
/// Touch Grass never reads location, so a capture should never carry any, but the store strips it anyway
/// so no code path can leak it.
nonisolated struct SightingPhotoStore: Sendable {
    let directory: URL

    init(directory: URL) {
        self.directory = directory
    }

    static var defaultDirectory: URL {
        URL.applicationSupportDirectory.appending(path: "Sightings", directoryHint: .isDirectory)
    }

    /// Writes a captured photo and returns its file name.
    func save(_ data: Data, id: UUID) throws -> String {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let clean = try PhotoMetadata.removingLocation(from: data)
        let fileName = "\(id.uuidString).\(PhotoMetadata.fileExtension(of: clean))"
        try clean.write(to: url(for: fileName), options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        return fileName
    }

    func url(for fileName: String) -> URL {
        directory.appending(path: fileName, directoryHint: .notDirectory)
    }

    func delete(fileName: String) throws {
        let url = url(for: fileName)
        guard FileManager.default.fileExists(atPath: url.path) else { return }
        try FileManager.default.removeItem(at: url)
    }

    /// The file already stored for a Sighting, such as a photo that arrived from iCloud before its Sighting.
    /// Photo files are named after their Sighting.
    func existingFileName(forSighting id: UUID) -> String? {
        let prefix = id.uuidString + "."
        let names = (try? FileManager.default.contentsOfDirectory(atPath: directory.path)) ?? []
        return names.first { $0.hasPrefix(prefix) }
    }

    func delete(sightingID id: UUID) throws {
        if let fileName = existingFileName(forSighting: id) { try delete(fileName: fileName) }
    }

    func removeAll() throws {
        guard FileManager.default.fileExists(atPath: directory.path) else { return }
        try FileManager.default.removeItem(at: directory)
    }
}

nonisolated enum PhotoMetadataError: Error {
    case unreadableImage
    case cannotWrite
}

nonisolated enum PhotoMetadata {
    /// Returns the photo with any GPS metadata removed, leaving the image untouched when there is none.
    static func removingLocation(from data: Data) throws -> Data {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let type = CGImageSourceGetType(source) else {
            throw PhotoMetadataError.unreadableImage
        }
        guard hasLocation(source) else { return data }

        let output = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(output, type, 1, nil) else {
            throw PhotoMetadataError.cannotWrite
        }

        // Prefer a lossless metadata rewrite; fall back to re-encoding the image without GPS.
        let lossless: [CFString: Any] = [kCGImageMetadataShouldExcludeGPS: true]
        if CGImageDestinationCopyImageSource(destination, source, lossless as CFDictionary, nil) {
            let result = output as Data
            if let check = CGImageSourceCreateWithData(result as CFData, nil), !hasLocation(check) {
                return result
            }
        }

        let reencoded = NSMutableData()
        guard let fallback = CGImageDestinationCreateWithData(reencoded, type, 1, nil) else {
            throw PhotoMetadataError.cannotWrite
        }
        let properties: [CFString: Any] = [
            kCGImagePropertyGPSDictionary: kCFNull as Any,
            kCGImageDestinationLossyCompressionQuality: 0.95,
        ]
        CGImageDestinationAddImageFromSource(fallback, source, 0, properties as CFDictionary)
        guard CGImageDestinationFinalize(fallback) else { throw PhotoMetadataError.cannotWrite }
        let result = reencoded as Data
        guard let check = CGImageSourceCreateWithData(result as CFData, nil), !hasLocation(check) else {
            throw PhotoMetadataError.cannotWrite
        }
        return result
    }

    static func hasLocation(_ data: Data) -> Bool {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return false }
        return hasLocation(source)
    }

    private static func hasLocation(_ source: CGImageSource) -> Bool {
        let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
        if properties?[kCGImagePropertyGPSDictionary] != nil { return true }
        guard let metadata = CGImageSourceCopyMetadataAtIndex(source, 0, nil),
              let tags = CGImageMetadataCopyTags(metadata) as? [CGImageMetadataTag] else {
            return false
        }
        return tags.contains { tag in
            let prefix = CGImageMetadataTagCopyPrefix(tag) as String?
            return prefix == "exif" && (CGImageMetadataTagCopyName(tag) as String?)?.hasPrefix("GPS") == true
        }
    }

    static func fileExtension(of data: Data) -> String {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let type = CGImageSourceGetType(source),
              let utType = UTType(type as String),
              let ext = utType.preferredFilenameExtension else {
            return "img"
        }
        return ext
    }
}
