import Foundation
import SwiftData

/// The field names of every cloud record, kept in one place so the two directions cannot drift apart.
nonisolated enum CloudField {
    /// Each record says which layout it was written in, so later versions can read older records (`DATA-04`).
    static let formatVersion = "formatVersion"
    static let currentFormatVersion = 1

    static let createdAt = "createdAt"
    // Walk
    static let startTime = "startTime"
    static let startTimeZone = "startTimeZone"
    static let startDate = "startDate"
    static let endTime = "endTime"
    static let endReason = "endReason"
    static let walkingSeconds = "walkingSeconds"
    static let isHonourWalk = "isHonourWalk"
    static let outcome = "outcome"
    static let barMetAt = "barMetAt"
    // Sighting
    static let walkID = "walkID"
    static let capturedAt = "capturedAt"
    static let lookalike = "lookalike"
    static let lookalikeEditedAt = "lookalikeEditedAt"
    // SightingPhoto and FavouriteSighting
    static let sightingID = "sightingID"
    static let photo = "photo"
    // Plant
    static let name = "name"
    static let nameEditedAt = "nameEditedAt"
    // Preferences
    static let reminderMinutes = "reminderMinutes"
    static let reminderMinutesEditedAt = "reminderMinutesEditedAt"
    static let reminderEnabled = "reminderEnabled"
    static let reminderEnabledEditedAt = "reminderEnabledEditedAt"
    static let doesNotWalkOnFoot = "doesNotWalkOnFoot"
    static let doesNotWalkOnFootEditedAt = "doesNotWalkOnFootEditedAt"
    static let onboardingDate = "onboardingDate"
    // StreakFreezeSpend
    static let coveredDate = "coveredDate"
    static let spentAt = "spentAt"
    static let withdrawnAt = "withdrawnAt"
    // FavouriteSighting
    static let date = "date"
    static let chosenAt = "chosenAt"
}

/// Turning local records into cloud records and merging cloud records into the store.
extension WalkStore {
    // MARK: Outgoing

