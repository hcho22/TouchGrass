import Foundation
import Observation
import SwiftData

enum WalkStoreError: Error, Equatable {
    /// At most one Walk can be in progress on a device (`WALK-02`).
    case walkAlreadyInProgress
    case walkAlreadyEnded
    /// A Plant name must be 1 to 24 characters (`PLANT-01`).
    case invalidPlantName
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
    /// Goes up with every saved change to a Walk or a Streak Freeze spend, the only records the Streak, Streak
    /// Freezes, and Growth are computed from (`DATA-03`), and with every switch of iCloud account, which changes
    /// whose records those are; they are recomputed only when this changes.
    private(set) var progressRevision = 0

    /// The iCloud account whose records this store shows and changes; empty until the first sign-in.
    /// Every read below only sees this account's records. A new Walk belongs to it; everything recorded for a Walk belongs
    /// to the Walk's account instead.
    @ObservationIgnored private(set) var account: String

    /// Told about outbox changes after they are saved, so the sync transport can send them.
    @ObservationIgnored var outboxObserver: ((_ added: [PendingChange], _ removed: [PendingChange]) -> Void)?
    /// Told right after the store switches to another iCloud account, so nothing keeps driving the previous
    /// account's records.
    @ObservationIgnored var accountObserver: (() -> Void)?
    @ObservationIgnored private var outboxAdded: [PendingChange] = []
    @ObservationIgnored private var outboxRemoved: [PendingChange] = []

    init(container: ModelContainer) {
        let context = ModelContext(container)
        context.autosaveEnabled = false
        self.container = container
        self.context = context
        self.account = (try? context.fetch(FetchDescriptor<DeviceAccount>()).first?.account) ?? ""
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
        let touchesProgress = (context.insertedModelsArray + context.changedModelsArray + context.deletedModelsArray)
            .contains { $0 is Walk || $0 is StreakFreezeSpend }
        do {
            try context.save()
        } catch {
            context.rollback()
            outboxAdded = []
            outboxRemoved = []
            throw error
        }
        revision += 1
        if touchesProgress { progressRevision += 1 }
        let added = outboxAdded, removed = outboxRemoved
        outboxAdded = []
        outboxRemoved = []
        if !added.isEmpty || !removed.isEmpty { outboxObserver?(added, removed) }
    }

    /// Inserts a new record, owned by `owner`, or by the current account when `nil`.
    func insert(_ record: some AccountOwned, ownedBy owner: String? = nil) {
        record.account = owner ?? account
        context.insert(record)
    }

