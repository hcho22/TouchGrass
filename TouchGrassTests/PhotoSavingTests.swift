import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers
@testable import TouchGrass

/// "Save to Photos", auto-save, and add-only Photos access (M3-T6).
@Suite("Saving to Photos", .serialized)
struct PhotoSavingTests {
    func saver(_ library: FakePhotoLibrary) -> PhotoSaver {
        PhotoSaver(library: library, defaults: UserDefaults(suiteName: "PhotoSaving-\(UUID().uuidString)")!)
    }

    func storedPhoto(withLocation: Bool = false) throws -> (URL, SightingPhotoStore) {
        let folder = FileManager.default.temporaryDirectory.appending(path: "PhotoSaving-\(UUID().uuidString)")
        let photos = SightingPhotoStore(directory: folder)
        let data = try PhotoMetadataTests().photo(type: .heic, withLocation: withLocation)
        let fileName = try photos.save(data, id: UUID())
        return (photos.url(for: fileName), photos)
    }

    /// Waits for auto-saves started in the background.
    func settle(_ condition: () -> Bool) async {
        for _ in 0..<200 where !condition() {
            try? await Task.sleep(for: .milliseconds(10))
        }
    }

    @Test func savingAddsACopyAndCanBeRepeated() async throws {
        // JRNL-09, PERM-05: the first save asks for add-only access once; saving again adds another copy.
        let library = FakePhotoLibrary(access: .notDetermined, promptAnswer: .granted)
        let saver = saver(library)
        let (url, _) = try storedPhoto()
        let capturedAt = Date(timeIntervalSince1970: 1_796_126_400)
        #expect(await saver.save(photoAt: url, capturedAt: capturedAt) == .saved)
        #expect(await saver.save(photoAt: url, capturedAt: capturedAt) == .saved)
        #expect(library.items.count == 2)
        #expect(library.items.allSatisfy { $0.createdAt == capturedAt })
        #expect(library.promptCount == 1)
    }

    @Test func aDeniedSaveSavesNothing() async throws {
        let library = FakePhotoLibrary(access: .notDetermined, promptAnswer: .denied)
        let saver = saver(library)
        let (url, _) = try storedPhoto()
        #expect(await saver.save(photoAt: url, capturedAt: .now) == .accessDenied)
        #expect(await saver.save(photoAt: url, capturedAt: .now) == .accessDenied)
        #expect(library.items.isEmpty)
        #expect(library.promptCount == 1)
    }

    @Test func savedCopiesCarryNoLocation() async throws {
        // PRIV-04: even a photo that somehow had GPS data reaches Photos without it.
        let library = FakePhotoLibrary(access: .granted)
        let (url, _) = try storedPhoto()
        let withLocation = try PhotoMetadataTests().photo(type: .heic, withLocation: true)
        try withLocation.write(to: url) // bypass the store's own clean-up
        #expect(PhotoMetadata.hasLocation(try Data(contentsOf: url)))
        #expect(await saver(library).save(photoAt: url, capturedAt: .now) == .saved)
        let copy = try #require(library.items.first?.data)
        #expect(!PhotoMetadata.hasLocation(copy))
    }

    @Test func autoSaveIsOffByDefaultAndStaysOffWhenDenied() async throws {
        let denied = FakePhotoLibrary(access: .notDetermined, promptAnswer: .denied)
        let defaults = UserDefaults(suiteName: "PhotoSaving-\(UUID().uuidString)")!
        let saver = PhotoSaver(library: denied, defaults: defaults)
        #expect(!saver.isAutoSaveOn) // JRNL-10
        #expect(await saver.setAutoSave(true) == .denied) // PERM-05
        #expect(!saver.isAutoSaveOn)

        let granted = FakePhotoLibrary(access: .notDetermined, promptAnswer: .granted)
        let second = PhotoSaver(library: granted, defaults: defaults)
        #expect(await second.setAutoSave(true) == .granted)
        #expect(second.isAutoSaveOn)
        // It is a setting of this device, kept across launches.
        #expect(PhotoSaver(library: granted, defaults: defaults).isAutoSaveOn)
        await second.setAutoSave(false)
        #expect(!PhotoSaver(library: granted, defaults: defaults).isAutoSaveOn)
    }