    /// The record to send for `id`, built from the latest local value on top of the server version this device
    /// last saw, or `nil` when there is nothing local to send.
    func cloudRecord(for id: CloudRecordID, photos: SightingPhotoStore) throws -> CloudRecord? {
        var record = CloudRecord(id: id, systemFields: recordState(id)?.systemFields)
        record[CloudField.formatVersion] = .int(CloudField.currentFormatVersion)
        func set(_ key: String, _ value: CloudValue?) { if let value { record[key] = value } }

        switch id.type {
        case .walk:
            // A Walk in progress stays on this device (`SYNC-02`).
            guard let walk = try walk(id: id.id), let endTime = walk.endTime else { return nil }
            set(CloudField.createdAt, .date(walk.createdAt))
            set(CloudField.startTime, .date(walk.startTime))
            set(CloudField.startTimeZone, .string(walk.startTimeZoneIdentifier))
            set(CloudField.startDate, .string(walk.startDate))
            set(CloudField.endTime, .date(endTime))
            set(CloudField.endReason, walk.endReasonRawValue.map(CloudValue.string))
            set(CloudField.walkingSeconds, .double(walk.walkingSeconds))
            set(CloudField.isHonourWalk, .bool(walk.isHonourWalk))
            set(CloudField.outcome, walk.outcomeRawValue.map(CloudValue.string))
            set(CloudField.barMetAt, walk.barMetAt.map(CloudValue.date))
        case .sighting:
            guard let sighting = try sighting(id: id.id), try isSyncable(sighting) else { return nil }
            set(CloudField.createdAt, .date(sighting.createdAt))
            set(CloudField.walkID, .string(sighting.walkID.uuidString))
            set(CloudField.capturedAt, .date(sighting.capturedAt))
            set(CloudField.lookalike, .string(sighting.lookalike))
            set(CloudField.lookalikeEditedAt, sighting.lookalikeEditedAt.map(CloudValue.date))
        case .sightingPhoto:
            guard let sighting = try sighting(id: id.id), try isSyncable(sighting), !sighting.photoFileName.isEmpty else { return nil }
            let url = photos.url(for: sighting.photoFileName)
            guard FileManager.default.fileExists(atPath: url.path) else { return nil }
            set(CloudField.createdAt, .date(sighting.createdAt))
            set(CloudField.sightingID, .string(sighting.id.uuidString))
            record.asset = url
        case .plant:
            guard let plant = try plants().first(where: { $0.id == id.id }) else { return nil }
            set(CloudField.createdAt, .date(plant.createdAt))
            set(CloudField.name, .string(plant.name))
            set(CloudField.nameEditedAt, .date(plant.nameEditedAt))
        case .preferences:
            guard let preferences = try preferences(), preferences.id == id.id else { return nil }
            set(CloudField.createdAt, .date(preferences.createdAt))
            set(CloudField.reminderMinutes, preferences.reminderMinutes.map(CloudValue.int))
            set(CloudField.reminderMinutesEditedAt, preferences.reminderMinutesEditedAt.map(CloudValue.date))
            set(CloudField.reminderEnabled, preferences.reminderEnabled.map(CloudValue.bool))
            set(CloudField.reminderEnabledEditedAt, preferences.reminderEnabledEditedAt.map(CloudValue.date))
            set(CloudField.doesNotWalkOnFoot, .bool(preferences.doesNotWalkOnFoot))
            set(CloudField.doesNotWalkOnFootEditedAt, preferences.doesNotWalkOnFootEditedAt.map(CloudValue.date))
            set(CloudField.onboardingDate, preferences.onboardingDate.map(CloudValue.string))
        case .streakFreezeSpend:
            guard let spend = try streakFreezeSpends().first(where: { $0.id == id.id }) else { return nil }
            set(CloudField.createdAt, .date(spend.createdAt))
            set(CloudField.coveredDate, .string(spend.coveredDate))
            set(CloudField.spentAt, .date(spend.spentAt))
            set(CloudField.withdrawnAt, spend.withdrawnAt.map(CloudValue.date))
        case .favouriteSighting:
            guard let favourite = try favouriteSightings().first(where: { $0.id == id.id }) else { return nil }
            set(CloudField.createdAt, .date(favourite.createdAt))
            set(CloudField.date, .string(favourite.date))
            set(CloudField.sightingID, .string(favourite.sightingID.uuidString))
            set(CloudField.chosenAt, .date(favourite.chosenAt))
        }
        return record
    }

    /// Every local record that belongs in iCloud: ended Walks, their Sightings and photos, and the rest.
    func allSyncableRecordIDs() throws -> [CloudRecordID] {
        var ids: [CloudRecordID] = []
        for walk in try allWalks() where !walk.isInProgress {
            ids.append(CloudRecordID(.walk, walk.id))
        }
        for sighting in try allSightings() where try isSyncable(sighting) {
            ids.append(CloudRecordID(.sighting, sighting.id))
            if !sighting.photoFileName.isEmpty { ids.append(CloudRecordID(.sightingPhoto, sighting.id)) }
        }
        ids += try plants().map { CloudRecordID(.plant, $0.id) }
        ids += try preferences().map { [CloudRecordID(.preferences, $0.id)] } ?? []
        ids += try streakFreezeSpends().map { CloudRecordID(.streakFreezeSpend, $0.id) }
        ids += try favouriteSightings().map { CloudRecordID(.favouriteSighting, $0.id) }
        return ids
    }

    /// Queues every syncable record this device has never queued, such as Walks recorded before sync existed.
    func queueRecordsNeverSent() throws {
        for id in try allSyncableRecordIDs() where recordState(id) == nil {
            markForSave(id)
        }
        try commit()
    }

