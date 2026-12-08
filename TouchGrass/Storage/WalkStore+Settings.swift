import Foundation
import SwiftData

/// The Walker's synced settings, onboarding, and deleting all data (M5).
///
/// The reminder time and switch, the Plant's name, and the "I don't walk on foot" declaration live in records that
/// sync and merge field by field, most recent change winning (`SET-06`, `SYNC-04`). Auto-save to Photos is per device
/// and is not here (`OQ-37`).
extension WalkStore {
    // MARK: Settings

    /// The daily reminder: the picked time, preset to 8:00 until the Walker picks one, and whether it is on (`REM-02`).
    func reminderSettings() throws -> ReminderSettings {
        let preferences = try preferences()
        return ReminderSettings(
            minutes: preferences?.reminderMinutes.map(ReminderRules.clampedMinutes) ?? ReminderRules.defaultMinutes,
            isEnabled: preferences?.reminderEnabled ?? false
        )
    }

    func setReminderMinutes(_ minutes: Int, at instant: Date) throws {
        let minutes = ReminderRules.clampedMinutes(minutes)
        guard try preferences()?.reminderMinutes != minutes else { return }
        try updatePreferences(at: instant) {
            $0.reminderMinutes = minutes
            $0.reminderMinutesEditedAt = instant
        }
    }

    func setReminderEnabled(_ isEnabled: Bool, at instant: Date) throws {
        guard try preferences()?.reminderEnabled != isEnabled else { return }
        try updatePreferences(at: instant) {
            $0.reminderEnabled = isEnabled
            $0.reminderEnabledEditedAt = instant
        }
    }

    /// The "I don't walk on foot" declaration, off by default (`SET-03`).
    func doesNotWalkOnFoot() throws -> Bool {
        try preferences()?.doesNotWalkOnFoot ?? false
    }

    /// Turns the declaration on or off. It applies from the next Walk, since each Walk records whether it is an Honour
    /// Walk when it starts and never changes it (`HON-07`).
    func setDoesNotWalkOnFoot(_ isOn: Bool, at instant: Date) throws {
        guard try doesNotWalkOnFoot() != isOn || preferences() == nil else { return }
        try updatePreferences(at: instant) {
            $0.doesNotWalkOnFoot = isOn
            $0.doesNotWalkOnFootEditedAt = instant
        }
    }

    /// Names the Plant, or renames it (`PLANT-01`). The name must be valid under `PlantName`.
    @discardableResult
    func namePlant(_ name: String, at instant: Date) throws -> Plant {
        guard let name = PlantName.normalized(name) else { throw WalkStoreError.invalidPlantName }
        if let plant = try plants().first {
            if plant.name != name { try renamePlant(plant, to: name, at: instant) }
            return plant
        }
        return try createPlant(named: name, at: instant)
    }

    // MARK: Onboarding

    /// Saves what onboarding asked for, in one save (`ONB-02`, `ONB-03`, `ONB-08`).
    ///
    /// - Parameters:
    ///   - plantName: The name the Walker gave a new Plant, or `nil` when a Plant came back from iCloud (`ONB-06`).
    ///     A Plant that arrived from iCloud while the Walker was naming theirs is kept instead, as the first one created
    ///     is after any merge (`SYNC-05`).
    ///   - reminderMinutes: The reminder time the Walker picked. The reminder is switched on unless another of the
    ///     Walker's devices already set the switch, whose choice stays (`ONB-06`, `SET-06`).
    ///   - date: The date onboarding finished. The earliest date any of the Walker's devices recorded stays, so it is
    ///     the date onboarding finished on their first device.
    func completeOnboarding(plantName: String?, reminderMinutes: Int, date: LocalDate, at instant: Date) throws {
        if let plantName, try plants().isEmpty {
            guard let name = PlantName.normalized(plantName) else { throw WalkStoreError.invalidPlantName }
            let plant = Plant(createdAt: instant, name: name)
            insert(plant)
            markForSave(CloudRecordID(.plant, plant.id))
        }
        let minutes = ReminderRules.clampedMinutes(reminderMinutes)
        let preferences = try preferences() ?? {
            let created = Preferences(id: StableID.preferences, createdAt: instant)
            insert(created)
            return created
        }()
        if preferences.reminderMinutes != minutes {
            preferences.reminderMinutes = minutes
            preferences.reminderMinutesEditedAt = instant
        }
        if preferences.reminderEnabled == nil {
            preferences.reminderEnabled = true
            preferences.reminderEnabledEditedAt = instant
        }
        preferences.onboardingDate = MergeRules.earliest(preferences.onboardingDate, date.description)
        markForSave(CloudRecordID(.preferences, preferences.id))
        try commit()
    }

    // MARK: Delete all data

    /// Removes every Walk, Sighting, Streak Freeze spend, Favourite Sighting pick, the Plant, and the preferences of the
    /// signed-in account from this device, and queues their deletion from the Walker's iCloud (`SET-05`, `OQ-28`).
    ///
    /// Each record the Walker's iCloud may hold leaves a tombstone in the outbox, which sends the deletion and keeps a
    /// fetch from bringing the record back meanwhile (ADR 0007). The tombstones belong to the account the records
    /// belonged to, so a switch of iCloud account before they are sent keeps them waiting for that account, like every
    /// other change (ADR 0005). Records of other accounts that are hidden on this device are not this Walker's to delete
    /// and stay as they are.
    ///
    /// - Returns: The photo files to remove once the deletion is saved.
    @discardableResult
    func deleteAllData() throws -> [String] {
        // Nothing reaches iCloud before the first account is identified, so a device that never signed in has nothing there.
        let reachedICloud = !account.isEmpty
        for state in try recordStates() {
            guard reachedICloud, let id = CloudRecordID(recordName: state.recordName) else {
                if let id = CloudRecordID(recordName: state.recordName) { forgetRecordState(id) } else { context.delete(state) }
                continue
            }
            markForDelete(id)
        }
        var photoFiles: [String] = []
        for sighting in try allSightings() {
            if !sighting.photoFileName.isEmpty { photoFiles.append(sighting.photoFileName) }
            context.delete(sighting)
        }
        for walk in try allWalks() { context.delete(walk) }
        for plant in try plants() { context.delete(plant) }
        if let preferences = try preferences() { context.delete(preferences) }
        for spend in try streakFreezeSpends() { context.delete(spend) }
        for favourite in try favouriteSightings() { context.delete(favourite) }
        try commit()
        return photoFiles
    }

    /// Whether this device holds a local record for `id`, for example one created again after its earlier copy was
    /// deleted from iCloud.
    func hasLocalRecord(_ id: CloudRecordID) throws -> Bool {
        switch id.type {
        case .walk: try walk(id: id.id).map { !$0.isInProgress } ?? false
        case .sighting: try sighting(id: id.id) != nil
        case .sightingPhoto: try sighting(id: id.id).map { !$0.photoFileName.isEmpty } ?? false
        case .plant: try plants().contains { $0.id == id.id }
        case .preferences: try preferences()?.id == id.id
        case .streakFreezeSpend: try streakFreezeSpends().contains { $0.id == id.id }
        case .favouriteSighting: try favouriteSightings().contains { $0.id == id.id }
        }
    }
}
