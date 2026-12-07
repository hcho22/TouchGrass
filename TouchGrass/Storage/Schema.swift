import Foundation
import SwiftData

/// Version 1 of Touch Grass's on-device store, as M1 shipped it.
///
/// It is frozen: stores written by M1 open through `TouchGrassMigrationPlan`, which migrates them to the current
/// version (`DATA-04`). Never change these models; add a new version instead.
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
        [TouchGrassSchemaV1.self, TouchGrassSchemaV2.self]
    }

    static var stages: [MigrationStage] {
        // V2 only adds record types, and fields that are optional or have defaults, so every M1 Walk and Sighting carries over unchanged.
        [.lightweight(fromVersion: TouchGrassSchemaV1.self, toVersion: TouchGrassSchemaV2.self)]
    }
}

/// The schema the app runs on. Change it only by adding a version and a migration stage (`DATA-04`).
typealias CurrentSchema = TouchGrassSchemaV2
typealias Walk = TouchGrassSchemaV2.Walk
typealias Sighting = TouchGrassSchemaV2.Sighting
typealias Plant = TouchGrassSchemaV2.Plant
typealias Preferences = TouchGrassSchemaV2.Preferences
typealias StreakFreezeSpend = TouchGrassSchemaV2.StreakFreezeSpend
typealias FavouriteSighting = TouchGrassSchemaV2.FavouriteSighting
typealias CloudRecordState = TouchGrassSchemaV2.CloudRecordState
typealias DeviceAccount = TouchGrassSchemaV2.DeviceAccount

/// A record that belongs to one iCloud account (see `DeviceAccount`).
protocol AccountOwned: PersistentModel {
    var account: String { get set }
}

extension Walk: AccountOwned {}
extension Sighting: AccountOwned {}
extension Plant: AccountOwned {}
extension Preferences: AccountOwned {}
extension StreakFreezeSpend: AccountOwned {}
extension FavouriteSighting: AccountOwned {}
extension CloudRecordState: AccountOwned {}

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