    /// Forgets everything known about the server and queues every local record again, after the Walker's
    /// records were removed from iCloud or the account changed. Local data is never deleted by this.
    func requeueEverything() throws {
        for state in try recordStates() {
            if state.needsDelete, let id = CloudRecordID(recordName: state.recordName) {
                // The server no longer has it, so the tombstone has done its job.
                forgetRecordState(id)
            } else {
                state.systemFields = nil
            }
        }
        for id in try allSyncableRecordIDs() {
            markForSave(id)
        }
        try commit()
    }

    // MARK: Incoming

    /// Merges records fetched from iCloud into the store and saves.
    ///
    /// Returns the records whose local value won a merge and must go back to iCloud, already queued.
    @discardableResult
    func applyFetched(_ records: [CloudRecord], photos: SightingPhotoStore) throws -> [CloudRecordID] {
        var requeued: [CloudRecordID] = []
        for record in records {
            if try apply(record, photos: photos) { requeued.append(record.id) }
        }
        try commit()
        return requeued
    }

    /// Keeps only the Plant created first, once a fetch has brought everything it had (`SYNC-05`).
    ///
    /// It waits for the end of the fetch because records arrive in batches: a batch can bring a new Plant before a later
    /// one brings the deletion of an older one, such as after the Walker deleted all data and named a new Plant
    /// (`SET-05`), and the older one must not win in between.
    func settlePlants() throws {
        try keepFirstPlant()
        try commit()
    }

    /// Applies records deleted in iCloud: a deletion wins over any local edit (`SYNC-03`, `SIGHT-12`).
    func applyDeletions(_ ids: [CloudRecordID], photos: SightingPhotoStore) throws {
        for id in ids {
            if isNewCopy(of: id) { continue }
            switch id.type {
            case .walk:
                if let walk = try walk(id: id.id), !walk.isInProgress { context.delete(walk) }
            case .sighting, .sightingPhoto:
                if let sighting = try sighting(id: id.id) {
                    removePhoto(of: sighting, photos: photos)
                    if id.type == .sighting { context.delete(sighting) }
                } else {
                    try? photos.delete(sightingID: id.id)
                }
            case .plant:
                try plants().filter { $0.id == id.id }.forEach(context.delete)
            case .preferences:
                if let preferences = try preferences(), preferences.id == id.id { context.delete(preferences) }
            case .streakFreezeSpend:
                try streakFreezeSpends().filter { $0.id == id.id }.forEach(context.delete)
            case .favouriteSighting:
                try favouriteSightings().filter { $0.id == id.id }.forEach(context.delete)
            }
            forgetRecordState(id)
        }
        try commit()
    }

    /// Whether the local record under `id` is a new one made after this device saw the server's copy deleted, which a
    /// fetched deletion of that older copy must not remove.
    ///
    /// Only records whose identifier every device derives the same way (the preferences and each date's Favourite
    /// Sighting pick) can be made again under an identifier iCloud has seen deleted, as when the Walker onboards again
    /// after deleting all data (`SET-05`). Such a record is waiting to be sent and carries no server version, since the
    /// deletion's confirmation forgot it. Any other record keeps the rule that a deletion wins (`SYNC-03`).
    private func isNewCopy(of id: CloudRecordID) -> Bool {
        guard id.type == .preferences || id.type == .favouriteSighting,
              let state = recordState(id), state.needsSave, !state.needsDelete, state.systemFields == nil else { return false }
        return (try? hasLocalRecord(id)) == true
    }

    private func removePhoto(of sighting: Sighting, photos: SightingPhotoStore) {
        if !sighting.photoFileName.isEmpty { try? photos.delete(fileName: sighting.photoFileName) }
        sighting.photoFileName = ""
    }

