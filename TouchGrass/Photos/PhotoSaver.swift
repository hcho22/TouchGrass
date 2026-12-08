import Foundation
import Observation

/// Saves copies of Sightings to the Photos library: on request with "Save to Photos" (`JRNL-09`), and right after
/// capture while the per-device auto-save setting is on (`JRNL-10`).
///
/// A Sighting stays in the app's own storage whatever happens here (`JRNL-11`); the copy in Photos belongs to the
/// Walker's photo library and is never touched again (`SIGHT-12`).
@Observable
final class PhotoSaver {
    nonisolated enum Outcome: Equatable, Sendable {
        case saved
        /// Add-only access is denied or restricted (`PERM-05`).
        case accessDenied
        case failed
    }

    @ObservationIgnored let library: PhotoLibrary
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let exporter = PhotoExporter()

    /// Whether every Sighting taken on this device is also added to Photos right after capture.
    /// Per device, never synced (`SET-06`, `OQ-22`), and off by default (`JRNL-10`).
    private(set) var isAutoSaveOn: Bool
    /// How the auto-save of each Sighting taken since launch went, for the post-capture card.
    private(set) var autoSaveOutcomes: [UUID: Outcome] = [:]
    /// Copies being written right now.
    private(set) var savesInFlight = 0

    static let autoSaveKey = "TGAutoSaveSightingsToPhotos"

    init(library: PhotoLibrary, defaults: UserDefaults = .standard) {
        self.library = library
        self.defaults = defaults
        isAutoSaveOn = defaults.bool(forKey: Self.autoSaveKey)
    }

    var access: PhotoLibraryAccess { library.access }

    /// Shows the system prompt for add-only access; the caller shows its explanation first (`PRIV-01`).
    func requestAccess() async -> PhotoLibraryAccess {
        await library.requestAccess()
    }

    /// Adds a copy of a Sighting's photo to Photos (`JRNL-09`). Saving the same Sighting again adds another copy.
    ///
    /// Asks for access only when it has never been asked; the caller explains first.
    func save(photoAt url: URL, capturedAt: Date) async -> Outcome {
        if library.access == .notDetermined { _ = await library.requestAccess() }
        guard library.access == .granted else { return .accessDenied }
        savesInFlight += 1
        defer { savesInFlight -= 1 }
        do {
            // Reading and re-checking the photo happens off the main thread, one photo at a time.
            let data = try await exporter.photoForLibrary(at: url)
            try await library.addPhoto(data, createdAt: capturedAt)
            return .saved
        } catch {
            return library.access == .granted ? .failed : .accessDenied
        }
    }

    /// Turns auto-save on or off (`JRNL-10`).
    ///
    /// Turning it on asks for add-only access the first time (the caller explains first), and stays off when access
    /// is denied (`PERM-05`). Returns the access it ended with.
    @discardableResult
    func setAutoSave(_ isOn: Bool) async -> PhotoLibraryAccess {
        guard isOn else {
            store(autoSave: false)
            return library.access
        }
        var access = library.access
        if access == .notDetermined { access = await library.requestAccess() }
        store(autoSave: access == .granted)
        return access
    }

    /// Adds a Sighting just taken on this device to Photos when auto-save is on (`JRNL-10`, section 7.5).
    ///
    /// Only the capture path calls this, so Sightings that arrive from other devices or were taken before
    /// auto-save was on are never saved (`OQ-22`). When access has been taken away, auto-save turns back off
    /// (`PERM-05`).
    func autoSaveNewSighting(id: UUID, photoAt url: URL, capturedAt: Date) {
        guard isAutoSaveOn else { return }
        Task {
            let outcome = await save(photoAt: url, capturedAt: capturedAt)
            if outcome == .accessDenied { store(autoSave: false) }
            autoSaveOutcomes[id] = outcome
        }
    }

    private func store(autoSave: Bool) {
        isAutoSaveOn = autoSave
        defaults.set(autoSave, forKey: Self.autoSaveKey)
    }
}

/// Prepares Sighting photos for the Photos library off the main thread, one at a time, so saving many never
/// crowds out the rest of the app.
actor PhotoExporter {
    /// The stored photo, checked again to carry no location metadata (`PRIV-04`).
    func photoForLibrary(at url: URL) throws -> Data {
        try PhotoMetadata.removingLocation(from: Data(contentsOf: url))
    }
}
