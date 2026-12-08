import Foundation
import SwiftData

/// Version 2 of Touch Grass's on-device store: every record type v1 needs, ready to sync through the Walker's
/// private iCloud (M2-T1).
///
/// - Every Walker record has a stable unique identifier and a creation time, and Walk records keep every field
///   `DATA-02` lists.
/// - No field holds a derived value: Walked days, the Streak, held Streak Freezes, Growth, the Growth Stage, and
///   Wilting are always computed from Walks, Streak Freeze spends, and the current date (`DATA-03`).
/// - Fields that two devices can change concurrently carry the time of their last change, so a merge can keep the
///   most recent one (`SYNC-03`, `SYNC-04`).
/// - Attributes have defaults or are optional and there are no unique constraints, so the store stays easy to
///   migrate (`DATA-04`).
///
/// `CloudRecordState` is not Walker data: it is the sync outbox and the iCloud bookkeeping for each record.
///
/// Every record belongs to one iCloud account, and the device shows and syncs only the records of the account in
/// `DeviceAccount`. Records made before the first sign-in belong to no account until that sign-in claims them.
nonisolated enum TouchGrassSchemaV2: VersionedSchema {
    static let versionIdentifier = Schema.Version(2, 0, 0)

    static var models: [any PersistentModel.Type] {
        [
            Walk.self, Sighting.self, Plant.self, Preferences.self, StreakFreezeSpend.self, FavouriteSighting.self,
            CloudRecordState.self, DeviceAccount.self,
        ]
    }

    @Model
    final class Walk {
        var id: UUID = UUID()
        /// The iCloud account this record belongs to; empty until the device first signs in (see `DeviceAccount`).
        var account: String = ""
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
        /// Walking time in seconds: a live snapshot while in progress, final once the Walk ends. An Honour Walk records
        /// no motion, so its elapsed time stands in for it (`HON-03`).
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

        /// A Walk that arrives from another device, exactly as that device stored it.
        init(id: UUID, createdAt: Date, startTime: Date, startTimeZoneIdentifier: String, startDate: String) {
            self.id = id
            self.createdAt = createdAt
            self.startTime = startTime
            self.startTimeZoneIdentifier = startTimeZoneIdentifier
            self.startDate = startDate
        }
    }

    @Model
    final class Sighting {
        var id: UUID = UUID()
        /// The iCloud account this record belongs to; empty until the device first signs in (see `DeviceAccount`).
        var account: String = ""
        var createdAt: Date = Date.distantPast
        /// The Walk this Sighting was taken during (`SIGHT-03`).
        var walkID: UUID = UUID()
        var capturedAt: Date = Date.distantPast
        /// The Walker's Lookalike; empty when there is none (`SIGHT-08`).
        var lookalike: String = ""
        /// When the Lookalike last changed on any device, so concurrent edits keep the most recent (`SYNC-03`).
        var lookalikeEditedAt: Date?
        /// The photo's file name inside the app's own Sightings folder (`JRNL-11`).
        /// Empty while a Sighting synced from another device is still waiting for its photo (`SYNC-08`).
        var photoFileName: String = ""

        init(id: UUID = UUID(), walkID: UUID, capturedAt: Date, photoFileName: String) {
            self.id = id
            self.createdAt = capturedAt
            self.walkID = walkID
            self.capturedAt = capturedAt
            self.photoFileName = photoFileName
        }
    }

    /// The Walker's companion (`PLANT-01`). Its Growth is never stored (`DATA-03`).
    @Model
    final class Plant {
        var id: UUID = UUID()
        /// The iCloud account this record belongs to; empty until the device first signs in (see `DeviceAccount`).
        var account: String = ""
        var createdAt: Date = Date.distantPast
        var name: String = ""
        /// When the name last changed, so a rename on two devices keeps the most recent (`SYNC-04`).
        var nameEditedAt: Date = Date.distantPast

        init(id: UUID = UUID(), createdAt: Date, name: String) {
            self.id = id
            self.createdAt = createdAt
            self.name = name
            self.nameEditedAt = createdAt
        }
    }

    /// The preferences that sync across the Walker's devices (`SET-06`, `OQ-37`).
    ///
    /// There is one per Walker, under a fixed identifier, so the copies two devices create are the same record.
    /// Per-device settings such as auto-save to Photos are not stored here.
    @Model
    final class Preferences {
        var id: UUID = UUID()
        /// The iCloud account this record belongs to; empty until the device first signs in (see `DeviceAccount`).
        var account: String = ""
        var createdAt: Date = Date.distantPast
        /// The daily reminder time as minutes after local midnight; `nil` until the Walker picks one (`ONB-03`).
        var reminderMinutes: Int?
        var reminderMinutesEditedAt: Date?
        /// Whether the daily reminder is on (`REM-02`); `nil` until the Walker decides.
        var reminderEnabled: Bool?
        var reminderEnabledEditedAt: Date?
        /// The "I don't walk on foot" declaration (`HON-07`, `SET-03`).
        var doesNotWalkOnFoot: Bool = false
        var doesNotWalkOnFootEditedAt: Date?
        /// The date onboarding finished on the Walker's first device, as `yyyy-MM-dd` (`ONB-08`).
        var onboardingDate: String?

        init(id: UUID, createdAt: Date) {
            self.id = id
            self.createdAt = createdAt
        }
    }

    /// One spent Streak Freeze, with the date it covers and when it was spent (`FRZ-11`).
    /// How many are held is computed, never stored (`DATA-03`).
    @Model
    final class StreakFreezeSpend {
        var id: UUID = UUID()
        /// The iCloud account this record belongs to; empty until the device first signs in (see `DeviceAccount`).
        var account: String = ""
        var createdAt: Date = Date.distantPast
        /// The covered local date, as `yyyy-MM-dd`.
        var coveredDate: String = ""
        var spentAt: Date = Date.distantPast
        /// Set when an advance spend is taken back before its date begins (`FRZ-06`).
        var withdrawnAt: Date?

        init(id: UUID = UUID(), coveredDate: LocalDate, spentAt: Date) {
            self.id = id
            self.createdAt = spentAt
            self.coveredDate = coveredDate.description
            self.spentAt = spentAt
        }
    }

    /// The Walker's own pick of a date's Favourite Sighting (`JRNL-06`).
    ///
    /// A date without one uses the default rule, which is computed, never stored. Each date has one record under
    /// an identifier derived from the date, so picks made on two devices meet and the most recent wins (`SYNC-04`).
    @Model
    final class FavouriteSighting {
        var id: UUID = UUID()
        /// The iCloud account this record belongs to; empty until the device first signs in (see `DeviceAccount`).
        var account: String = ""
        var createdAt: Date = Date.distantPast
        /// The local date, as `yyyy-MM-dd`.
        var date: String = ""
        var sightingID: UUID = UUID()
        var chosenAt: Date = Date.distantPast

        init(date: LocalDate, sightingID: UUID, chosenAt: Date) {
            self.id = StableID.favouriteSighting(on: date)
            self.createdAt = chosenAt
            self.date = date.description
            self.sightingID = sightingID
            self.chosenAt = chosenAt
        }
    }

    /// What this device knows about one record in the Walker's iCloud, and whether it still has to send it.
    ///
    /// The outbox flags are saved in the same transaction as the change they describe, so a change the app has
    /// saved always reaches iCloud eventually, even after termination (`REL-02`, `OFF-02`).
    @Model
    final class CloudRecordState {
        /// The record's name in iCloud, such as `Sighting.<uuid>` (see `CloudRecordID`).
        var recordName: String = ""
        /// The iCloud account this record belongs to; empty until the device first signs in (see `DeviceAccount`).
        var account: String = ""
        /// iCloud's own bookkeeping for the last version of the record this device saw, kept opaque.
        var systemFields: Data?
        var needsSave: Bool = false
        var needsDelete: Bool = false
        /// Counts local changes, so a send that finishes after a newer change does not clear the newer one.
        var changeCount: Int = 0

        init(recordName: String) {
            self.recordName = recordName
        }
    }

    /// The iCloud account whose records this device shows and syncs; there is at most one.
    ///
    /// Empty until the first sign-in. When the Walker switches to another account, the previous account's records
    /// stay on the device, hidden and never uploaded, until that account signs in again.
    @Model
    final class DeviceAccount {
        var account: String = ""

        init(account: String) {
            self.account = account
        }
    }
}

/// Identifiers that every device derives the same way, for records that must be one record across devices.
nonisolated enum StableID {
    /// The one Preferences record (`SYNC-04`).
    static let preferences = UUID(uuidString: "7A5E0000-0000-4000-8000-000000000001")!

    /// The Favourite Sighting pick for a date.
    static func favouriteSighting(on date: LocalDate) -> UUID {
        // A fixed prefix and the date's digits, so it is readable and needs no hashing.
        let digits = String(format: "%04d%02d%02d", date.year, date.month, date.day)
        return UUID(uuidString: "7A5E0001-0000-4000-8000-0000\(digits)")!
    }
}
