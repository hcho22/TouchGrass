import CoreMotion
import Foundation

/// Motion records from the iPhone's motion coprocessor through Core Motion (`PLAT-03`).
///
/// The coprocessor classifies motion from the built-in step-counting sensors and keeps those records for
/// several days whether or not Touch Grass is running.
/// That is what lets a Walk keep counting while the app is suspended or terminated, with no location and no
/// background execution (`WALK-14`, `BATT-01`): the app reads the records back whenever it becomes active.
final class CoreMotionSource: MotionSource {
    private let manager = CMMotionActivityManager()
    private var isUpdating = false

    var isAvailable: Bool { CMMotionActivityManager.isActivityAvailable() }

    var authorization: MotionAuthorization {
        Self.authorization(from: CMMotionActivityManager.authorizationStatus())
    }

    let refreshInterval: Duration = .seconds(30)

    func requestAuthorization() async -> MotionAuthorization {
        guard authorization == .notDetermined else { return authorization }
        // Core Motion has no explicit request call: the first query shows the system prompt.
        let now = Date()
        _ = try? await records(from: now.addingTimeInterval(-60), to: now)
        // The query can return before the Walker answers, so wait for the answer.
        let deadline = ContinuousClock.now + .seconds(60)
        while authorization == .notDetermined, ContinuousClock.now < deadline {
            try? await Task.sleep(for: .milliseconds(100))
        }
        return authorization
    }

    func records(from start: Date, to end: Date) async throws -> [MotionRecord] {
        try await withCheckedThrowingContinuation { continuation in
            // Results arrive on the main queue, matching this type's isolation.
            manager.queryActivityStarting(from: start, to: end, to: .main) { activities, error in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume(returning: (activities ?? []).map(MotionRecord.init(activity:)))
                }
            }
        }
    }

    func startLiveUpdates(_ handler: @escaping @MainActor (MotionRecord) -> Void) {
        guard isAvailable, !isUpdating else { return }
        isUpdating = true
        manager.startActivityUpdates(to: .main) { activity in
            guard let activity else { return }
            MainActor.assumeIsolated {
                handler(MotionRecord(activity: activity))
            }
        }
    }

    func stopLiveUpdates() {
        guard isUpdating else { return }
        isUpdating = false
        manager.stopActivityUpdates()
    }

    func attach(toWalkStartingAt start: Date) {}

    static func authorization(from status: CMAuthorizationStatus) -> MotionAuthorization {
        switch status {
        case .notDetermined: .notDetermined
        case .authorized: .authorized
        case .denied: .denied
        case .restricted: .restricted
        @unknown default: .denied
        }
    }
}

extension MotionRecord {
    init(activity: CMMotionActivity) {
        var kinds: Kinds = []
        if activity.stationary { kinds.insert(.stationary) }
        if activity.walking { kinds.insert(.walking) }
        if activity.running { kinds.insert(.running) }
        if activity.automotive { kinds.insert(.automotive) }
        if activity.cycling { kinds.insert(.cycling) }
        if activity.unknown { kinds.insert(.unknown) }

        let confidence: Confidence = switch activity.confidence {
        case .low: .low
        case .medium: .medium
        case .high: .high
        @unknown default: .low
        }
        self.init(start: activity.startDate, kinds: kinds, confidence: confidence)
    }
}
