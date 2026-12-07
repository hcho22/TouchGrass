import Foundation

/// The fixed rules of a Walk.
///
/// The 10-minute bar is the same for every Walker and has no setting (`WALK-18`).
nonisolated enum WalkRules {
    /// Walking minutes a Walk needs to become a Completed Walk (`WALK-09`, `WALK-18`).
    static let barMinutes = 10

    /// The bar in seconds, which is what the engine and the store count in.
    static let barSeconds: TimeInterval = TimeInterval(barMinutes) * 60

    /// How long a motion Walk may go without walking motion before it ends itself (`WALK-06`, `OQ-03`).
    ///
    /// The PRD calls this tunable, so it is the engine's default rather than a hard-coded branch.
    static let idleEndSeconds: TimeInterval = 5 * 60
}
