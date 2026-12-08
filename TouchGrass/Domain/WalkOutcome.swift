import Foundation

/// How a Walk turned out, settled once when it ends (`WALK-09`).
nonisolated enum WalkOutcome: String, Codable, Sendable {
    case completed
    case unfinished
}

/// Why a Walk ended (`DATA-02`).
nonisolated enum WalkEndReason: String, Codable, Sendable {
    /// The Walker tapped Finish (`WALK-08`).
    case finished
    /// The Walk ended itself after about 5 minutes without walking motion (`WALK-06`).
    case noWalkingMotion
    /// An Honour Walk ended itself 2 hours after it started (`HON-04`, `OQ-07`).
    case timeLimit
}

/// A Walk's progress towards the day's bar, as the Walk screen and the Finish confirmation see it.
nonisolated struct WalkProgress: Equatable, Sendable {
    var walkingSeconds: TimeInterval
    var sightingCount: Int

    /// Whole walking minutes, rounded down, so the display never claims a minute that has not been walked.
    var walkingMinutes: Int { Int((walkingSeconds / 60).rounded(.down)) }

    var hasEnoughWalking: Bool { walkingSeconds >= WalkRules.barSeconds }
    var hasSighting: Bool { sightingCount > 0 }

    /// Both conditions of `WALK-09` are met right now.
    var meetsBar: Bool { hasEnoughWalking && hasSighting }

    /// What is still missing for a Completed Walk (`WALK-08`).
    var missing: Missing? {
        let minutes = hasEnoughWalking ? 0 : max(1, WalkRules.barMinutes - walkingMinutes)
        switch (minutes > 0, hasSighting) {
        case (false, true): return nil
        case (true, true): return .walkingMinutes(minutes)
        case (false, false): return .sighting
        case (true, false): return .walkingMinutesAndSighting(minutes)
        }
    }

    nonisolated enum Missing: Equatable, Sendable {
        case walkingMinutes(Int)
        case sighting
        case walkingMinutesAndSighting(Int)
    }
}

/// The finish screen's view of an ended Walk (section 7.7).
nonisolated enum WalkResult: Equatable, Sendable {
    case completed
    /// Ended before 10 walking minutes (`WALK-10`).
    case unfinishedShortOfWalking
    /// Ended with 10 or more walking minutes but no Sighting (`WALK-11`, `OQ-04`).
    case unfinishedWithoutSighting

    var outcome: WalkOutcome {
        self == .completed ? .completed : .unfinished
    }

    /// Classifies a Walk as it ends.
    ///
    /// - Parameter barMetEarlier: The Walk met both conditions at some point before it ended.
    ///   Such a Walk stays a Completed Walk however it later ends (`WALK-09`).
    static func classify(walkingSeconds: TimeInterval, sightingCount: Int, barMetEarlier: Bool) -> WalkResult {
        if barMetEarlier { return .completed }
        let progress = WalkProgress(walkingSeconds: walkingSeconds, sightingCount: sightingCount)
        if progress.meetsBar { return .completed }
        return progress.hasEnoughWalking ? .unfinishedWithoutSighting : .unfinishedShortOfWalking
    }

    /// Rebuilds the finish screen's view from a stored outcome, which never changes after the Walk ends.
    static func from(outcome: WalkOutcome, walkingSeconds: TimeInterval) -> WalkResult {
        switch outcome {
        case .completed: .completed
        case .unfinished: walkingSeconds >= WalkRules.barSeconds ? .unfinishedWithoutSighting : .unfinishedShortOfWalking
        }
    }
}
