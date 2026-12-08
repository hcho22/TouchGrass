import Foundation

/// The Walked-day engine: which local dates are Walked days, which are still open, and which were missed,
/// computed from Walk records, the current time, and the time zones the phone has been in (section 6.4).
///
/// It is pure and stores nothing: every value is recomputed from the records whenever they change, including
/// after a merge from another device (`DATA-03`, `SYNC-07`). The current time comes from the phone's clock
/// through `AppClock`, as it is, with no check for a changed clock (`DAY-09`, `OQ-30`).
nonisolated enum WalkedDays {
    /// What the engine needs to know about one Walk.
    nonisolated struct Entry: Sendable, Equatable {
        /// The local date the Walk started on, stored with it and never recomputed (`DAY-02`).
        var startDate: LocalDate
        /// `nil` while the Walk is in progress; settled once when it ends (`WALK-09`).
        var outcome: WalkOutcome?

        var isInProgress: Bool { outcome == nil }
    }

    /// How one date stands.
    nonisolated enum Status: Equatable, Sendable {
        /// At least one Completed Walk started on it (`DAY-01`).
        case walked
        /// A Walk that started on it is still in progress, so it cannot be judged yet (`DAY-07`).
        case walkInProgress
        /// The current date, or a later one, not yet a Walked day (`STRK-02`).
        case open
        /// It ended without being a Walked day, after the first Walked day (`DAY-06`).
        case missed
        /// A time-zone change jumped over it, so the phone never showed it; it is never missed (`DAY-08`).
        case jumpedOver
        /// It ended before the Walker's first Walked day, so it is not missed either (`DAY-06`).
        case beforeFirstWalkedDay
    }

    nonisolated struct Evaluation: Equatable, Sendable {
        /// The current date in the phone's current time zone (`DAY-05`).
        var today: LocalDate
        var walkedDays: Set<LocalDate>
        /// Dates with a Walk in progress that started on them.
        var datesWithWalkInProgress: Set<LocalDate>
        /// Missed dates, oldest first.
        var missedDates: [LocalDate]
        var jumpedOverDates: Set<LocalDate>

        var firstWalkedDay: LocalDate? { walkedDays.min() }
        var mostRecentWalkedDay: LocalDate? { walkedDays.max() }
        var isTodayWalked: Bool { walkedDays.contains(today) }

        func status(of date: LocalDate) -> Status {
            if walkedDays.contains(date) { return .walked }
            if datesWithWalkInProgress.contains(date) { return .walkInProgress }
            if date >= today { return .open }
            if jumpedOverDates.contains(date) { return .jumpedOver }
            if missedDates.contains(date) { return .missed }
            return .beforeFirstWalkedDay
        }
    }

    /// The dates on which at least one Completed Walk started (`DAY-01`).
    ///
    /// Several Completed Walks on one date make one Walked day, and walking minutes never add up across Walks:
    /// only each Walk's own outcome counts (`DAY-04`, `WALK-12`, `WALK-13`).
    static func walkedDays(in walks: [Entry]) -> Set<LocalDate> {
        Set(walks.filter { $0.outcome == .completed }.map(\.startDate))
    }

    /// Evaluates every date at `now`.
    ///
    /// - Parameters:
    ///   - timeZones: The time zones the phone has been in; the current one is `currentTimeZone`, which also decides
    ///     the current date and when each date ends (`DAY-05`).
    static func evaluate(
        _ walks: [Entry],
        now: Date,
        currentTimeZone: TimeZone,
        timeZones: TimeZoneTimeline = TimeZoneTimeline()
    ) -> Evaluation {
        let today = LocalDate(now, in: currentTimeZone)
        let walked = walkedDays(in: walks)
        let inProgress = Set(walks.filter(\.isInProgress).map(\.startDate))

        var missed: [LocalDate] = []
        var jumped = Set<LocalDate>()
        if let first = walked.min(), first.next < today {
            let candidates = first.next.through(today.previous)
            // Margin of two days on each side covers every time zone's offset from UTC.
            let start = first.representativeInstant(in: .gmt).addingTimeInterval(-2 * 86_400)
            let shown = timeZones.shownDates(from: start, to: now, current: currentTimeZone)
            for date in candidates where !walked.contains(date) {
                if !shown.contains(date) {
                    jumped.insert(date)
                } else if !inProgress.contains(date) {
                    missed.append(date)
                }
            }
        }
        return Evaluation(today: today, walkedDays: walked, datesWithWalkInProgress: inProgress, missedDates: missed, jumpedOverDates: jumped)
    }
}
