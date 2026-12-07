#if DEBUG
import Foundation

/// Launch options that only exist in debug builds, for the simulator, UI tests, and field testing.
///
/// Pass them as launch arguments, for example `-TGMotionScript w720,s60,w360 -TGTimeScale 60`.
/// Release builds compile none of this.
struct DebugOptions {
    /// Wipe the store, Sighting photos, and debug state before launching.
    var resetState: Bool
    /// Use a scripted motion source instead of Core Motion. See `SimulatedMotionSource.Script`.
    var motionScript: String?
    /// The scripted source's starting authorization: notDetermined, authorized, denied, restricted, unavailable.
    var motionAuthorization: String?
    /// What the scripted source's permission prompt answers.
    var motionPromptAnswer: String?
    /// Run the app clock this many times faster than real time.
    var timeScale: Double
    /// Use a generated image instead of the camera. Defaults to on in the simulator, which has no camera.
    var simulatedCamera: Bool
    /// Sync with a stand-in for iCloud kept in this folder instead of CloudKit. Two simulators given the same
    /// folder behave like two iPhones on one iCloud account. See `FakeCloudServer`.
    var fakeCloudFolder: String?
    /// The fake iCloud account's state on this device: available, noAccount, restricted, temporarilyUnavailable.
    var fakeCloudAccount: String?
    /// The fake iCloud's storage is full.
    var fakeCloudQuotaFull: Bool
    /// This device cannot reach the fake iCloud, as in airplane mode.
    var fakeCloudOffline: Bool
    /// Seconds each fetched photo is held back, to show Sightings arriving before their photos.
    var fakeCloudPhotoDelay: Double

    static func current(_ defaults: UserDefaults = .standard) -> DebugOptions {
        #if targetEnvironment(simulator)
        let inSimulator = true
        #else
        let inSimulator = false
        #endif
        let scale = defaults.double(forKey: "TGTimeScale")
        return DebugOptions(
            resetState: defaults.bool(forKey: "TGResetState"),
            motionScript: defaults.string(forKey: "TGMotionScript") ?? (inSimulator ? "w100000" : nil),
            motionAuthorization: defaults.string(forKey: "TGMotionAuthorization"),
            motionPromptAnswer: defaults.string(forKey: "TGMotionPromptAnswer"),
            timeScale: scale > 0 ? scale : 1,
            simulatedCamera: defaults.object(forKey: "TGSimulatedCamera") as? Bool ?? inSimulator,
            fakeCloudFolder: defaults.string(forKey: "TGFakeCloud"),
            fakeCloudAccount: defaults.string(forKey: "TGFakeCloudAccount"),
            fakeCloudQuotaFull: defaults.bool(forKey: "TGFakeCloudQuotaFull"),
            fakeCloudOffline: defaults.bool(forKey: "TGFakeCloudOffline"),
            fakeCloudPhotoDelay: defaults.double(forKey: "TGFakeCloudPhotoDelay")
        )
    }

    /// The fake iCloud these options ask for, if any.
    func fakeCloud(_ defaults: UserDefaults = .standard) -> FakeCloudTransport? {
        guard let fakeCloudFolder else { return nil }
        let folder = URL(filePath: fakeCloudFolder, directoryHint: .isDirectory)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let server = FakeCloudServer(directory: folder)
        server.quotaExceeded = fakeCloudQuotaFull
        let transport = FakeCloudTransport(server: server, tokenStore: defaults)
        transport.account = fakeCloudAccount.flatMap(CloudAccountStatus.init(rawValue:)) ?? .available
        transport.isOnline = !fakeCloudOffline
        if fakeCloudPhotoDelay > 0 { transport.photoDelay = .seconds(fakeCloudPhotoDelay) }
        return transport
    }
}
#endif
