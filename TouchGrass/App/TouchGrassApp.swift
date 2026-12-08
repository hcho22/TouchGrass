import SwiftUI

@main
struct TouchGrassApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var environment = AppEnvironment.make()

    var body: some Scene {
        WindowGroup {
            if let services = environment.services {
                RootView(services: services, router: .shared)
                #if DEBUG
                    // After launch: drawing the seed's photos while the app is still starting resets its accent colour.
                    .task {
                        let options = DebugOptions.current()
                        if options.seedJournal {
                            JournalSeed.fill(store: services.controller.store, photos: services.controller.photos, now: services.controller.now())
                        }
                        await options.timeZoneChange?.run(now: services.controller.now)
                    }
                #endif
            } else {
                StorageErrorView()
            }
        }
    }
}

/// Everything the screens work with, made once at launch.
@MainActor
struct AppServices {
    let controller: WalkController
    let sync: SyncCoordinator
    let onboarding: Onboarding
    let photoSaver: PhotoSaver
    let scheduler: ReminderScheduler
    let eraser: DataEraser
    let makeCamera: () -> SightingCamera
}

/// Builds the app's dependencies: the on-device store, sync, the motion source, the clock, the camera, the
/// Photos library, and notifications.
@MainActor
final class AppEnvironment {
    let services: AppServices?

    private init(services: AppServices?) {
        self.services = services
    }

    static func make() -> AppEnvironment {
        var clock = AppClock.system
        var motion: MotionSource = CoreMotionSource()
        var makeCamera: () -> SightingCamera = { DeviceSightingCamera() }
        var transport: CloudTransport?
        var photoLibrary: PhotoLibrary = SystemPhotoLibrary()
        var notifications: LocalNotifications = SystemNotifications()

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
        if let fake = options.notifications() { notifications = fake }
        #endif
        if transport == nil, let container = CloudSyncConfiguration.containerIdentifier {
            transport = CloudKitTransport(containerIdentifier: container, stateURL: CloudKitTransport.defaultStateURL)
        }

        do {
            try FileManager.default.createDirectory(at: .applicationSupportDirectory, withIntermediateDirectories: true)
            let store = try WalkStore.open(at: WalkStore.defaultURL)
            let photos = SightingPhotoStore(directory: SightingPhotoStore.defaultDirectory)
            let photoSaver = PhotoSaver(library: photoLibrary)
            let controller = WalkController(
                store: store, photos: photos, motion: motion, clock: clock, photoSaver: photoSaver, notifications: notifications
            )
            #if DEBUG
            if let script = options.seedProgress {
                ProgressSeed.fill(store: store, script: script, plantName: options.plantName, now: clock.now())
            }
            #endif
            controller.restore()
            let onboarding = Onboarding(store: store)
            #if DEBUG
            // A seeded history (`-TGSeedProgress`) already names the Plant, which makes onboarding count as done; the
            // reminder settings still need saving, or no reminder is ever scheduled.
            if options.onboarded,
               !onboarding.isDone || (try? store.plants().isEmpty) == true || (try? store.preferences()) == nil {
                // With a seeded history, the Walker started on its first date.
                let started = options.seedProgress.flatMap { ProgressSeed.firstDate(script: $0, now: clock.now()) }
                try? store.completeOnboarding(
                    plantName: options.plantName ?? "Fern", reminderMinutes: ReminderRules.defaultMinutes,
                    date: started ?? LocalDate(clock.now(), in: .current), at: clock.now()
                )
                onboarding.skipForDebug()
            }
            if let declaration = options.doesNotWalkOnFoot {
                try? store.setDoesNotWalkOnFoot(declaration, at: clock.now())
            }
            #endif
            // Sync keeps wall-clock time, even when a debug build speeds up the Walk clock.
            let sync = SyncCoordinator(store: store, photos: photos, transport: transport)
            let scheduler = ReminderScheduler(controller: controller, notifications: notifications)
            let eraser = DataEraser(controller: controller, sync: sync, scheduler: scheduler, photoSaver: photoSaver, onboarding: onboarding)
            return AppEnvironment(services: AppServices(
                controller: controller, sync: sync, onboarding: onboarding, photoSaver: photoSaver, scheduler: scheduler,
                eraser: eraser, makeCamera: makeCamera
            ))
        } catch {
            return AppEnvironment(services: nil)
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
            WalkController.pendingFinishKey, AppClock.debugAnchorKey, AppClock.debugOriginKey, "TGFieldBattery", Onboarding.doneKey,
            Onboarding.startedKey,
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
