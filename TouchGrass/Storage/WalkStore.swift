import Foundation
import Observation
import SwiftData

enum WalkStoreError: Error, Equatable {
    /// At most one Walk can be in progress on a device (`WALK-02`).
    case walkAlreadyInProgress
    case walkAlreadyEnded
}

/// Reads and writes the Walker's records in the on-device store.
///
/// Every change is saved before the method returns, so whatever the app shows as saved survives termination
/// and a phone restart (`REL-02`).
/// A change that must reach the Walker's other devices is marked in the sync outbox in the same save, so it is
/// never lost between the store and iCloud (`OFF-02`).
@Observable
final class WalkStore {
    @ObservationIgnored let container: ModelContainer
    @ObservationIgnored let context: ModelContext

    /// Goes up with every saved change, from this device or from sync, so screens know to read again.
    private(set) var revision = 0

    /// Told about outbox changes after they are saved, so the sync transport can send them.
    @ObservationIgnored var outboxObserver: ((_ added: [PendingChange], _ removed: [PendingChange]) -> Void)?
    @ObservationIgnored private var outboxAdded: [PendingChange] = []
    @ObservationIgnored private var outboxRemoved: [PendingChange] = []

    init(container: ModelContainer) {
        self.container = container
        self.context = ModelContext(container)
        self.context.autosaveEnabled = false
    }

