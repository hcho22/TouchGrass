import SwiftUI

@main
struct TouchGrassApp: App {
    @State private var environment = AppEnvironment.make()

    var body: some Scene {
        WindowGroup {
            if let controller = environment.controller, let sync = environment.sync, let firstLaunch = environment.firstLaunch {
                RootView(controller: controller, sync: sync, firstLaunch: firstLaunch, makeCamera: environment.makeCamera)
            } else {
                StorageErrorView()
            }
        }
    }
}

/// Builds the app's dependencies: the on-device store, sync, the motion source, the clock, and the camera.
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

        #if DEBUG
        let options = DebugOptions.current()
        if options.resetState { resetDebugState() }
        if options.timeScale > 1 { clock = .accelerated(scale: options.timeScale) }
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
        #endif
        if transport == nil, let container = CloudSyncConfiguration.containerIdentifier {
            transport = CloudKitTransport(containerIdentifier: container, stateURL: CloudKitTransport.defaultStateURL)
        }

        do {
            try FileManager.default.createDirectory(at: .applicationSupportDirectory, withIntermediateDirectories: true)
            let store = try WalkStore.open(at: WalkStore.defaultURL)
            let photos = SightingPhotoStore(directory: SightingPhotoStore.defaultDirectory)
            let controller = WalkController(store: store, photos: photos, motion: motion, clock: clock)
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
            WalkController.pendingFinishKey, "TGDebugClockAnchor", "TGFieldBattery", FirstLaunch.doneKey,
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
