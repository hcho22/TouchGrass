import Foundation

/// One motion record from the phone's motion coprocessor, as Core Motion reports it.
///
/// A record starts at `start` and lasts until the next record starts.
/// The newest record lasts until the moment the records are evaluated.
/// This mirrors `CMMotionActivity`, but stays a plain value so the engine and its fixtures never need Core Motion.
nonisolated struct MotionRecord: Hashable, Sendable {
    nonisolated enum Confidence: Int, Comparable, Sendable, CaseIterable {
        case low = 0
        case medium = 1
        case high = 2

        static func < (lhs: Confidence, rhs: Confidence) -> Bool { lhs.rawValue < rhs.rawValue }
    }

    /// The kinds of motion a record can report.
    ///
    /// Core Motion may set several at once (for example stationary and automotive at a red light), or none.
    nonisolated struct Kinds: OptionSet, Hashable, Sendable {
        let rawValue: Int

        static let stationary = Kinds(rawValue: 1 << 0)
        static let walking = Kinds(rawValue: 1 << 1)
        static let running = Kinds(rawValue: 1 << 2)
        static let automotive = Kinds(rawValue: 1 << 3)
        static let cycling = Kinds(rawValue: 1 << 4)
        static let unknown = Kinds(rawValue: 1 << 5)
    }

    var start: Date
    var kinds: Kinds
    var confidence: Confidence

    init(start: Date, kinds: Kinds, confidence: Confidence) {
        self.start = start
        self.kinds = kinds
        self.confidence = confidence
    }

    /// Whether the record reports on-foot step motion.
    ///
    /// Walking and running both count, since jogging is walking motion for Touch Grass (`WALK-03`, `OQ-01`).
    var isOnFoot: Bool { !kinds.isDisjoint(with: [.walking, .running]) }
}

nonisolated extension MotionRecord.Kinds {
    /// Stable names used by fixtures and field recordings.
    static let names: [(name: String, kind: MotionRecord.Kinds)] = [
        ("stationary", .stationary),
        ("walking", .walking),
        ("running", .running),
        ("automotive", .automotive),
        ("cycling", .cycling),
        ("unknown", .unknown),
    ]

    init(names: [String]) throws {
        var kinds: MotionRecord.Kinds = []
        for name in names {
            guard let match = Self.names.first(where: { $0.name == name }) else {
                throw MotionRecordingError.unknownMotionKind(name)
            }
            kinds.insert(match.kind)
        }
        self = kinds
    }

    var names: [String] {
        Self.names.filter { contains($0.kind) }.map(\.name)
    }
}

nonisolated extension MotionRecord.Confidence {
    var name: String {
        switch self {
        case .low: "low"
        case .medium: "medium"
        case .high: "high"
        }
    }

    init(name: String) throws {
        guard let match = Self.allCases.first(where: { $0.name == name }) else {
            throw MotionRecordingError.unknownConfidence(name)
        }
        self = match
    }
}
