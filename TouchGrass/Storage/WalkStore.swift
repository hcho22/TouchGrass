import Foundation
import SwiftData

enum WalkStoreError: Error, Equatable {
    /// At most one Walk can be in progress on a device (`WALK-02`).
    case walkAlreadyInProgress
    case walkAlreadyEnded
}

/// Reads and writes Walks and Sightings in the on-device store.
///
/// Every change is saved before the method returns, so whatever the app shows as saved survives termination
/// and a phone restart (`REL-02`).
final class WalkStore {
    let container: ModelContainer
    private let context: ModelContext

    init(container: ModelContainer) {
        self.container = container
        self.context = ModelContext(container)
        self.context.autosaveEnabled = false
    }

    /// Opens the store file at `url`, creating it when needed.
    static func open(at url: URL) throws -> WalkStore {
        let configuration = ModelConfiguration(
            schema: Schema(versionedSchema: TouchGrassSchemaV1.self),
            url: url,
            cloudKitDatabase: .none
        )
        let container = try ModelContainer(
            for: Schema(versionedSchema: TouchGrassSchemaV1.self),
            migrationPlan: TouchGrassMigrationPlan.self,
            configurations: configuration
        )
        return WalkStore(container: container)
    }

    /// An in-memory store for tests and previews.
    static func inMemory() throws -> WalkStore {
        let configuration = ModelConfiguration(
            schema: Schema(versionedSchema: TouchGrassSchemaV1.self),
            isStoredInMemoryOnly: true,
            cloudKitDatabase: .none
        )
        let container = try ModelContainer(
            for: Schema(versionedSchema: TouchGrassSchemaV1.self),
            migrationPlan: TouchGrassMigrationPlan.self,
            configurations: configuration
        )
        return WalkStore(container: container)
    }

    static var defaultURL: URL {
        URL.applicationSupportDirectory.appending(path: "TouchGrass.store")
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
    func startWalk(at startTime: Date, timeZone: TimeZone) throws -> Walk {
        guard try inProgressWalk() == nil else { throw WalkStoreError.walkAlreadyInProgress }
        let walk = Walk(startTime: startTime, timeZone: timeZone)
        context.insert(walk)
        try context.save()
        return walk
    }

    /// Records the moment the Walk first met both conditions of `WALK-09`.
    func markBarMet(_ walk: Walk, at instant: Date) throws {
        guard walk.barMetAt == nil else { return }
        walk.barMetAt = instant
        try context.save()
    }

    /// Saves the live walking-time snapshot of a Walk in progress.
    func saveWalkingSnapshot(_ walk: Walk, walkingSeconds: TimeInterval) throws {
        guard walk.isInProgress, walk.walkingSeconds != walkingSeconds else { return }
        walk.walkingSeconds = walkingSeconds
        try context.save()
    }

    /// Ends a Walk and settles its outcome once (`WALK-09`).
    func end(_ walk: Walk, at endTime: Date, reason: WalkEndReason, walkingSeconds: TimeInterval, outcome: WalkOutcome) throws {
        guard walk.isInProgress else { throw WalkStoreError.walkAlreadyEnded }
        walk.endTime = endTime
        walk.endReasonRawValue = reason.rawValue
        walk.walkingSeconds = walkingSeconds
        walk.outcomeRawValue = outcome.rawValue
        try context.save()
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

    func addSighting(id: UUID, toWalk walk: Walk, capturedAt: Date, photoFileName: String) throws -> Sighting {
        guard walk.isInProgress else { throw WalkStoreError.walkAlreadyEnded }
        let sighting = Sighting(id: id, walkID: walk.id, capturedAt: capturedAt, photoFileName: photoFileName)
        context.insert(sighting)
        try context.save()
        return sighting
    }

    func delete(_ sighting: Sighting) throws {
        context.delete(sighting)
        try context.save()
    }

    /// The local dates on which a Completed Walk started (`DAY-01`, `WALK-12`).
    func walkedDays() throws -> Set<LocalDate> {
        let entries = try allWalks().compactMap { walk -> WalkedDays.Entry? in
            guard let date = walk.localStartDate else { return nil }
            return WalkedDays.Entry(startDate: date, outcome: walk.outcome)
        }
        return WalkedDays.walkedDays(in: entries)
    }
}
