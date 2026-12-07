import Foundation
import ImageIO
import Testing
import UIKit
import UniformTypeIdentifiers
@testable import TouchGrass

/// Stored Sightings never carry location metadata (`PRIV-04`).
@Suite("Sighting photo metadata")
struct PhotoMetadataTests {
    func photo(type: UTType, withLocation: Bool) throws -> Data {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let image = try #require(UIGraphicsImageRenderer(size: CGSize(width: 64, height: 48), format: format).image { context in
            UIColor.systemTeal.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 64, height: 48))
        }.cgImage)
        let data = NSMutableData()
        let destination = try #require(CGImageDestinationCreateWithData(data, type.identifier as CFString, 1, nil))
        var properties: [CFString: Any] = [
            kCGImagePropertyExifDictionary: [kCGImagePropertyExifUserComment: "Touch Grass test"],
        ]
        if withLocation {
            properties[kCGImagePropertyGPSDictionary] = [
                kCGImagePropertyGPSLatitude: 51.5,
                kCGImagePropertyGPSLatitudeRef: "N",
                kCGImagePropertyGPSLongitude: 0.12,
                kCGImagePropertyGPSLongitudeRef: "W",
            ]
        }
        CGImageDestinationAddImage(destination, image, properties as CFDictionary)
        #expect(CGImageDestinationFinalize(destination))
        return data as Data
    }

    @Test(arguments: [UTType.jpeg, UTType.heic])
    func locationIsRemoved(type: UTType) throws {
        let original = try photo(type: type, withLocation: true)
        #expect(PhotoMetadata.hasLocation(original))
        let clean = try PhotoMetadata.removingLocation(from: original)
        #expect(!PhotoMetadata.hasLocation(clean))
        let source = try #require(CGImageSourceCreateWithData(clean as CFData, nil))
        let properties = try #require(CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any])
        #expect(properties[kCGImagePropertyPixelWidth] as? Int == 64)
    }

    @Test func photosWithoutLocationAreUntouched() throws {
        let original = try photo(type: .heic, withLocation: false)
        #expect(try PhotoMetadata.removingLocation(from: original) == original)
    }

    @Test func storedFilesHaveNoLocation() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "PhotoStore-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = SightingPhotoStore(directory: folder)
        let fileName = try store.save(try photo(type: .heic, withLocation: true), id: UUID())
        #expect(fileName.hasSuffix(".heic"))
        let saved = try Data(contentsOf: store.url(for: fileName))
        #expect(!PhotoMetadata.hasLocation(saved))
    }

    @Test func nonImagesAreRefused() {
        #expect(throws: PhotoMetadataError.self) { try PhotoMetadata.removingLocation(from: Data("not an image".utf8)) }
    }
}
