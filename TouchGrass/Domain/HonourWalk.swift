import Foundation

/// The rules of an Honour Walk, which records no motion data and counts elapsed time instead (section 6.2).
nonisolated enum HonourWalkRules {
    /// An Honour Walk ends itself this long after it started (`HON-04`, `OQ-07`).
    static let timeLimit: TimeInterval = 2 * 60 * 60

    /// An Honour Walk at one instant, computed from its start and its Sightings alone (`HON-03`).
    nonisolated struct Evaluation: Equatable, Sendable {
        /// Elapsed time since the start, never past the time limit; it stands in for walking time.
        var elapsedSeconds: TimeInterval
        /// When the Walk met both conditions: 10 elapsed minutes and a Sighting taken during it.
        var barMetAt: Date?
        /// Set once the time limit has passed: the moment the Walk ended itself.
        var automaticEnd: Date?
        /// The Sightings taken before the Walk ended, which are the ones that count.
        var sightingCount: Int
    }

    /// Evaluates an Honour Walk that started at `start`, at `now`.
    ///
    /// Nothing depends on the app running: everything follows from the start instant, the Sighting capture times, and the
    /// current time, so a Walk rebuilt after a termination is the same as one watched live (`WALK-14`).
    static func evaluate(start: Date, sightingTimes: [Date], now: Date) -> Evaluation {
        let limit = start.addingTimeInterval(timeLimit)
        let end = min(max(now, start), limit)
        let counted = sightingTimes.filter { $0 >= start && $0 <= limit }.sorted()
        let elapsed = end.timeIntervalSince(start)
        var barMetAt: Date?
        if let first = counted.first {
            let met = max(start.addingTimeInterval(WalkRules.barSeconds), first)
            if met <= end { barMetAt = met }
        }
        return Evaluation(
            elapsedSeconds: elapsed,
            barMetAt: barMetAt,
            automaticEnd: now >= limit ? limit : nil,
            sightingCount: counted.filter { $0 <= end }.count
        )
    }
}

/// What tapping Start does, from the declaration and what the phone reports about motion (section 7.3).
nonisolated enum StartRules {
    nonisolated enum Decision: Equatable, Sendable {
        /// Start a motion Walk now (`WALK-01`).
        case motionWalk
        /// Start an Honour Walk now (`HON-01`, `HON-07`).
        case honourWalk(HonourReason)
        /// First Start: explain motion access, then show the system prompt (`PERM-01`).
        case explainMotion
        /// Motion access is denied, so explain and start nothing (`PERM-02`, `HON-02`).
        case motionDenied
        /// iOS reports motion access as restricted, which is what it reports when the Walker turns Fitness Tracking
        /// off; that is handled as a denial (`OQ-08`).
        case motionRestricted
    }

    nonisolated enum HonourReason: Equatable, Sendable {
        /// The Walker turned on "I don't walk on foot" (`SET-03`).
        case declaration
        /// The phone cannot record motion (`OQ-08`).
        case deviceCannotRecordMotion
    }

    /// Whether the phone cannot record motion at all, which makes the Walker eligible for Honour Walks (`HON-01`).
    ///
    /// `OQ-08` makes two system states eligible: step counting unavailable on the hardware, and access restricted by
    /// device management or Screen Time in a way the Walker cannot change. It also says that whatever iOS reports when
    /// the Walker turns off Fitness Tracking is a denial. iOS reports that case as restricted, the same state as a
    /// Screen Time or device-management restriction, and offers no way to tell the two apart, so a restricted state
    /// is handled as a denial (`HON-02`): an Honour Walk is never something a Walker can switch on by turning motion
    /// off. Only missing hardware remains, and the field protocol records the restricted states seen on real iPhones.
    static func deviceCannotRecordMotion(isAvailable: Bool, authorization: MotionAuthorization) -> Bool {
        !isAvailable
    }

    static func decide(declaration: Bool, motionAvailable: Bool, authorization: MotionAuthorization) -> Decision {
        // While the declaration is on, every Walk is an Honour Walk, and motion access is never asked for (`HON-07`).
        if declaration { return .honourWalk(.declaration) }
        if deviceCannotRecordMotion(isAvailable: motionAvailable, authorization: authorization) {
            return .honourWalk(.deviceCannotRecordMotion)
        }
        switch authorization {
        case .authorized: return .motionWalk
        case .notDetermined: return .explainMotion
        case .denied: return .motionDenied
        case .restricted: return .motionRestricted
        }
    }
}