    /// Merges one record. Returns whether the local value won and the record was queued to go back.
    private func apply(_ record: CloudRecord, photos: SightingPhotoStore) throws -> Bool {
        let id = record.id
        let state = stateCreatingIfNeeded(id)
        // A local deletion that has not reached the server yet wins over the fetched record (`SYNC-03`).
        if state.needsDelete { return false }
        if id.type == .sightingPhoto, recordState(CloudRecordID(.sighting, id.id))?.needsDelete == true { return false }
        // Whether this device's copy came from iCloud, rather than being made here and never sent.
        let knewServerCopy = state.systemFields != nil
        state.systemFields = record.systemFields

        let fields = record.fields
        let createdAt = fields[CloudField.createdAt]?.date ?? .distantPast
        switch id.type {
        case .walk:
            // An ended Walk never changes, so the first copy is the only copy (`SYNC-02`).
            guard try walk(id: id.id) == nil, let startTime = fields[CloudField.startTime]?.date else { return false }
            let walk = Walk(
                id: id.id,
                createdAt: createdAt,
                startTime: startTime,
                startTimeZoneIdentifier: fields[CloudField.startTimeZone]?.string ?? "",
                startDate: fields[CloudField.startDate]?.string ?? ""
            )
            walk.endTime = fields[CloudField.endTime]?.date ?? startTime
            walk.endReasonRawValue = fields[CloudField.endReason]?.string
            walk.walkingSeconds = fields[CloudField.walkingSeconds]?.double ?? 0
            walk.isHonourWalk = fields[CloudField.isHonourWalk]?.bool ?? false
            walk.outcomeRawValue = fields[CloudField.outcome]?.string
            walk.barMetAt = fields[CloudField.barMetAt]?.date
            insert(walk)
            return false

        case .sighting:
            let incoming = MergeRules.Stamped(value: fields[CloudField.lookalike]?.string ?? "", editedAt: fields[CloudField.lookalikeEditedAt]?.date)
            guard let sighting = try sighting(id: id.id) else {
                guard let walkID = fields[CloudField.walkID]?.string.flatMap(UUID.init(uuidString:)),
                      let capturedAt = fields[CloudField.capturedAt]?.date else { return false }
                let sighting = Sighting(id: id.id, walkID: walkID, capturedAt: capturedAt, photoFileName: photos.existingFileName(forSighting: id.id) ?? "")
                sighting.createdAt = createdAt
                sighting.lookalike = Lookalike.normalized(incoming.value)
                sighting.lookalikeEditedAt = incoming.editedAt
                insert(sighting)
                return false
            }
            let local = MergeRules.Stamped(value: sighting.lookalike, editedAt: sighting.lookalikeEditedAt)
            let winner = MergeRules.mostRecent(local, incoming)
            sighting.lookalike = Lookalike.normalized(winner.value)
            sighting.lookalikeEditedAt = winner.editedAt
            return requeueIfLocalWon(id, local: winner, incoming: incoming)

        case .sightingPhoto:
            // A photo never changes after capture (`SYNC-03`): keep the first copy that arrives.
            if let existing = photos.existingFileName(forSighting: id.id) {
                try sighting(id: id.id)?.photoFileName = existing
                return false
            }
            guard let asset = record.asset, let data = try? Data(contentsOf: asset) else { return false }
            let fileName = try photos.save(data, id: id.id)
            try sighting(id: id.id)?.photoFileName = fileName
            return false

        case .plant:
            let incoming = MergeRules.Stamped(value: fields[CloudField.name]?.string ?? "", editedAt: fields[CloudField.nameEditedAt]?.date)
            guard let plant = try plants().first(where: { $0.id == id.id }) else {
                let plant = Plant(id: id.id, createdAt: createdAt, name: incoming.value)
                plant.nameEditedAt = incoming.editedAt ?? createdAt
                insert(plant)
                return false
            }
            let local = MergeRules.Stamped(value: plant.name, editedAt: plant.nameEditedAt)
            let winner = MergeRules.mostRecent(local, incoming)
            plant.name = winner.value
            plant.nameEditedAt = winner.editedAt ?? plant.nameEditedAt
            return requeueIfLocalWon(id, local: winner, incoming: incoming)

        case .preferences:
            let preferences = try preferences() ?? {
                let created = Preferences(id: id.id, createdAt: createdAt)
                insert(created)
                return created
            }()
            // iCloud's copy is only ever replaced by a later one when the Walker deleted all data and onboarded again
            // (`SET-05`): merges only ever move its creation time earlier. A device that missed the deletion takes the
            // new copy as it is, so nothing from before, such as the old onboarding date, comes back.
            if knewServerCopy, createdAt.timeIntervalSince(preferences.createdAt) > MergeRules.timePrecision {
                preferences.createdAt = createdAt
                preferences.reminderMinutes = fields[CloudField.reminderMinutes]?.int
                preferences.reminderMinutesEditedAt = fields[CloudField.reminderMinutesEditedAt]?.date
                preferences.reminderEnabled = fields[CloudField.reminderEnabled]?.bool
                preferences.reminderEnabledEditedAt = fields[CloudField.reminderEnabledEditedAt]?.date
                preferences.doesNotWalkOnFoot = fields[CloudField.doesNotWalkOnFoot]?.bool ?? false
                preferences.doesNotWalkOnFootEditedAt = fields[CloudField.doesNotWalkOnFootEditedAt]?.date
                preferences.onboardingDate = fields[CloudField.onboardingDate]?.string
                if state.needsSave {
                    state.needsSave = false
                    noteOutboxRemoval(.save(id))
                }
                return false
            }
            var localWon = false
            func merge<V: Equatable>(_ value: ReferenceWritableKeyPath<Preferences, V>, _ editedAt: ReferenceWritableKeyPath<Preferences, Date?>, _ incoming: MergeRules.Stamped<V>) {
                let local = MergeRules.Stamped(value: preferences[keyPath: value], editedAt: preferences[keyPath: editedAt])
                let winner = MergeRules.mostRecent(local, incoming)
                preferences[keyPath: value] = winner.value
                preferences[keyPath: editedAt] = winner.editedAt
                if !winner.isSameEdit(as: incoming) { localWon = true }
            }
            merge(\.reminderMinutes, \.reminderMinutesEditedAt, .init(value: fields[CloudField.reminderMinutes]?.int, editedAt: fields[CloudField.reminderMinutesEditedAt]?.date))
            merge(\.reminderEnabled, \.reminderEnabledEditedAt, .init(value: fields[CloudField.reminderEnabled]?.bool, editedAt: fields[CloudField.reminderEnabledEditedAt]?.date))
            merge(\.doesNotWalkOnFoot, \.doesNotWalkOnFootEditedAt, .init(value: fields[CloudField.doesNotWalkOnFoot]?.bool ?? false, editedAt: fields[CloudField.doesNotWalkOnFootEditedAt]?.date))
            let onboardingDate = MergeRules.earliest(preferences.onboardingDate, fields[CloudField.onboardingDate]?.string)
            if onboardingDate != fields[CloudField.onboardingDate]?.string { localWon = true }
            preferences.onboardingDate = onboardingDate
            preferences.createdAt = min(preferences.createdAt, createdAt)
            if localWon { markForSave(id) }
            return localWon

        case .streakFreezeSpend:
            let incomingWithdrawn = fields[CloudField.withdrawnAt]?.date
            guard let spend = try streakFreezeSpends().first(where: { $0.id == id.id }) else {
                guard let covered = fields[CloudField.coveredDate]?.string.flatMap(LocalDate.init),
                      let spentAt = fields[CloudField.spentAt]?.date else { return false }
                let spend = StreakFreezeSpend(id: id.id, coveredDate: covered, spentAt: spentAt)
                spend.createdAt = createdAt
                spend.withdrawnAt = incomingWithdrawn
                insert(spend)
                return false
            }
            spend.withdrawnAt = MergeRules.earliest(spend.withdrawnAt, incomingWithdrawn)
            guard spend.withdrawnAt != incomingWithdrawn else { return false }
            markForSave(id)
            return true

        case .favouriteSighting:
            guard let date = fields[CloudField.date]?.string.flatMap(LocalDate.init),
                  let sightingID = fields[CloudField.sightingID]?.string.flatMap(UUID.init(uuidString:)) else { return false }
            let incoming = MergeRules.Stamped(value: sightingID, editedAt: fields[CloudField.chosenAt]?.date)
            guard let favourite = try favouriteSighting(on: date) else {
                let favourite = FavouriteSighting(date: date, sightingID: sightingID, chosenAt: incoming.editedAt ?? createdAt)
                favourite.createdAt = createdAt
                insert(favourite)
                return false
            }
            let local = MergeRules.Stamped(value: favourite.sightingID, editedAt: favourite.chosenAt)
            let winner = MergeRules.mostRecent(local, incoming)
            favourite.sightingID = winner.value
            favourite.chosenAt = winner.editedAt ?? favourite.chosenAt
            return requeueIfLocalWon(id, local: winner, incoming: incoming)
        }
    }

