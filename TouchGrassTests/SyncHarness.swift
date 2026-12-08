import Foundation
import Testing
@testable import TouchGrass

/// One simulated iPhone: its own store, photos, motion, and Walk controller, connected to a shared fake iCloud.
final class SyncDevice {
    let name: String
    let folder: URL
    let clock: ManualClock
    let motion = FakeMotionSource()
    /// This phone's notifications, already allowed.
    let notifications = FakeNotifications()
    private(set) var defaults: UserDefaults
    let transport: FakeCloudTransport
    private(set) var store: WalkStore
    private(set) var photos: SightingPhotoStore
    private(set) var controller: WalkController
    private(set) var sync: SyncCoordinator
    /// This phone's Photos library, already allowing additions.
    let photoLibrary = FakePhotoLibrary(access: .granted)
    private(set) var photoSaver: PhotoSaver
    private(set) var scheduler: ReminderScheduler

    init(_ name: String, server: FakeCloudServer, clock: ManualClock, accountID: String = "walker") throws {
        self.name = name
        self.clock = clock
        folder = FileManager.default.temporaryDirectory.appending(path: "TouchGrassSync-\(name)-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defaults = UserDefaults(suiteName: "TouchGrassSync-\(UUID().uuidString)")!
        transport = FakeCloudTransport(server: server, accountID: accountID)
        photoSaver = PhotoSaver(library: photoLibrary, defaults: defaults)
        (store, photos, controller, sync, scheduler) = try Self.launch(
            folder: folder, clock: clock, motion: motion, defaults: defaults, transport: transport, photoSaver: photoSaver,
            notifications: notifications
        )
    }

    private static func launch(
        folder: URL, clock: ManualClock, motion: FakeMotionSource, defaults: UserDefaults, transport: FakeCloudTransport,
        photoSaver: PhotoSaver, notifications: FakeNotifications
    ) throws -> (WalkStore, SightingPhotoStore, WalkController, SyncCoordinator, ReminderScheduler) {
        let store = try WalkStore.open(at: folder.appending(path: "TouchGrass.store"))
        let photos = SightingPhotoStore(directory: folder.appending(path: "Sightings"))
        let controller = WalkController(store: store, photos: photos, motion: motion, clock: clock.appClock, photoSaver: photoSaver,
                                        notifications: notifications, defaults: defaults,
                                        timeZone: { TimeZone(identifier: "Europe/London")! })
        let sync = SyncCoordinator(store: store, photos: photos, transport: transport, defaults: defaults,
                                   now: { [clock] in clock.now }, sendDelay: nil)
        sync.start()
        controller.restore()
        return (store, photos, controller, sync, ReminderScheduler(controller: controller, notifications: notifications))
    }

    /// Deletes the app and installs it again: the device's files and settings are gone, iCloud is not.
    func reinstall() throws {
        try FileManager.default.removeItem(at: folder)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defaults = UserDefaults(suiteName: "TouchGrassSync-\(UUID().uuidString)")!
        transport.resetServerState()
        transport.removePending(transport.pending)
        photoSaver = PhotoSaver(library: photoLibrary, defaults: defaults)
        (store, photos, controller, sync, scheduler) = try Self.launch(
            folder: folder, clock: clock, motion: motion, defaults: defaults, transport: transport, photoSaver: photoSaver,
            notifications: notifications
        )
    }

    /// Terminates the app and opens it again on the same files; whatever the transport held in memory is gone.
    func relaunch() throws {
        transport.removePending(transport.pending)
        photoSaver = PhotoSaver(library: photoLibrary, defaults: defaults)
        (store, photos, controller, sync, scheduler) = try Self.launch(
            folder: folder, clock: clock, motion: motion, defaults: defaults, transport: transport, photoSaver: photoSaver,
            notifications: notifications
        )
    }

    var isOnline: Bool {
        get { transport.isOnline }
        set { transport.isOnline = newValue }
    }

    func syncNow() async { await sync.syncNow() }

    /// Takes a whole Walk: `walkingMinutes` of walking, then a Finish, with `sightings` Sightings along the way.
    @discardableResult
    func takeWalk(walkingMinutes: Double, sightings: Int = 1) async throws -> Walk {
        try controller.startWalk()
        let walk = try #require(controller.activeWalk)
        motion.storedRecords = [MotionRecord(start: walk.startTime, kinds: .walking, confidence: .high)]
        for index in 0..<sightings {
            clock.now = walk.startTime.addingTimeInterval(Double(index + 1) * 20)
            try await controller.addSighting(photo: samplePhotoData(), capturedAt: clock.now)
        }
        clock.now = walk.startTime.addingTimeInterval(walkingMinutes * 60)
        await controller.finish()
        controller.acknowledgeFinish()
        clock.advance(minutes: 1)
        return walk
    }

    func sightings() throws -> [Sighting] { try store.allSightings() }

    func sighting(_ id: UUID) throws -> Sighting? { try store.sighting(id: id) }

    func setLookalike(_ text: String, of id: UUID) throws {
        let sighting = try #require(try store.sighting(id: id))
        try store.setLookalike(text, of: sighting, at: clock.now)
    }

    func deleteSighting(_ id: UUID) throws {
        let sighting = try #require(try store.sighting(id: id))
        let fileName = sighting.photoFileName
        try store.delete(sighting)
        try photos.delete(fileName: fileName)
    }

    func photoExists(for id: UUID) -> Bool {
        guard let sighting = try? store.sighting(id: id), !sighting.photoFileName.isEmpty else { return false }
        return FileManager.default.fileExists(atPath: photos.url(for: sighting.photoFileName).path)
    }

    deinit { try? FileManager.default.removeItem(at: folder) }
}

/// Two or more devices on one fake iCloud account, sharing one clock.
final class SyncWorld {
    let server = FakeCloudServer()
    let clock = ManualClock(LifecycleHarness.start)

    func device(_ name: String) throws -> SyncDevice {
        try SyncDevice(name, server: server, clock: clock)
    }
}
