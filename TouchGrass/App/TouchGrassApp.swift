import SwiftUI

@main
struct TouchGrassApp: App {
    @State private var environment = AppEnvironment.make()

    var body: some Scene {
        WindowGroup {
            if let controller = environment.controller {
                RootView(controller: controller, makeCamera: environment.makeCamera)
            } else {
                StorageErrorView()
            }
        }
    }
}

/// Builds the app's dependencies: the on-device store, the motion source, the clock, and the camera.
@MainActor
final class AppEnvironment {
    let controller: WalkController?
    let makeCamera: () -> SightingCamera

    private init(controller: WalkController?, makeCamera: @escaping () -> SightingCamera) {
        self.controller = controller
        self.makeCamera = makeCamera
    }

    static func make() -> AppEnvironment {
        var clock = AppClock.system
        var motion: MotionSource = CoreMotionSource()
        var makeCamera: () -> SightingCamera = { DeviceSightingCamera() }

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
        #endif

        do {
            try FileManager.default.createDirectory(at: .applicationSupportDirectory, withIntermediateDirectories: true)
            let store = try WalkStore.open(at: WalkStore.defaultURL)
            let controller = WalkController(
                store: store,
                photos: SightingPhotoStore(directory: SightingPhotoStore.defaultDirectory),
                motion: motion,
                clock: clock
            )
            controller.restore()
            return AppEnvironment(controller: controller, makeCamera: makeCamera)
        } catch {
            return AppEnvironment(controller: nil, makeCamera: makeCamera)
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
        for key in [WalkController.pendingFinishKey, "TGDebugClockAnchor", "TGFieldBattery"] {
            UserDefaults.standard.removeObject(forKey: key)
        }
    }
    #endif
}