    /// Whether the store holds any Walker data of the current account.
    func isEmpty() throws -> Bool {
        let account = account
        return try context.fetchCount(FetchDescriptor<Walk>(predicate: #Predicate { $0.account == account })) == 0
            && context.fetchCount(FetchDescriptor<Sighting>(predicate: #Predicate { $0.account == account })) == 0
            && context.fetchCount(FetchDescriptor<Plant>(predicate: #Predicate { $0.account == account })) == 0
            && context.fetchCount(FetchDescriptor<Preferences>(predicate: #Predicate { $0.account == account })) == 0
            && context.fetchCount(FetchDescriptor<StreakFreezeSpend>(predicate: #Predicate { $0.account == account })) == 0
            && context.fetchCount(FetchDescriptor<FavouriteSighting>(predicate: #Predicate { $0.account == account })) == 0
    }

    /// Makes `newAccount` the iCloud account whose records this store shows and syncs (`SYNC-01`).
    ///
    /// The first account to sign in claims every record made before it. Switching to another account keeps the
    /// previous account's records on the device, hidden and out of sync, including a Walk in progress, until that
    /// account signs in again. Nothing is deleted.
    func adopt(account newAccount: String) throws {
        guard newAccount != account else { return }
        var moving: [any AccountOwned] = []
        if account.isEmpty {
            moving += try allWalks() as [any AccountOwned]
            moving += try allSightings() as [any AccountOwned]
            moving += try plants() as [any AccountOwned]
            moving += try preferences().map { [$0] as [any AccountOwned] } ?? []
            moving += try streakFreezeSpends() as [any AccountOwned]
            moving += try favouriteSightings() as [any AccountOwned]
            moving += try recordStates() as [any AccountOwned]
        }
        for record in moving { record.account = newAccount }
        if let device = try context.fetch(FetchDescriptor<DeviceAccount>()).first {
            device.account = newAccount
        } else {
            context.insert(DeviceAccount(account: newAccount))
        }
        let previous = account
        account = newAccount
        do {
            try commit()
        } catch {
            account = previous
            throw error
        }
        progressRevision += 1
        accountObserver?()
    }

    // MARK: Walks

    func inProgressWalk() throws -> Walk? {
        let account = account
        var descriptor = FetchDescriptor<Walk>(
            predicate: #Predicate { $0.account == account && $0.endTime == nil },
            sortBy: [SortDescriptor(\.startTime, order: .reverse)]
        )
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    func walk(id: UUID) throws -> Walk? {
        try walk(id: id, ownedBy: account)
    }

    private func walk(id: UUID, ownedBy account: String) throws -> Walk? {
        var descriptor = FetchDescriptor<Walk>(predicate: #Predicate { $0.account == account && $0.id == id })
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    func allWalks() throws -> [Walk] {
        let account = account
        return try context.fetch(FetchDescriptor<Walk>(
            predicate: #Predicate { $0.account == account },
            sortBy: [SortDescriptor(\.startTime, order: .reverse)]
        ))
    }

    /// Starts a Walk at `startTime`, refusing when another Walk is still in progress (`WALK-02`).
    ///
    /// A Walk in progress stays on this device; it syncs once it ends (`SYNC-02`).
    /// Whether it is an Honour Walk is stored when it starts and never changes (`HON-07`).
    func startWalk(at startTime: Date, timeZone: TimeZone, isHonourWalk: Bool = false) throws -> Walk {
        guard try inProgressWalk() == nil else { throw WalkStoreError.walkAlreadyInProgress }
        let walk = Walk(startTime: startTime, timeZone: timeZone, isHonourWalk: isHonourWalk)
        insert(walk)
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
    ///
    /// Everything recorded for a Walk belongs to the Walk's account. A Walk of an account that is not signed in
    /// stays on the device, queued for that account only.
    func end(_ walk: Walk, at endTime: Date, reason: WalkEndReason, walkingSeconds: TimeInterval, outcome: WalkOutcome) throws {
        guard walk.isInProgress else { throw WalkStoreError.walkAlreadyEnded }
        walk.endTime = endTime
        walk.endReasonRawValue = reason.rawValue
        walk.walkingSeconds = walkingSeconds
        walk.outcomeRawValue = outcome.rawValue
        markForSave(CloudRecordID(.walk, walk.id), ownedBy: walk.account)
        for sighting in try sightings(forWalk: walk.id, ownedBy: walk.account) {
            markSightingForSave(sighting, withPhoto: true)
        }
        try commit()
    }

    // MARK: Sightings

    func sightings(forWalk walkID: UUID) throws -> [Sighting] {
        try sightings(forWalk: walkID, ownedBy: account)
    }

    private func sightings(forWalk walkID: UUID, ownedBy account: String) throws -> [Sighting] {
        try context.fetch(FetchDescriptor<Sighting>(
            predicate: #Predicate { $0.account == account && $0.walkID == walkID },
            sortBy: [SortDescriptor(\.capturedAt)]
        ))
    }

    func sightingCount(forWalk walkID: UUID) throws -> Int {
        let account = account
        return try context.fetchCount(FetchDescriptor<Sighting>(predicate: #Predicate { $0.account == account && $0.walkID == walkID }))
    }

    /// Every Sighting, newest first (`JRNL-04`).
    func allSightings() throws -> [Sighting] {
        let account = account
        return try context.fetch(FetchDescriptor<Sighting>(predicate: #Predicate { $0.account == account }, sortBy: [
            SortDescriptor(\.capturedAt, order: .reverse),
            SortDescriptor(\.createdAt, order: .reverse),
        ]))
    }

    func sighting(id: UUID) throws -> Sighting? {
        let account = account
        var descriptor = FetchDescriptor<Sighting>(predicate: #Predicate { $0.account == account && $0.id == id })
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    func addSighting(id: UUID, toWalk walk: Walk, capturedAt: Date, photoFileName: String) throws -> Sighting {
        guard walk.isInProgress else { throw WalkStoreError.walkAlreadyEnded }
        let sighting = Sighting(id: id, walkID: walk.id, capturedAt: capturedAt, photoFileName: photoFileName)
        insert(sighting, ownedBy: walk.account)
        try commit()
        return sighting
    }

    /// Deletes a Sighting here and, once synced, on every device (`SIGHT-11`, `SIGHT-12`).
    /// The caller removes the photo file.
    func delete(_ sighting: Sighting) throws {
        // A Sighting of the Walk in progress has never left this device, so there is nothing to delete elsewhere.
        for id in [CloudRecordID(.sighting, sighting.id), CloudRecordID(.sightingPhoto, sighting.id)]
        where recordState(id, ownedBy: sighting.account) != nil {
            markForDelete(id, ownedBy: sighting.account)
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
        guard let walk = try walk(id: sighting.walkID, ownedBy: sighting.account) else { return true }
        return !walk.isInProgress
    }

    private func markSightingForSave(_ sighting: Sighting, withPhoto: Bool) {
        markForSave(CloudRecordID(.sighting, sighting.id), ownedBy: sighting.account)
        // The photo record is written once and never again (`SYNC-03`).
        let photoID = CloudRecordID(.sightingPhoto, sighting.id)
        if withPhoto, !sighting.photoFileName.isEmpty, recordState(photoID, ownedBy: sighting.account)?.systemFields == nil {
            markForSave(photoID, ownedBy: sighting.account)
        }
    }

    /// What the Walked-day engine needs from every Walk of the current account.
    func walkedDayEntries() throws -> [WalkedDays.Entry] {
        try allWalks().compactMap { walk in
            walk.localStartDate.map { WalkedDays.Entry(startDate: $0, outcome: walk.isInProgress ? nil : walk.outcome ?? .unfinished) }
        }
    }

    /// The local dates on which a Completed Walk started (`DAY-01`, `WALK-12`).
    ///
    /// Always computed from the Walk records, so a merge from another device is reflected at once (`SYNC-07`).
    func walkedDays() throws -> Set<LocalDate> {
        WalkedDays.walkedDays(in: try walkedDayEntries())
    }

    // MARK: Plant, preferences, Streak Freezes, Favourite Sightings
    //
    // M2 stores and syncs these; the Favourite Sighting pick has its screens from M3, the rest from later milestones.

    func plants() throws -> [Plant] {
        let account = account
        return try context.fetch(FetchDescriptor<Plant>(predicate: #Predicate { $0.account == account }, sortBy: [SortDescriptor(\.createdAt)]))
    }

    @discardableResult
    func createPlant(named name: String, at instant: Date) throws -> Plant {
        let plant = Plant(createdAt: instant, name: name)
        insert(plant)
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
        let id = StableID.preferences, account = account
        var descriptor = FetchDescriptor<Preferences>(predicate: #Predicate { $0.account == account && $0.id == id })
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    /// Changes the synced preferences, creating the record on first use.
    func updatePreferences(at instant: Date, _ change: (Preferences) -> Void) throws {
        let preferences = try preferences() ?? {
            let created = Preferences(id: StableID.preferences, createdAt: instant)
            insert(created)
            return created
        }()
        change(preferences)
        markForSave(CloudRecordID(.preferences, preferences.id))
        try commit()
    }

    func streakFreezeSpends() throws -> [StreakFreezeSpend] {
        let account = account
        return try context.fetch(FetchDescriptor<StreakFreezeSpend>(predicate: #Predicate { $0.account == account }, sortBy: [SortDescriptor(\.spentAt)]))
    }

    @discardableResult
    func recordStreakFreezeSpend(covering date: LocalDate, at instant: Date) throws -> StreakFreezeSpend {
        let spend = StreakFreezeSpend(coveredDate: date, spentAt: instant)
        insert(spend)
        markForSave(CloudRecordID(.streakFreezeSpend, spend.id))
        try commit()
        return spend
    }

    func streakFreezeSpend(id: UUID) throws -> StreakFreezeSpend? {
        let account = account
        var descriptor = FetchDescriptor<StreakFreezeSpend>(predicate: #Predicate { $0.account == account && $0.id == id })
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    /// Takes back an advance Streak Freeze before its date begins (`FRZ-06`). The record stays, marked with the moment
    /// it was taken back, so every device agrees on it (`SYNC-06`).
    func takeBack(_ spend: StreakFreezeSpend, at instant: Date) throws {
        guard spend.withdrawnAt == nil else { return }
        spend.withdrawnAt = instant
        markForSave(CloudRecordID(.streakFreezeSpend, spend.id), ownedBy: spend.account)
        try commit()
    }

    /// What the Progress engine needs from every Walk and Streak Freeze spend of the current account (`DATA-03`).
    func progressRecords() throws -> (walks: [ProgressEngine.Walk], spends: [ProgressEngine.Spend]) {
        let walks = try allWalks().compactMap { walk -> ProgressEngine.Walk? in
            guard let date = walk.localStartDate else { return nil }
            return ProgressEngine.Walk(
                id: walk.id,
                startDate: date,
                endTime: walk.endTime,
                outcome: walk.isInProgress ? nil : walk.outcome ?? .unfinished,
                barMetAt: walk.barMetAt
            )
        }
        let spends = try streakFreezeSpends().compactMap { spend -> ProgressEngine.Spend? in
            guard let date = LocalDate(spend.coveredDate) else { return nil }
            return ProgressEngine.Spend(id: spend.id, coveredDate: date, spentAt: spend.spentAt, withdrawnAt: spend.withdrawnAt)
        }
        return (walks, spends)
    }

    /// The ids of the current account's Honour Walks (`MEAS-06`).
    func honourWalkIDs() throws -> Set<UUID> {
        let account = account
        let walks = try context.fetch(FetchDescriptor<Walk>(predicate: #Predicate { $0.account == account && $0.isHonourWalk }))
        return Set(walks.map(\.id))
    }

    func favouriteSightings() throws -> [FavouriteSighting] {
        let account = account
        return try context.fetch(FetchDescriptor<FavouriteSighting>(predicate: #Predicate { $0.account == account }, sortBy: [SortDescriptor(\.date)]))
    }

    func favouriteSighting(on date: LocalDate) throws -> FavouriteSighting? {
        try favouriteSighting(on: date, ownedBy: account)
    }

    private func favouriteSighting(on date: LocalDate, ownedBy account: String) throws -> FavouriteSighting? {
        let id = StableID.favouriteSighting(on: date)
        var descriptor = FetchDescriptor<FavouriteSighting>(predicate: #Predicate { $0.account == account && $0.id == id })
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    /// Makes `sighting` the Favourite Sighting of `date`, the date its Walk started (`JRNL-06`).
    ///
    /// The pick belongs to the Sighting's account, like everything recorded for a Walk, and syncs so the most recent
    /// pick on any device wins (`SYNC-04`).
    func chooseFavourite(_ sighting: Sighting, on date: LocalDate, at instant: Date) throws {
        let owner = sighting.account
        if let existing = try favouriteSighting(on: date, ownedBy: owner) {
            guard existing.sightingID != sighting.id else { return }
            existing.sightingID = sighting.id
            existing.chosenAt = instant
        } else {
            insert(FavouriteSighting(date: date, sightingID: sighting.id, chosenAt: instant), ownedBy: owner)
        }
        markForSave(CloudRecordID(.favouriteSighting, StableID.favouriteSighting(on: date)), ownedBy: owner)
        try commit()
    }

    // MARK: Journal

    /// The Journal arranged by date, from the current account's Walks, Sightings, and Favourite Sighting picks.
    func journalIndex() throws -> JournalIndex {
        var picks: [LocalDate: UUID] = [:]
        for pick in try favouriteSightings() {
            if let date = LocalDate(pick.date) { picks[date] = pick.sightingID }
        }
        return JournalIndex(
            walks: try allWalks().compactMap(Self.journalWalk),
            sightings: try allSightings().map(Self.journalSighting),
            picks: picks
        )
    }

    /// One date of the Journal, read from only that date's Walks, their Sightings, and its Favourite Sighting pick.
    func journalDay(_ date: LocalDate) throws -> JournalIndex.Day? {
        let account = account, startDate = date.description
        let walks = try context.fetch(FetchDescriptor<Walk>(predicate: #Predicate { $0.account == account && $0.startDate == startDate }))
        let sightings = try walks.flatMap { try self.sightings(forWalk: $0.id) }
        let pick = try favouriteSighting(on: date)
        return JournalIndex(
            walks: walks.compactMap(Self.journalWalk),
            sightings: sightings.map(Self.journalSighting),
            picks: pick.map { [date: $0.sightingID] } ?? [:]
        ).day(date)
    }

    private static func journalWalk(_ walk: Walk) -> JournalIndex.Walk? {
        guard let date = walk.localStartDate else { return nil }
        return JournalIndex.Walk(
            id: walk.id,
            startTime: walk.startTime,
            startDate: date,
            outcome: walk.isInProgress ? nil : walk.outcome ?? .unfinished,
            isHonourWalk: walk.isHonourWalk,
            walkingSeconds: walk.walkingSeconds
        )
    }

    private static func journalSighting(_ sighting: Sighting) -> JournalIndex.Sighting {
        JournalIndex.Sighting(
            id: sighting.id, walkID: sighting.walkID, capturedAt: sighting.capturedAt,
            lookalike: sighting.lookalike, photoFileName: sighting.photoFileName
        )
    }

    // MARK: Sync outbox

    func recordState(_ id: CloudRecordID, ownedBy owner: String? = nil) -> CloudRecordState? {
        let name = id.recordName, account = owner ?? account
        var descriptor = FetchDescriptor<CloudRecordState>(predicate: #Predicate { $0.account == account && $0.recordName == name })
        descriptor.fetchLimit = 1
        return (try? context.fetch(descriptor))?.first
    }

    func recordStates() throws -> [CloudRecordState] {
        let account = account
        return try context.fetch(FetchDescriptor<CloudRecordState>(predicate: #Predicate { $0.account == account }, sortBy: [SortDescriptor(\.recordName)]))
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

    func stateCreatingIfNeeded(_ id: CloudRecordID, ownedBy owner: String? = nil) -> CloudRecordState {
        if let state = recordState(id, ownedBy: owner) { return state }
        let state = CloudRecordState(recordName: id.recordName)
        insert(state, ownedBy: owner)
        return state
    }

    /// Queues a record to be sent with its latest local value. Saved with the next `commit()`.
    ///
    /// A record of an account that is not signed in stays queued for that account and is not handed to sync.
    func markForSave(_ id: CloudRecordID, ownedBy owner: String? = nil) {
        let state = stateCreatingIfNeeded(id, ownedBy: owner)
        guard !state.needsDelete else { return }
        state.needsSave = true
        state.changeCount += 1
        if state.account == account { outboxAdded.append(.save(id)) }
    }

    /// Queues a record's deletion. The tombstone stays until iCloud confirms it, so the record cannot come back
    /// from a fetch in the meantime: a deletion wins over any concurrent edit (`SYNC-03`).
    func markForDelete(_ id: CloudRecordID, ownedBy owner: String? = nil) {
        let state = stateCreatingIfNeeded(id, ownedBy: owner)
        state.needsSave = false
        state.needsDelete = true
        state.changeCount += 1
        guard state.account == account else { return }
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