    private func requeueIfLocalWon<V: Equatable>(_ id: CloudRecordID, local winner: MergeRules.Stamped<V>, incoming: MergeRules.Stamped<V>) -> Bool {
        guard !winner.isSameEdit(as: incoming) else { return false }
        markForSave(id)
        return true
    }

    /// Keeps only the Plant created first when a merge leaves more than one (`SYNC-05`).
    /// Nothing else is lost, since Growth is computed from Walks (`DATA-03`).
    private func keepFirstPlant() throws {
        let plants = try plants()
        guard plants.count > 1, let keep = MergeRules.plantToKeep(plants.map { ($0.id, $0.createdAt) }) else { return }
        for plant in plants where plant.id != keep {
            markForDelete(CloudRecordID(.plant, plant.id))
            context.delete(plant)
        }
    }

    // MARK: Send results

    /// Records the server's version of records iCloud accepted, and clears their outbox entry unless they
    /// changed again while being sent.
    func didSave(_ records: [CloudRecord], sentChangeCounts: [CloudRecordID: Int]) throws {
        for record in records {
            guard let state = recordState(record.id) else { continue }
            state.systemFields = record.systemFields
            guard state.needsSave else { continue }
            if sentChangeCounts[record.id] == state.changeCount {
                state.needsSave = false
                noteOutboxRemoval(.save(record.id))
            } else {
                // It changed again while being sent, and the transport dropped it with the send.
                noteOutboxAddition(.save(record.id))
            }
        }
        try commit()
    }

