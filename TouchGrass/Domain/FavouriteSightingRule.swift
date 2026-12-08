import Foundation

/// Which Sighting represents a Walked day in the Journal (`JRNL-06`, `JRNL-07`, `OQ-17`).
///
/// The choice is computed every time from the date's Sightings and the Walker's own pick, never stored as a
/// result, so it stays right after a deletion or a merge from another device (`SYNC-04`, `SYNC-07`).
nonisolated enum FavouriteSightingRule {
    nonisolated struct Candidate: Equatable, Sendable {
        var id: UUID
        var capturedAt: Date
        /// The Sighting was taken during a Completed Walk.
        var isFromCompletedWalk: Bool
    }

    /// The Favourite Sighting among a Walked day's Sightings, or `nil` when it has none left.
    ///
    /// - The Walker's pick wins while that Sighting still belongs to the date; it may come from any Walk of the
    ///   date, including an Unfinished Walk (`OQ-17`).
    /// - Otherwise the default: the earliest Sighting from the date's Completed Walks (`JRNL-06`).
    /// - When those are all deleted, the earliest of the date's remaining Sightings, so a Walked day with any
    ///   Sightings always has exactly one Favourite Sighting (`JRNL-06`, `JRNL-07`).
    static func favourite(among candidates: [Candidate], picked: UUID?) -> UUID? {
        if let picked, candidates.contains(where: { $0.id == picked }) { return picked }
        let fromCompleted = candidates.filter(\.isFromCompletedWalk)
        return earliest(fromCompleted.isEmpty ? candidates : fromCompleted)?.id
    }

    /// The default Favourite Sighting, ignoring any pick (`JRNL-06`).
    static func defaultFavourite(among candidates: [Candidate]) -> UUID? {
        favourite(among: candidates, picked: nil)
    }

    /// Earliest capture first; two Sightings captured at the same moment are ordered by identifier, so every
    /// device picks the same one.
    private static func earliest(_ candidates: [Candidate]) -> Candidate? {
        candidates.min { lhs, rhs in
            lhs.capturedAt != rhs.capturedAt ? lhs.capturedAt < rhs.capturedAt : lhs.id.uuidString < rhs.id.uuidString
        }
    }
}
