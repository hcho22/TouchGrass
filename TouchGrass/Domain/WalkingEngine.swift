import Foundation

/// Turns the motion records for a Walk's time range into walking intervals, walking minutes, and an automatic end.
///
/// The engine is a pure function of its inputs, so the same records always give the same answer.
/// That is what lets the app rebuild a Walk from the phone's stored motion records after it was suspended,
/// force-quit, or the phone restarted (`WALK-14`), and what lets fixtures pin down every rule.
nonisolated enum WalkingEngine {
    nonisolated struct Configuration: Equatable, Sendable {
        /// No walking motion for this long ends a motion Walk (`WALK-06`).
        var idleEndSeconds: TimeInterval = WalkRules.idleEndSeconds

        /// On-foot records below this confidence are not counted as walking motion.
        ///
        /// The default counts every on-foot record; the M1 field report decides whether to raise it.
        var minimumConfidence: MotionRecord.Confidence = .low

        static let standard = Configuration()
    }

    /// The Walk ended itself because it went too long without walking motion (`WALK-06`).
    nonisolated struct AutomaticEnd: Equatable, Sendable {
        /// The moment the idle threshold was reached and the Walk ended itself.
        var detectedAt: Date

        /// The Walk's recorded end time: the later of its last walking motion and its last Sighting capture
        /// (`WALK-06`, `OQ-03`), or the Walk's start when it had neither.
        var endTime: Date
    }

    nonisolated struct Evaluation: Equatable, Sendable {
        /// Merged stretches of walking motion inside the Walk, in time order.
        var walkingIntervals: [DateInterval]

        /// Total time of `walkingIntervals`.
        var walkingSeconds: TimeInterval

        /// Whether walking motion is being counted at the evaluation time.
        var isWalkingNow: Bool

        /// The end of the most recent walking motion, if there was any.
        var lastWalkingMotion: Date?

        /// Set when the Walk has ended itself.
        var automaticEnd: AutomaticEnd?

        static let empty = Evaluation(
            walkingIntervals: [],
            walkingSeconds: 0,
            isWalkingNow: false,
            lastWalkingMotion: nil,
            automaticEnd: nil
        )
    }

    /// Evaluates a motion Walk.
    ///
    /// - Parameters:
    ///   - records: Motion records covering the Walk; records from before `walkStart` are allowed and are clipped,
    ///     so walking motion from before the Start tap never counts (`WALK-01`).
    ///   - walkStart: The instant the Walker tapped Start.
    ///   - sightingTimes: Capture times of the Walk's Sightings.
    ///     They never restart the idle clock (`WALK-06`, `OQ-02`), and only affect the recorded end time.
    ///   - now: The evaluation time; the newest record lasts until this moment.
    static func evaluate(
        records: [MotionRecord],
        walkStart: Date,
        sightingTimes: [Date] = [],
        now: Date,
        configuration: Configuration = .standard
    ) -> Evaluation {
        guard now > walkStart else { return .empty }

        let intervals = walkingIntervals(records: records, from: walkStart, to: now, configuration: configuration)

        // Walk the intervals in order, tracking how long the Walk has gone without walking motion.
        // The idle clock starts at the Walk's start and restarts only at the end of walking motion.
        var counted: [DateInterval] = []
        var idleSince = walkStart
        var automaticEnd: AutomaticEnd?

        for interval in intervals {
            if interval.start.timeIntervalSince(idleSince) >= configuration.idleEndSeconds {
                automaticEnd = makeAutomaticEnd(
                    detectedAt: idleSince.addingTimeInterval(configuration.idleEndSeconds),
                    lastWalkingMotion: counted.last?.end,
                    walkStart: walkStart,
                    sightingTimes: sightingTimes
                )
                break
            }
            counted.append(interval)
            idleSince = interval.end
        }

        if automaticEnd == nil, now.timeIntervalSince(idleSince) >= configuration.idleEndSeconds {
            automaticEnd = makeAutomaticEnd(
                detectedAt: idleSince.addingTimeInterval(configuration.idleEndSeconds),
                lastWalkingMotion: counted.last?.end,
                walkStart: walkStart,
                sightingTimes: sightingTimes
            )
        }

        let walkingSeconds = counted.reduce(0) { $0 + $1.duration }
        let lastWalkingMotion = counted.last?.end
        let isWalkingNow = automaticEnd == nil && lastWalkingMotion == now

        return Evaluation(
            walkingIntervals: counted,
            walkingSeconds: walkingSeconds,
            isWalkingNow: isWalkingNow,
            lastWalkingMotion: lastWalkingMotion,
            automaticEnd: automaticEnd
        )
    }

    /// Merged on-foot stretches between `start` and `end`, built from records that each last until the next one.
    static func walkingIntervals(
        records: [MotionRecord],
        from start: Date,
        to end: Date,
        configuration: Configuration = .standard
    ) -> [DateInterval] {
        let sorted = records.sorted { $0.start < $1.start }
        var intervals: [DateInterval] = []

        for (index, record) in sorted.enumerated() {
            let recordEnd = index + 1 < sorted.count ? sorted[index + 1].start : end
            let clippedStart = max(record.start, start)
            let clippedEnd = min(recordEnd, end)
            guard clippedEnd > clippedStart else { continue }
            guard record.isOnFoot, record.confidence >= configuration.minimumConfidence else { continue }

            if let last = intervals.last, last.end >= clippedStart {
                intervals[intervals.count - 1] = DateInterval(start: last.start, end: max(last.end, clippedEnd))
            } else {
                intervals.append(DateInterval(start: clippedStart, end: clippedEnd))
            }
        }
        return intervals
    }

    private static func makeAutomaticEnd(
        detectedAt: Date,
        lastWalkingMotion: Date?,
        walkStart: Date,
        sightingTimes: [Date]
    ) -> AutomaticEnd {
        // Only Sightings taken before the Walk ended itself can set its end time.
        let lastSighting = sightingTimes.filter { $0 >= walkStart && $0 <= detectedAt }.max()
        let candidates = [walkStart, lastWalkingMotion, lastSighting].compactMap { $0 }
        return AutomaticEnd(detectedAt: detectedAt, endTime: candidates.max() ?? walkStart)
    }
}
