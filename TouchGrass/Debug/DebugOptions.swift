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
    /// Use a stand-in Photos library with this add-only access state (notDetermined, granted, denied) instead of the
    /// phone's own library.
    var fakePhotoLibrary: String?
    /// What the stand-in Photos library's permission prompt answers (granted or denied).
    var fakePhotoLibraryAnswer: String?
    /// Start the app clock at this instant (ISO 8601, such as `2026-12-06T23:55:00Z`) instead of now; with
    /// `-TGTimeScale` it then runs faster from there.
    var clockStart: Date?
    /// Fill an empty Journal with Walks and Sightings over the last few weeks, for screenshots and UI tests.
    var seedJournal: Bool
    /// Fill an empty store with a history of dates ending yesterday, such as `w7 m1`. See `ProgressSeed`.
    var seedProgress: String?
    /// The Plant's name for seeded data and `onboarded`.
    var plantName: String?
    /// Finish onboarding without showing it: name the Plant (`plantName`, or Fern) and pick the default reminder time.
    var onboarded: Bool
    /// Turn the "I don't walk on foot" declaration on or off at launch.
    var doesNotWalkOnFoot: Bool?
    /// Use a stand-in for the system's notifications with this permission state (notDetermined, granted, denied).
    var fakeNotifications: String?
    /// What the stand-in's permission prompt answers (granted or denied).
    var fakeNotificationsAnswer: String?
    /// Move to another time zone at an instant of the app clock, such as `Pacific/Kiritimati@2026-12-07T11:30:00Z`.
    var timeZoneChange: DebugTimeZoneChange?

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
            simulatedCamera: optionalBool("TGSimulatedCamera", defaults) ?? inSimulator,
            fakeCloudFolder: defaults.string(forKey: "TGFakeCloud"),
            fakeCloudAccount: defaults.string(forKey: "TGFakeCloudAccount"),
            fakeCloudQuotaFull: defaults.bool(forKey: "TGFakeCloudQuotaFull"),
            fakeCloudOffline: defaults.bool(forKey: "TGFakeCloudOffline"),
            fakeCloudPhotoDelay: defaults.double(forKey: "TGFakeCloudPhotoDelay"),
            fakePhotoLibrary: defaults.string(forKey: "TGFakePhotoLibrary"),
            fakePhotoLibraryAnswer: defaults.string(forKey: "TGFakePhotoLibraryAnswer"),
            clockStart: defaults.string(forKey: "TGClockStart").flatMap { try? Date($0, strategy: .iso8601) },
            seedJournal: defaults.bool(forKey: "TGSeedJournal"),
            seedProgress: defaults.string(forKey: "TGSeedProgress"),
            plantName: defaults.string(forKey: "TGPlantName"),
            onboarded: defaults.bool(forKey: "TGOnboarded"),
            doesNotWalkOnFoot: optionalBool("TGDoesNotWalkOnFoot", defaults),
            fakeNotifications: defaults.string(forKey: "TGFakeNotifications"),
            fakeNotificationsAnswer: defaults.string(forKey: "TGFakeNotificationsAnswer"),
            timeZoneChange: DebugTimeZoneChange(defaults.string(forKey: "TGTimeZoneChange"))
        )
    }

    /// A switch that is on, off, or not given. Launch arguments arrive as strings such as `YES`, which `as? Bool` would
    /// never read, so this asks `UserDefaults` to interpret the value only when one is there.
    private static func optionalBool(_ key: String, _ defaults: UserDefaults) -> Bool? {
        defaults.object(forKey: key) == nil ? nil : defaults.bool(forKey: key)
    }

    /// The stand-in Photos library these options ask for, if any.
    func photoLibrary() -> FakePhotoLibrary? {
        guard let fakePhotoLibrary else { return nil }
        return FakePhotoLibrary(
            access: PhotoLibraryAccess(rawValue: fakePhotoLibrary) ?? .notDetermined,
            promptAnswer: fakePhotoLibraryAnswer.flatMap(PhotoLibraryAccess.init(rawValue:)) ?? .granted
        )
    }

    /// The stand-in for the system's notifications these options ask for, if any.
    func notifications() -> FakeNotifications? {
        guard let fakeNotifications else { return nil }
        return FakeNotifications(
            access: NotificationAuthorization(rawValue: fakeNotifications) ?? .notDetermined,
            promptAnswer: fakeNotificationsAnswer.flatMap(NotificationAuthorization.init(rawValue:)) ?? .granted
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