    /// Opens the store file at `url`, creating it when needed and migrating it from any earlier version.
    static func open(at url: URL) throws -> WalkStore {
        let schema = Schema(versionedSchema: CurrentSchema.self)
        // Never let SwiftData mirror to CloudKit by itself: sync goes through `SyncCoordinator` only.
        let configuration = ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)
        let container = try ModelContainer(for: schema, migrationPlan: TouchGrassMigrationPlan.self, configurations: configuration)
        return WalkStore(container: container)
    }

    /// An in-memory store for tests and previews.
    static func inMemory() throws -> WalkStore {
        let schema = Schema(versionedSchema: CurrentSchema.self)
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        let container = try ModelContainer(for: schema, migrationPlan: TouchGrassMigrationPlan.self, configurations: configuration)
        return WalkStore(container: container)
    }

    static var defaultURL: URL {
        URL.applicationSupportDirectory.appending(path: "TouchGrass.store")
    }

    /// Saves the pending changes, then tells observers.
    func commit() throws {
        do {
            try context.save()
        } catch {
            context.rollback()
            outboxAdded = []
            outboxRemoved = []
            throw error
        }
        revision += 1
        let added = outboxAdded, removed = outboxRemoved
        outboxAdded = []
        outboxRemoved = []
        if !added.isEmpty || !removed.isEmpty { outboxObserver?(added, removed) }
    }

    /// Whether the store holds any Walker data at all.
    func isEmpty() throws -> Bool {
        try context.fetchCount(FetchDescriptor<Walk>()) == 0
            && context.fetchCount(FetchDescriptor<Sighting>()) == 0
            && context.fetchCount(FetchDescriptor<Plant>()) == 0
            && context.fetchCount(FetchDescriptor<Preferences>()) == 0
            && context.fetchCount(FetchDescriptor<StreakFreezeSpend>()) == 0
            && context.fetchCount(FetchDescriptor<FavouriteSighting>()) == 0
    }

    // MARK: Walks

    func inProgressWalk() throws -> Walk? {
        var descriptor = FetchDescriptor<Walk>(
            predicate: #Predicate { $0.endTime == nil },
            sortBy: [SortDescriptor(\.startTime, order: .reverse)]
        )
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    func walk(id: UUID) throws -> Walk? {
        var descriptor = FetchDescriptor<Walk>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    func allWalks() throws -> [Walk] {
        try context.fetch(FetchDescriptor<Walk>(sortBy: [SortDescriptor(\.startTime, order: .reverse)]))
    }

    /// Starts a Walk at `startTime`, refusing when another Walk is still in progress (`WALK-02`).
    ///
    /// A Walk in progress stays on this device; it syncs once it ends (`SYNC-02`).
    func startWalk(at startTime: Date, timeZone: TimeZone) throws -> Walk {
        guard try inProgressWalk() == nil else { throw WalkStoreError.walkAlreadyInProgress }
        let walk = Walk(startTime: startTime, timeZone: timeZone)
        context.insert(walk)
        try commit()
        return walk
    }

    /// Records the moment the Walk first met both conditions of `WALK-09`.
    func markBarMet(_ walk: Walk, at instant: Date) throws {
        guard walk.barMetAt == nil else { return }
        walk.barMetAt = instant
        try commit()
    }

    /// Saves the live walking-time snapshot of a Walk in progress.
    func saveWalkingSnapshot(_ walk: Walk, walkingSeconds: TimeInterval) throws {
        guard walk.isInProgress, walk.walkingSeconds != walkingSeconds else { return }
        walk.walkingSeconds = walkingSeconds
        try commit()
    }

    /// Ends a Walk and settles its outcome once (`WALK-09`), then queues it and its Sightings for iCloud.
    /// An ended Walk is never edited again, so it never conflicts (`SYNC-02`).
    func end(_ walk: Walk, at endTime: Date, reason: WalkEndReason, walkingSeconds: TimeInterval, outcome: WalkOutcome) throws {
        guard walk.isInProgress else { throw WalkStoreError.walkAlreadyEnded }
        walk.endTime = endTime
        walk.endReasonRawValue = reason.rawValue
        walk.walkingSeconds = walkingSeconds
        walk.outcomeRawValue = outcome.rawValue
        markForSave(CloudRecordID(.walk, walk.id))
        for sighting in try sightings(forWalk: walk.id) {
            markSightingForSave(sighting, withPhoto: true)
        }
        try commit()
    }

    // MARK: Sightings

    func sightings(forWalk walkID: UUID) throws -> [Sighting] {
        try context.fetch(FetchDescriptor<Sighting>(
            predicate: #Predicate { $0.walkID == walkID },
            sortBy: [SortDescriptor(\.capturedAt)]
        ))
    }

    func sightingCount(forWalk walkID: UUID) throws -> Int {
        try context.fetchCount(FetchDescriptor<Sighting>(predicate: #Predicate { $0.walkID == walkID }))
    }

    /// Every Sighting, newest first (`JRNL-04`).
    func allSightings() throws -> [Sighting] {
        try context.fetch(FetchDescriptor<Sighting>(sortBy: [
            SortDescriptor(\.capturedAt, order: .reverse),
            SortDescriptor(\.createdAt, order: .reverse),
        ]))
    }

    func sighting(id: UUID) throws -> Sighting? {
        var descriptor = FetchDescriptor<Sighting>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    func addSighting(id: UUID, toWalk walk: Walk, capturedAt: Date, photoFileName: String) throws -> Sighting {
        guard walk.isInProgress else { throw WalkStoreError.walkAlreadyEnded }
        let sighting = Sighting(id: id, walkID: walk.id, capturedAt: capturedAt, photoFileName: photoFileName)
        context.insert(sighting)
        try commit()
        return sighting
    }

    /// Deletes a Sighting here and, once synced, on every device (`SIGHT-11`, `SIGHT-12`).
    /// The caller removes the photo file.
    func delete(_ sighting: Sighting) throws {
        // A Sighting of the Walk in progress has never left this device, so there is nothing to delete elsewhere.
        for id in [CloudRecordID(.sighting, sighting.id), CloudRecordID(.sightingPhoto, sighting.id)] where recordState(id) != nil {
            markForDelete(id)
        }
        context.delete(sighting)
        try commit()
    }

    /// Sets a Sighting's Lookalike, at any time (`SIGHT-07`), trimmed and capped (`SIGHT-08`).
    /// Returns the Lookalike as stored.
    @discardableResult
    func setLookalike(_ text: String, of sighting: Sighting, at instant: Date) throws -> String {
        let lookalike = Lookalike.normalized(text)
        guard lookalike != sighting.lookalike else { return lookalike }
        sighting.lookalike = lookalike
        sighting.lookalikeEditedAt = instant
        if try isSyncable(sighting) {
            markSightingForSave(sighting, withPhoto: false)
        }
        try commit()
        return lookalike
    }

    /// A Sighting syncs once its Walk has ended; until then it stays on this device with its Walk (`SYNC-02`).
    /// A Sighting whose Walk is not on this device came from another device, so it has synced already.
    func isSyncable(_ sighting: Sighting) throws -> Bool {
        guard let walk = try walk(id: sighting.walkID) else { return true }
        return !walk.isInProgress
    }

    private func markSightingForSave(_ sighting: Sighting, withPhoto: Bool) {
        markForSave(CloudRecordID(.sighting, sighting.id))
        // The photo record is written once and never again (`SYNC-03`).
        if withPhoto, !sighting.photoFileName.isEmpty, recordState(CloudRecordID(.sightingPhoto, sighting.id))?.systemFields == nil {
            markForSave(CloudRecordID(.sightingPhoto, sighting.id))
        }
    }

    /// The local dates on which a Completed Walk started (`DAY-01`, `WALK-12`).
    ///
    /// Always computed from the Walk records, so a merge from another device is reflected at once (`SYNC-07`).
    func walkedDays() throws -> Set<LocalDate> {
        let entries = try allWalks().compactMap { walk -> WalkedDays.Entry? in
            guard let date = walk.localStartDate else { return nil }
            return WalkedDays.Entry(startDate: date, outcome: walk.outcome)
        }
        return WalkedDays.walkedDays(in: entries)
    }

    // MARK: Plant, preferences, Streak Freezes, Favourite Sightings
    //
    // M2 stores and syncs these; the screens that change them arrive in later milestones.

    func plants() throws -> [Plant] {
        try context.fetch(FetchDescriptor<Plant>(sortBy: [SortDescriptor(\.createdAt)]))
    }

    @discardableResult
    func createPlant(named name: String, at instant: Date) throws -> Plant {
        let plant = Plant(createdAt: instant, name: name)
        context.insert(plant)
        markForSave(CloudRecordID(.plant, plant.id))
        try commit()
        return plant
    }

    func renamePlant(_ plant: Plant, to name: String, at instant: Date) throws {
        plant.name = name
        plant.nameEditedAt = instant
        markForSave(CloudRecordID(.plant, plant.id))
        try commit()
    }

    func preferences() throws -> Preferences? {
        let id = StableID.preferences
        var descriptor = FetchDescriptor<Preferences>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    /// Changes the synced preferences, creating the record on first use.
    func updatePreferences(at instant: Date, _ change: (Preferences) -> Void) throws {
        let preferences = try preferences() ?? {
            let created = Preferences(id: StableID.preferences, createdAt: instant)
            context.insert(created)
            return created
        }()
        change(preferences)
        markForSave(CloudRecordID(.preferences, preferences.id))
        try commit()
    }

    func streakFreezeSpends() throws -> [StreakFreezeSpend] {
        try context.fetch(FetchDescriptor<StreakFreezeSpend>(sortBy: [SortDescriptor(\.spentAt)]))
    }

    @discardableResult
    func recordStreakFreezeSpend(covering date: LocalDate, at instant: Date) throws -> StreakFreezeSpend {
        let spend = StreakFreezeSpend(coveredDate: date, spentAt: instant)
        context.insert(spend)
        markForSave(CloudRecordID(.streakFreezeSpend, spend.id))
        try commit()
        return spend
    }

    func favouriteSightings() throws -> [FavouriteSighting] {
        try context.fetch(FetchDescriptor<FavouriteSighting>(sortBy: [SortDescriptor(\.date)]))
    }

    func favouriteSighting(on date: LocalDate) throws -> FavouriteSighting? {
        let id = StableID.favouriteSighting(on: date)
        var descriptor = FetchDescriptor<FavouriteSighting>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    func chooseFavourite(_ sighting: Sighting, on date: LocalDate, at instant: Date) throws {
        if let existing = try favouriteSighting(on: date) {
            existing.sightingID = sighting.id
            existing.chosenAt = instant
        } else {
            context.insert(FavouriteSighting(date: date, sightingID: sighting.id, chosenAt: instant))
        }
        markForSave(CloudRecordID(.favouriteSighting, StableID.favouriteSighting(on: date)))
        try commit()
    }

    // MARK: Sync outbox

    func recordState(_ id: CloudRecordID) -> CloudRecordState? {
        let name = id.recordName
        var descriptor = FetchDescriptor<CloudRecordState>(predicate: #Predicate { $0.recordName == name })
        descriptor.fetchLimit = 1
        return (try? context.fetch(descriptor))?.first
    }

    func recordStates() throws -> [CloudRecordState] {
        try context.fetch(FetchDescriptor<CloudRecordState>(sortBy: [SortDescriptor(\.recordName)]))
    }

    /// Every change still waiting to reach iCloud.
    func pendingChanges() throws -> [PendingChange] {
        try recordStates().compactMap { state in
            guard let id = CloudRecordID(recordName: state.recordName) else { return nil }
            if state.needsDelete { return .delete(id) }
            if state.needsSave { return .save(id) }
            return nil
        }
    }

    func stateCreatingIfNeeded(_ id: CloudRecordID) -> CloudRecordState {
        if let state = recordState(id) { return state }
        let state = CloudRecordState(recordName: id.recordName)
        context.insert(state)
        return state
    }

    /// Queues a record to be sent with its latest local value. Saved with the next `commit()`.
    func markForSave(_ id: CloudRecordID) {
        let state = stateCreatingIfNeeded(id)
        guard !state.needsDelete else { return }
        state.needsSave = true
        state.changeCount += 1
        outboxAdded.append(.save(id))
    }

    /// Queues a record's deletion. The tombstone stays until iCloud confirms it, so the record cannot come back
    /// from a fetch in the meantime: a deletion wins over any concurrent edit (`SYNC-03`).
    func markForDelete(_ id: CloudRecordID) {
        let state = stateCreatingIfNeeded(id)
        state.needsSave = false
        state.needsDelete = true
        state.changeCount += 1
        outboxRemoved.append(.save(id))
        outboxAdded.append(.delete(id))
    }

    /// Forgets a record's outbox entry and bookkeeping, for example once its deletion is confirmed.
    func forgetRecordState(_ id: CloudRecordID) {
        if let state = recordState(id) {
            if state.needsSave { outboxRemoved.append(.save(id)) }
            if state.needsDelete { outboxRemoved.append(.delete(id)) }
            context.delete(state)
        }
    }

    func noteOutboxRemoval(_ change: PendingChange) {
        outboxRemoved.append(change)
    }

    func noteOutboxAddition(_ change: PendingChange) {
        outboxAdded.append(change)
    }
}
