import SwiftUI

@main
struct TouchGrassApp: App {
    @State private var environment = AppEnvironment.make()

    var body: some Scene {
        WindowGroup {
            if let controller = environment.controller, let sync = environment.sync, let firstLaunch = environment.firstLaunch,
               let photoSaver = controller.photoSaver {
                RootView(controller: controller, sync: sync, firstLaunch: firstLaunch, photoSaver: photoSaver, makeCamera: environment.makeCamera)
                #if DEBUG
                    // After launch: drawing the seed's photos while the app is still starting resets its accent colour.
                    .task {
                        if DebugOptions.current().seedJournal {
                            JournalSeed.fill(store: controller.store, photos: controller.photos, now: controller.now())
                        }
                    }
                #endif
            } else {
                StorageErrorView()
            }
        }
    }
}

/// Builds the app's dependencies: the on-device store, sync, the motion source, the clock, the camera, and the
/// Photos library.
@MainActor
final class AppEnvironment {
    let controller: WalkController?
    let sync: SyncCoordinator?
    let firstLaunch: FirstLaunch?
    let makeCamera: () -> SightingCamera

    private init(controller: WalkController?, sync: SyncCoordinator?, firstLaunch: FirstLaunch?, makeCamera: @escaping () -> SightingCamera) {
        self.controller = controller
        self.sync = sync
        self.firstLaunch = firstLaunch
        self.makeCamera = makeCamera
    }

    static func make() -> AppEnvironment {
        var clock = AppClock.system
        var motion: MotionSource = CoreMotionSource()
        var makeCamera: () -> SightingCamera = { DeviceSightingCamera() }
        var transport: CloudTransport?
        var photoLibrary: PhotoLibrary = SystemPhotoLibrary()

        #if DEBUG
        let options = DebugOptions.current()
        if options.resetState { resetDebugState() }
        if options.timeScale > 1 || options.clockStart != nil {
            clock = .accelerated(scale: options.timeScale, start: options.clockStart)
        }
        if let script = options.motionScript {
            motion = SimulatedMotionSource(
                script: script,
                authorization: options.motionAuthorization,
                promptAnswer: options.motionPromptAnswer,
                clock: clock
            )
        }
        if options.simulatedCamera { makeCamera = { SimulatedSightingCamera() } }
        transport = options.fakeCloud()
        if let fake = options.photoLibrary() { photoLibrary = fake }
        #endif
        if transport == nil, let container = CloudSyncConfiguration.containerIdentifier {
            transport = CloudKitTransport(containerIdentifier: container, stateURL: CloudKitTransport.defaultStateURL)
        }

        do {
            try FileManager.default.createDirectory(at: .applicationSupportDirectory, withIntermediateDirectories: true)
            let store = try WalkStore.open(at: WalkStore.defaultURL)
            let photos = SightingPhotoStore(directory: SightingPhotoStore.defaultDirectory)
            let photoSaver = PhotoSaver(library: photoLibrary)
            let controller = WalkController(store: store, photos: photos, motion: motion, clock: clock, photoSaver: photoSaver)
            #if DEBUG
            if let script = options.seedProgress {
                ProgressSeed.fill(store: store, script: script, plantName: options.plantName, now: clock.now())
            }
            #endif
            controller.restore()
            let firstLaunch = FirstLaunch(store: store)
            // Sync keeps wall-clock time, even when a debug build speeds up the Walk clock.
            let sync = SyncCoordinator(store: store, photos: photos, transport: transport)
            return AppEnvironment(controller: controller, sync: sync, firstLaunch: firstLaunch, makeCamera: makeCamera)
        } catch {
            return AppEnvironment(controller: nil, sync: nil, firstLaunch: nil, makeCamera: makeCamera)
        }
    }

    #if DEBUG
    private static func resetDebugState() {
        let fileManager = FileManager.default
        let store = WalkStore.defaultURL
        for suffix in ["", "-shm", "-wal"] {
            try? fileManager.removeItem(at: URL(filePath: store.path + suffix))
        }
        try? SightingPhotoStore(directory: SightingPhotoStore.defaultDirectory).removeAll()
        try? fileManager.removeItem(at: CloudKitTransport.defaultStateURL)
        for key in [
            WalkController.pendingFinishKey, AppClock.debugAnchorKey, AppClock.debugOriginKey, "TGFieldBattery", FirstLaunch.doneKey,
            TimeZoneHistory.key, PhotoSaver.autoSaveKey, StreakFreezeNotices.shownKey, StreakFreezeNotices.dismissedKey,
            SyncCoordinator.noticeSeenKey, SyncCoordinator.lastSyncedKey, "TGFakeCloudToken", "TGFakeCloudZoneGeneration",
        ] {
            UserDefaults.standard.removeObject(forKey: key)
        }
    }
    #endif
}

/// Whether this build syncs through iCloud, and with which container.
///
/// The container comes from `TG_CLOUDKIT_CONTAINER` through Info.plist, and is set only when the build carries the
/// iCloud entitlement (`Config/iCloud.xcconfig`), since CloudKit stops an app that lacks it. Without it the app
/// keeps everything on the device and says so in Settings.
enum CloudSyncConfiguration {
    static var containerIdentifier: String? {
        guard let value = Bundle.main.object(forInfoDictionaryKey: "TGCloudKitContainer") as? String,
              value.hasPrefix("iCloud.") else { return nil }
        return value
    }
}
