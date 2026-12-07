import Foundation

/// The rules that merge concurrent changes from several devices, without ever asking the Walker (`SYNC-01`).
///
/// Every rule is a pure function that gives the same answer on every device, whatever order the changes arrive
/// in, so all devices settle on the same data once they have synced.
nonisolated enum MergeRules {
    /// A value and when it last changed. A missing time counts as older than any time.
    struct Stamped<Value: Equatable>: Equatable {
        var value: Value
        var editedAt: Date?

        /// The same value changed at the same time, as far as iCloud's time precision can tell.
        func isSameEdit(as other: Stamped<Value>) -> Bool {
            value == other.value && MergeRules.isSameTime(editedAt, other.editedAt)
        }
    }

    /// iCloud keeps times to the millisecond, so times closer than this are the same moment.
    static let timePrecision: TimeInterval = 0.001

    static func isSameTime(_ lhs: Date?, _ rhs: Date?) -> Bool {
        switch (lhs, rhs) {
        case (nil, nil): true
        case (let lhs?, let rhs?): abs(lhs.timeIntervalSince(rhs)) <= timePrecision
        default: false
        }
    }

    /// The most recent of two edits of one field (`SYNC-03`, `SYNC-04`).
    ///
    /// When both carry the same time, the larger value by its text wins, so every device picks the same one.
    static func mostRecent<Value: Equatable>(_ local: Stamped<Value>, _ incoming: Stamped<Value>) -> Stamped<Value> {
        if !isSameTime(local.editedAt, incoming.editedAt) {
            return (incoming.editedAt ?? .distantPast) > (local.editedAt ?? .distantPast) ? incoming : local
        }
        if local.value == incoming.value { return local }
        return String(describing: incoming.value) > String(describing: local.value) ? incoming : local
    }

    /// The Plant to keep when a merge leaves more than one: the one created first, with its own name (`SYNC-05`).
    /// Ties go to the smaller identifier.
    static func plantToKeep(_ plants: [(id: UUID, createdAt: Date)]) -> UUID? {
        plants.min { lhs, rhs in
            lhs.createdAt != rhs.createdAt ? lhs.createdAt < rhs.createdAt : lhs.id.uuidString < rhs.id.uuidString
        }?.id
    }

    /// A value that is set once and never moves later, such as the onboarding date (`ONB-08`) or the moment an
    /// advance Streak Freeze was taken back: the earliest value any device recorded wins.
    static func earliest<Value: Comparable>(_ local: Value?, _ incoming: Value?) -> Value? {
        switch (local, incoming) {
        case (nil, let value), (let value, nil): value
        case (let local?, let incoming?): min(local, incoming)
        }
    }
}
