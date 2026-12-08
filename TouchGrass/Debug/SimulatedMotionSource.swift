#if DEBUG
import Foundation

/// A scripted motion source for the simulator and UI tests, which have no motion coprocessor.
///
/// The script is anchored to the Walk's start, so `w360,s60,w360` means: walk for 6 minutes, stand still for
/// 1 minute, walk for 6 more, then stand still from then on.
final class SimulatedMotionSource: MotionSource {
    struct Segment: Equatable {
        var kinds: MotionRecord.Kinds
        var seconds: TimeInterval
    }

    private let script: [Segment]
    private let clock: AppClock
    private let promptAnswer: MotionAuthorization
    private var anchor: Date?

    let isAvailable: Bool
    private(set) var authorization: MotionAuthorization
    let refreshInterval: Duration = .milliseconds(250)

    init(script: String, authorization: String?, promptAnswer: String?, clock: AppClock) {
        self.script = Self.parse(script)
        self.clock = clock
        self.isAvailable = authorization != "unavailable"
        self.authorization = MotionAuthorization(rawValue: authorization ?? "") ?? .authorized
        self.promptAnswer = MotionAuthorization(rawValue: promptAnswer ?? "") ?? .authorized
    }

    func requestAuthorization() async -> MotionAuthorization {
        if authorization == .notDetermined {
            try? await Task.sleep(for: .milliseconds(300))
            authorization = promptAnswer
        }
        return authorization
    }

    func records(from start: Date, to end: Date) async throws -> [MotionRecord] {
        guard authorization == .authorized else {
            throw NSError(domain: "TouchGrass.SimulatedMotion", code: 105)
        }
        guard let anchor else { return [] }
        var records: [MotionRecord] = []
        var cursor = anchor
        for segment in script {
            guard cursor <= end else { break }
            records.append(MotionRecord(start: cursor, kinds: segment.kinds, confidence: .high))
            cursor = cursor.addingTimeInterval(segment.seconds)
        }
        if cursor <= end {
            records.append(MotionRecord(start: cursor, kinds: .stationary, confidence: .high))
        }
        return records
    }

    func startLiveUpdates(_ handler: @escaping @MainActor (MotionRecord) -> Void) {}
    func stopLiveUpdates() {}

    func attach(toWalkStartingAt start: Date) {
        anchor = start
    }

    /// Parses `w360,s60,r120` into segments: w walking, r running, s stationary, a automotive, c cycling, u unknown.
    static func parse(_ script: String) -> [Segment] {
        script.split(separator: ",").compactMap { token in
            guard let letter = token.first, let seconds = TimeInterval(token.dropFirst()) else { return nil }
            let kinds: MotionRecord.Kinds
            switch letter {
            case "w": kinds = .walking
            case "r": kinds = .running
            case "s": kinds = .stationary
            case "a": kinds = .automotive
            case "c": kinds = .cycling
            case "u": kinds = .unknown
            default: return nil
            }
            return Segment(kinds: kinds, seconds: seconds)
        }
    }
}

extension AppClock {
    static let debugAnchorKey = "TGDebugClockAnchor"
    static let debugOriginKey = "TGDebugClockOrigin"

    /// A clock that runs `scale` times faster than real time from `start` (or from now), continuing across
    /// relaunches that ask for the same start.
    static func accelerated(scale: Double, start: Date? = nil, defaults: UserDefaults = .standard) -> AppClock {
        var anchor = defaults.object(forKey: debugAnchorKey) as? Date
        var origin = defaults.object(forKey: debugOriginKey) as? Date
        if anchor == nil || (start != nil && origin != start) {
            anchor = Date()
            origin = start ?? anchor
            defaults.set(anchor, forKey: debugAnchorKey)
            defaults.set(origin, forKey: debugOriginKey)
        }
        let realAnchor = anchor ?? Date()
        let appOrigin = origin ?? realAnchor
        return AppClock(
            now: { appOrigin.addingTimeInterval(Date().timeIntervalSince(realAnchor) * scale) },
            tickInterval: .milliseconds(250),
            scale: scale
        )
    }
}
#endif
