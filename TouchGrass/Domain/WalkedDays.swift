import Foundation

/// The smallest Walked-day rule M1 needs: a date is a Walked day when a Completed Walk started on it (`DAY-01`).
///
/// Walking minutes never add up across Walks (`WALK-12`), so only each Walk's own outcome matters.
/// M3 replaces this with the full Walked-day engine (time zones, Walks in progress at midnight, missed dates).
nonisolated enum WalkedDays {
    nonisolated struct Entry: Sendable {
        var startDate: LocalDate
        var outcome: WalkOutcome?
    }

    static func walkedDays(in walks: [Entry]) -> Set<LocalDate> {
        Set(walks.filter { $0.outcome == .completed }.map(\.startDate))
    }
}