    @Test func autoSaveSavesEachNewSightingTakenOnThisPhoneOnly() async throws {
        // JRNL-10, OQ-22
        let world = SyncWorld()
        let phoneA = try world.device("A")
        let phoneB = try world.device("B")
        try await phoneA.takeWalk(walkingMinutes: 10, sightings: 1) // before auto-save was on
        #expect(await phoneA.photoSaver.setAutoSave(true) == .granted)
        #expect(await phoneB.photoSaver.setAutoSave(true) == .granted)

        let walk = try await phoneA.takeWalk(walkingMinutes: 11, sightings: 2)
        await settle { phoneA.photoLibrary.items.count >= 2 }
        #expect(phoneA.photoLibrary.items.count == 2)
        let captures = try phoneA.store.sightings(forWalk: walk.id).map(\.capturedAt)
        #expect(Set(phoneA.photoLibrary.items.map(\.createdAt)) == Set(captures))
        #expect(phoneA.photoSaver.autoSaveOutcomes.values.allSatisfy { $0 == .saved })

        // Phone B receives all three Sightings and saves none of them.
        await phoneA.syncNow()
        await phoneB.syncNow()
        #expect(try phoneB.sightings().count == 3)
        try await Task.sleep(for: .milliseconds(200))
        #expect(phoneB.photoLibrary.items.isEmpty)
    }

    @Test func autoSaveTurnsItselfOffWhenAccessIsTakenAway() async throws {
        let world = SyncWorld()
        let phone = try world.device("phone")
        #expect(await phone.photoSaver.setAutoSave(true) == .granted)
        phone.photoLibrary.access = .denied
        try await phone.takeWalk(walkingMinutes: 10, sightings: 1)
        await settle { !phone.photoSaver.autoSaveOutcomes.isEmpty }
        #expect(phone.photoSaver.autoSaveOutcomes.values.first == .accessDenied) // PERM-05
        #expect(!phone.photoSaver.isAutoSaveOn)
        #expect(phone.photoLibrary.items.isEmpty)
        // The Sighting itself is safe in the Journal either way (JRNL-11).
        #expect(try phone.sightings().count == 1)
    }

    @Test func theAppNeverAsksToReadThePhotosLibrary() throws {
        // PERM-06, SIGHT-02: Photos is reached in one file, add-only, with nothing that reads or picks.
        let sources = try StringCatalogTests.swiftSources()
        let photosUsers = sources.filter { $0.text.contains("import Photos\n") || $0.text.contains("PHPhotoLibrary") }.map(\.path)
        #expect(photosUsers == ["Photos/PhotoLibrary.swift"])
        let library = try #require(sources.first { $0.path == "Photos/PhotoLibrary.swift" }).text
        #expect(library.contains("requestAuthorization(for: .addOnly)"))
        #expect(library.contains("authorizationStatus(for: .addOnly)"))
        for forbidden in [".readWrite", "PHAsset.fetch", "PHAssetCollection", "PHFetchOptions", "PHImageManager", "requestAuthorization()", "requestAuthorization {"] {
            #expect(!library.contains(forbidden), "Photos/PhotoLibrary.swift uses \(forbidden)")
        }
        for file in sources {
            for picker in ["PhotosPicker", "PHPicker", "UIImagePickerController", "UIDocumentPicker", "UIPasteboard", "onDrop(", "dropDestination", "importsItemProviders"] {
                #expect(!file.text.contains(picker), "\(file.path) uses \(picker)")
            }
        }
        let info = Bundle.main.infoDictionary ?? [:]
        #expect(info["NSPhotoLibraryUsageDescription"] == nil)
        #expect(info["NSPhotoLibraryAddUsageDescription"] != nil)
    }
}