    /// Clears the tombstones of deletions iCloud confirmed.
    ///
    /// A record that exists here again by then, such as the preferences or the Plant made by onboarding after the Walker
    /// deleted all data (`SET-05`), goes up again: its tombstone kept it back until the old copy was gone.
    func didDelete(_ ids: [CloudRecordID]) throws {
        for id in ids where recordState(id)?.needsDelete == true {
            forgetRecordState(id)
            if try hasLocalRecord(id) { markForSave(id) }
        }
        try commit()
    }

    /// Merges the server's version after a conflict, then queues the record again if the local value still wins.
    func resolveConflict(with server: CloudRecord, photos: SightingPhotoStore) throws {
        guard let state = recordState(server.id), !state.needsDelete else { return }
        // Apply the server's version as if fetched; the merge rules decide which value stays.
        _ = try apply(server, photos: photos)
        state.systemFields = server.systemFields
        if let outgoing = try cloudRecord(for: server.id, photos: photos),
           outgoing.fields.contains(where: { key, value in key != CloudField.formatVersion && !value.matches(server.fields[key]) }) {
            markForSave(server.id)
        } else if state.needsSave {
            state.needsSave = false
            noteOutboxRemoval(.save(server.id))
        }
        try keepFirstPlant()
        try commit()
    }
}
