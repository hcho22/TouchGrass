import Foundation
import SwiftData
import Testing
@testable import TouchGrass

/// The persistent model, its versioning, and the derived-values rule (M2-T1).
@Suite("Data model", .serialized)
struct DataModelTests {
    static func entities() -> [Schema.Entity] {
        Schema(versionedSchema: CurrentSchema.self).entities
    }

    /// The Walker's record types; `CloudRecordState` and `DeviceAccount` are sync bookkeeping, not Walker data.
    static let walkerRecordTypes = ["Walk", "Sighting", "Plant", "Preferences", "StreakFreezeSpend", "FavouriteSighting"]

    @Test func everyWalkerRecordHasAStableIdentifierAndACreationTime() {
        let names = Set(Self.entities().map(\.name))
        #expect(names == Set(Self.walkerRecordTypes + ["CloudRecordState", "DeviceAccount"]))
        for entity in Self.entities() where Self.walkerRecordTypes.contains(entity.name) {
            let attributes = Dictionary(uniqueKeysWithValues: entity.attributes.map { ($0.name, $0) })
            #expect(attributes["id"]?.valueType == UUID.self, "DATA-02: \(entity.name).id")
            #expect(attributes["createdAt"]?.valueType == Date.self, "DATA-02: \(entity.name).createdAt")
        }
    }

    @Test func walkRecordsKeepEveryFieldDATA02Lists() throws {
        let walk = try #require(Self.entities().first { $0.name == "Walk" })
        let names = Set(walk.attributes.map(\.name))
        // start time, start time zone, start date, end time, how it ended, walking minutes, Honour, outcome
        for field in ["startTime", "startTimeZoneIdentifier", "startDate", "endTime", "endReasonRawValue", "walkingSeconds", "isHonourWalk", "outcomeRawValue"] {
            #expect(names.contains(field), "DATA-02: Walk.\(field)")
        }
    }

    @Test func noStoredFieldHoldsADerivedValue() {
        // DATA-03: Walked days, the Streak, held Streak Freezes, Growth, the Growth Stage, and Wilting are computed.
        let forbidden = ["walked", "streak", "held", "freezes", "growth", "stage", "wilt"]
        for entity in Self.entities() {
            for attribute in entity.attributes {
                let name = attribute.name.lowercased()
                #expect(!forbidden.contains { name.contains($0) }, "DATA-03: \(entity.name).\(attribute.name) looks derived")
            }
        }
    }

    @Test func theSchemaIsVersioned() {
        // DATA-04
        #expect(CurrentSchema.versionIdentifier == Schema.Version(2, 0, 0))
        #expect(TouchGrassMigrationPlan.schemas.map { $0.versionIdentifier } == [Schema.Version(1, 0, 0), Schema.Version(2, 0, 0)])
        #expect(TouchGrassMigrationPlan.stages.count == 1)
    }

    @Test func anM1StoreMigratesWithoutLosingAWalkOrSighting() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "TouchGrassMigration-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appending(path: "TouchGrass.store")

        // Write a store exactly as M1 did, with the version 1 schema.
        var walkIDs: [UUID] = []
        var sightingIDs: [UUID] = []
        do {
            let schema = Schema(versionedSchema: TouchGrassSchemaV1.self)
            let container = try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none))
            let context = ModelContext(container)
            let london = TimeZone(identifier: "Europe/London")!
            for index in 0..<3 {
                let start = LifecycleHarness.start.addingTimeInterval(Double(index) * 86_400)
                let walk = TouchGrassSchemaV1.Walk(startTime: start, timeZone: london)
                walk.endTime = start.addingTimeInterval(900)
                walk.endReasonRawValue = WalkEndReason.finished.rawValue
                walk.walkingSeconds = 720
                walk.outcomeRawValue = WalkOutcome.completed.rawValue
                walk.barMetAt = start.addingTimeInterval(700)
                context.insert(walk)
                walkIDs.append(walk.id)
                for capture in 0..<2 {
                    let sighting = TouchGrassSchemaV1.Sighting(walkID: walk.id, capturedAt: start.addingTimeInterval(Double(capture + 1) * 60), photoFileName: "photo-\(index)-\(capture).heic")
                    sighting.lookalike = capture == 0 ? "a cloud 🐑" : ""
                    context.insert(sighting)
                    sightingIDs.append(sighting.id)
                }
            }
            // An M1 Walk still in progress when the app updated.
            let inProgress = TouchGrassSchemaV1.Walk(startTime: LifecycleHarness.start.addingTimeInterval(5 * 86_400), timeZone: london)
            context.insert(inProgress)
            walkIDs.append(inProgress.id)
            try context.save()
        }

        let store = try WalkStore.open(at: url)
        #expect(Set(try store.allWalks().map(\.id)) == Set(walkIDs))
        #expect(Set(try store.allSightings().map(\.id)) == Set(sightingIDs))
        let walk = try #require(try store.walk(id: walkIDs[0]))
        #expect(walk.startDate == "2026-12-01")
        #expect(walk.outcome == .completed && walk.walkingSeconds == 720 && walk.endReason == .finished)
        #expect(walk.barMetAt == LifecycleHarness.start.addingTimeInterval(700))
        #expect(try store.inProgressWalk()?.id == walkIDs[3])
        let sightings = try store.sightings(forWalk: walkIDs[0])
        #expect(sightings.map(\.lookalike) == ["a cloud 🐑", ""])
        #expect(sightings.first?.photoFileName == "photo-0-0.heic")
        #expect(sightings.first?.lookalikeEditedAt == nil)
        #expect(try store.walkedDays().count == 3)
        #expect(try store.plants().isEmpty && store.preferences() == nil)

        // The migrated Walks are queued for their first upload; the Walk in progress is not (`SYNC-02`).
        try store.queueRecordsNeverSent()
        let queued = Set(try store.pendingChanges().map(\.id))
        #expect(queued.contains(CloudRecordID(.walk, walkIDs[0])))
        #expect(!queued.contains(CloudRecordID(.walk, walkIDs[3])))
        #expect(queued.filter { $0.type == .sighting }.count == 6)
    }

    @Test func stableIdentifiersAreTheSameOnEveryDevice() {
        let date = LocalDate(year: 2026, month: 12, day: 31)
        #expect(StableID.favouriteSighting(on: date) == StableID.favouriteSighting(on: LocalDate("2026-12-31")!))
        #expect(StableID.favouriteSighting(on: date) != StableID.favouriteSighting(on: LocalDate(year: 2026, month: 12, day: 30)))
        #expect(CloudRecordID(recordName: CloudRecordID(.preferences, StableID.preferences).recordName) == CloudRecordID(.preferences, StableID.preferences))
        #expect(CloudRecordID(recordName: "Nonsense.123") == nil)
    }
}
