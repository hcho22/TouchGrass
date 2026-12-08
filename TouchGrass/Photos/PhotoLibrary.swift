import Foundation
import Photos

/// Whether Touch Grass may add photos to the Photos library.
nonisolated enum PhotoLibraryAccess: String, Equatable, Sendable {
    case notDetermined
    case granted
    /// Denied by the Walker, or restricted by Screen Time or device management.
    case denied
}

/// The Photos library, which Touch Grass only ever adds to (`PERM-05`, `PERM-06`).
///
/// There is deliberately no way to read the library: the Journal lives in the app's own storage (`JRNL-11`), and no
/// existing image can become a Sighting (`SIGHT-02`).
nonisolated protocol PhotoLibrary: AnyObject, Sendable {
    /// The add-only access state.
    var access: PhotoLibraryAccess { get }
    /// Shows the system prompt for add-only access when it has not been asked yet.
    func requestAccess() async -> PhotoLibraryAccess
    /// Adds one photo as a new item in the library.
    func addPhoto(_ data: Data, createdAt: Date) async throws
}

/// The phone's own Photos library, with add-only access.
nonisolated final class SystemPhotoLibrary: PhotoLibrary {
    var access: PhotoLibraryAccess {
        Self.access(PHPhotoLibrary.authorizationStatus(for: .addOnly))
    }

    func requestAccess() async -> PhotoLibraryAccess {
        Self.access(await PHPhotoLibrary.requestAuthorization(for: .addOnly))
    }

    func addPhoto(_ data: Data, createdAt: Date) async throws {
        try await PHPhotoLibrary.shared().performChanges {
            let request = PHAssetCreationRequest.forAsset()
            request.creationDate = createdAt
            // No location is ever set, and the photo data itself carries none (`PRIV-04`).
            request.location = nil
            request.addResource(with: .photo, data: data, options: nil)
        }
    }

    private static func access(_ status: PHAuthorizationStatus) -> PhotoLibraryAccess {
        switch status {
        case .notDetermined: .notDetermined
        case .authorized, .limited: .granted
        case .denied, .restricted: .denied
        @unknown default: .denied
        }
    }
}
