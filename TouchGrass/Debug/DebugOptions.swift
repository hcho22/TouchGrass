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
            simulatedCamera: defaults.object(forKey: "TGSimulatedCamera") as? Bool ?? inSimulator
        )
    }
}
#endif
