import Foundation
import SwiftData

/// Version 1 of Touch Grass's on-device store.
///
/// Every record has a stable unique identifier and a creation time (`DATA-02`), and Walk records keep every
/// field `DATA-02` lists, so M2 can sync them through the Walker's private iCloud without reshaping them.
/// To keep that door open the models follow CloudKit's rules: every attribute has a default or is optional,
/// there are no unique constraints, and Sightings point at their Walk by identifier rather than a relationship.
/// Derived values such as Walked days are never stored here (`DATA-03`).
/// Any later change adds a new `VersionedSchema` and a migration stage that keeps all data (`DATA-04`).
nonisolated enum TouchGrassSchemaV1: VersionedSchema {
    static let versionIdentifier = Schema.Version(1, 0, 0)

    static var models: [any PersistentModel.Type] {
        [Walk.self, Sighting.self]
    }

    @Model
    final class Walk {
        var id: UUID = UUID()
        var createdAt: Date = Date.distantPast
        /// The instant the Walker tapped Start (`WALK-01`).
        var startTime: Date = Date.distantPast
        /// The phone's time zone at the moment the Walk started.
        var startTimeZoneIdentifier: String = ""
        /// The local date the Walk started on, as `yyyy-MM-dd`, stored once and never recomputed (`DAY-02`).
        var startDate: String = ""
        /// `nil` while the Walk is in progress.
        var endTime: Date?
        var endReasonRawValue: String?
        /// Walking time in seconds: a live snapshot while in progress, final once the Walk ends.
        var walkingSeconds: Double = 0
        var isHonourWalk: Bool = false
        /// `nil` while in progress; settled once when the Walk ends and never changed (`WALK-09`).
        var outcomeRawValue: String?
        /// The moment the Walk first met both conditions of `WALK-09`; from then on it is a Completed Walk
        /// however it ends.
        var barMetAt: Date?

        init(id: UUID = UUID(), startTime: Date, timeZone: TimeZone, isHonourWalk: Bool = false) {
            self.id = id
            self.createdAt = startTime
            self.startTime = startTime
            self.startTimeZoneIdentifier = timeZone.identifier
            self.startDate = LocalDate(startTime, in: timeZone).description
            self.isHonourWalk = isHonourWalk
        }
    }

    @Model
    final class Sighting {
        var id: UUID = UUID()
        var createdAt: Date = Date.distantPast
        /// The Walk this Sighting was taken during (`SIGHT-03`).
        var walkID: UUID = UUID()
        var capturedAt: Date = Date.distantPast
        /// The Walker's Lookalike; empty when there is none (`SIGHT-08`). Edited from M3.
        var lookalike: String = ""
        /// The photo's file name inside the app's own Sightings folder (`JRNL-11`).
        var photoFileName: String = ""

        init(id: UUID = UUID(), walkID: UUID, capturedAt: Date, photoFileName: String) {
            self.id = id
            self.createdAt = capturedAt
            self.walkID = walkID
            self.capturedAt = capturedAt
            self.photoFileName = photoFileName
        }
    }
}

nonisolated enum TouchGrassMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] {
        [TouchGrassSchemaV1.self]
    }

    static var stages: [MigrationStage] {
        []
    }
}

typealias Walk = TouchGrassSchemaV1.Walk
typealias Sighting = TouchGrassSchemaV1.Sighting

extension Walk {
    var isInProgress: Bool { endTime == nil }

    var outcome: WalkOutcome? {
        outcomeRawValue.flatMap(WalkOutcome.init(rawValue:))
    }

    var endReason: WalkEndReason? {
        endReasonRawValue.flatMap(WalkEndReason.init(rawValue:))
    }

    var localStartDate: LocalDate? { LocalDate(startDate) }
}
