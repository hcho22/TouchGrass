import CloudKit
import Foundation
import SwiftData
import Testing
@testable import TouchGrass

/// Record and photo sync through the private iCloud database, simulated with two devices on a fake server
/// (M2-T2, M2-T3).
@Suite("Sync", .serialized)
struct SyncTests {
    // MARK: Records (M2-T2)

    @Test func anEndedWalkReachesTheOtherDevice() async throws {
        let world = SyncWorld()
        let phoneA = try world.device("A"), phoneB = try world.device("B")
        let walk = try await phoneA.takeWalk(walkingMinutes: 12, sightings: 2)
        await phoneA.syncNow()
        await phoneB.syncNow()

        let synced = try #require(try phoneB.store.walk(id: walk.id))
        // DATA-02: every field arrives as it was stored.
        #expect(synced.startTime == walk.startTime)
        #expect(synced.startDate == walk.startDate)
        #expect(synced.startTimeZoneIdentifier == "Europe/London")
        #expect(synced.endTime == walk.endTime)
        #expect(synced.endReason == .finished)
        #expect(synced.outcome == .completed)
        #expect(synced.walkingSeconds == walk.walkingSeconds)
        #expect(synced.isHonourWalk == false)
        #expect(Set(try phoneB.sightings().map(\.id)) == Set(try phoneA.sightings().map(\.id)))
        for sighting in try phoneB.sightings() { #expect(phoneB.photoExists(for: sighting.id)) }
        // SYNC-07: the derived values match because they come from the same records.
        #expect(try phoneB.store.walkedDays() == phoneA.store.walkedDays())
        #expect(phoneA.sync.status == .upToDate(lastSynced: world.clock.now))
    }

    @Test func aWalkInProgressStaysOnItsDevice() async throws {
        let world = SyncWorld()
        let phoneA = try world.device("A"), phoneB = try world.device("B")
        try phoneA.controller.startWalk()
        try await phoneA.controller.addSighting(photo: samplePhotoData(), capturedAt: world.clock.now)
        let sightingID = try #require(phoneA.controller.sightings.first?.id)
        try phoneA.setLookalike("a very round cloud", of: sightingID)
        await phoneA.syncNow()
        await phoneB.syncNow()
        // SYNC-02: nothing of the Walk in progress leaves phone A.
        #expect(world.server.recordNames.isEmpty)
        #expect(try phoneB.store.allWalks().isEmpty)
        #expect(try phoneB.sightings().isEmpty)

        phoneA.motion.storedRecords = [MotionRecord(start: LifecycleHarness.start, kinds: .walking, confidence: .high)]
        world.clock.advance(minutes: 11)
        await phoneA.controller.finish()
        await phoneA.syncNow()
        await phoneB.syncNow()
        #expect(try phoneB.store.allWalks().count == 1)
        #expect(try phoneB.sighting(sightingID)?.lookalike == "a very round cloud")
    }

    @Test func offlineChangesGoOutAfterReconnecting() async throws {
        let world = SyncWorld()
        let phoneA = try world.device("A"), phoneB = try world.device("B")
        phoneA.isOnline = false

        // OFF-01: Walks, Sightings, and Lookalikes all work in airplane mode.
        let walk = try await phoneA.takeWalk(walkingMinutes: 11)
        let sighting = try #require(try phoneA.sightings().first)
        try phoneA.setLookalike("grumpy penguin", of: sighting.id)
        #expect(try phoneA.store.walk(id: walk.id)?.outcome == .completed)
        await phoneA.syncNow()
        #expect(phoneA.sync.status == .waitingForNetwork)
        #expect(phoneA.sync.pendingCount == 3) // the Walk, the Sighting, and its photo
        #expect(world.server.recordNames.isEmpty)

        // OFF-02, SYNC-01: reconnecting is enough; nothing asks the Walker.
        phoneA.isOnline = true
        await phoneA.syncNow()
        #expect(phoneA.sync.pendingCount == 0)
        await phoneB.syncNow()
        #expect(try phoneB.sighting(sighting.id)?.lookalike == "grumpy penguin")
        #expect(try phoneB.store.walk(id: walk.id)?.outcome == .completed)
    }

    @Test func pendingChangesSurviveTermination() async throws {
        let world = SyncWorld()
        let phoneA = try world.device("A"), phoneB = try world.device("B")
        phoneA.isOnline = false
        let walk = try await phoneA.takeWalk(walkingMinutes: 10.5)
        // REL-02: the app is killed with the changes unsent; the outbox is in the store, not in memory.
        try phoneA.relaunch()
        #expect(phoneA.transport.pending.isEmpty) // nothing goes out before the signed-in account is confirmed
        await phoneA.sync.refreshAccountStatus()
        #expect(phoneA.transport.pending.count == 3)
        phoneA.isOnline = true
        await phoneA.syncNow()
        await phoneB.syncNow()
        #expect(try phoneB.store.walk(id: walk.id) != nil)
    }

    @Test func completedWalksOnOneDateFromTwoDevicesMakeOneWalkedDay() async throws {
        let world = SyncWorld()
        let phoneA = try world.device("A"), phoneB = try world.device("B")
        phoneA.isOnline = false
        phoneB.isOnline = false
        let walkA = try await phoneA.takeWalk(walkingMinutes: 12)
        let walkB = try await phoneB.takeWalk(walkingMinutes: 15)
        #expect(walkA.startDate == walkB.startDate)
        phoneA.isOnline = true
        phoneB.isOnline = true
        await phoneA.syncNow()
        await phoneB.syncNow()
        await phoneA.syncNow()

        // SYNC-09: both Walks are kept and shown, and the date is one Walked day.
        for phone in [phoneA, phoneB] {
            #expect(Set(try phone.store.allWalks().map(\.id)) == [walkA.id, walkB.id])
            #expect(try phone.sightings().count == 2)
            #expect(try phone.store.walkedDays() == [LocalDate(year: 2026, month: 12, day: 1)])
        }
    }

    @Test func everyRecordTypeSyncs() async throws {
        let world = SyncWorld()
        let phoneA = try world.device("A"), phoneB = try world.device("B")
        try await phoneA.takeWalk(walkingMinutes: 10)
        let sighting = try #require(try phoneA.sightings().first)
        let plant = try phoneA.store.createPlant(named: "Fern", at: world.clock.now)
        try phoneA.store.updatePreferences(at: world.clock.now) {
            $0.reminderMinutes = 8 * 60
            $0.reminderMinutesEditedAt = world.clock.now
            $0.onboardingDate = "2026-12-01"
        }
        let spend = try phoneA.store.recordStreakFreezeSpend(covering: LocalDate(year: 2026, month: 12, day: 3), at: world.clock.now)
        try phoneA.store.chooseFavourite(sighting, on: LocalDate(year: 2026, month: 12, day: 1), at: world.clock.now)
        await phoneA.syncNow()
        await phoneB.syncNow()

        #expect(try phoneB.store.plants().map(\.id) == [plant.id])
        #expect(try phoneB.store.plants().first?.name == "Fern")
        #expect(try phoneB.store.preferences()?.reminderMinutes == 480)
        #expect(try phoneB.store.preferences()?.onboardingDate == "2026-12-01")
        #expect(try phoneB.store.streakFreezeSpends().map(\.id) == [spend.id])
        #expect(try phoneB.store.streakFreezeSpends().first?.coveredDate == "2026-12-03")
        #expect(try phoneB.store.favouriteSighting(on: LocalDate(year: 2026, month: 12, day: 1))?.sightingID == sighting.id)
        // DATA-01: one record per Walker record, all in the one private zone the server models.
        #expect(world.server.recordNames.count == 7)
    }

    @Test func walksFromBeforeSyncAreUploadedOnce() async throws {
        let world = SyncWorld()
        let phoneA = try world.device("A")
        let walk = try await phoneA.takeWalk(walkingMinutes: 10)
        // As if recorded by M1: no outbox entries at all.
        for state in try phoneA.store.recordStates() { phoneA.store.context.delete(state) }
        try phoneA.store.commit()
        try phoneA.store.queueRecordsNeverSent()
        #expect(try phoneA.store.pendingChanges().count == 3)
        await phoneA.syncNow()
        #expect(world.server.record(CloudRecordID(.walk, walk.id)) != nil)
        try phoneA.store.queueRecordsNeverSent()
        #expect(try phoneA.store.pendingChanges().isEmpty)
    }

    @Test func anEditMadeWhileItsRecordIsBeingSentStillGoesOut() async throws {
        let world = SyncWorld()
        let phoneA = try world.device("A")
        try await phoneA.takeWalk(walkingMinutes: 10)
        await phoneA.syncNow()
        let sighting = try #require(try phoneA.sightings().first)
        let sightingID = CloudRecordID(.sighting, sighting.id)
        try phoneA.setLookalike("stick", of: sighting.id)
        phoneA.transport.whileSending = { [unowned phoneA] id in
            guard id == sightingID else { return }
            phoneA.transport.whileSending = nil
            try? phoneA.setLookalike("grumpy stick", of: sighting.id)
        }
        await phoneA.sync.sendNow()
        #expect(world.server.record(sightingID)?.fields[CloudField.lookalike] == .string("stick"))
        // OFF-02: the newer edit goes back to the transport by itself.
        #expect(phoneA.transport.pending == [.save(sightingID)])
        await phoneA.sync.sendNow()
        #expect(world.server.record(sightingID)?.fields[CloudField.lookalike] == .string("grumpy stick"))
        #expect(try phoneA.store.pendingChanges().isEmpty)
    }

    // MARK: Photos (M2-T3)

    @Test func aPhotoIsUploadedOnceAndNeverRewritten() async throws {
        let world = SyncWorld()
        let phoneA = try world.device("A")
        try await phoneA.takeWalk(walkingMinutes: 10)
        let sighting = try #require(try phoneA.sightings().first)
        await phoneA.syncNow()
        let photoID = CloudRecordID(.sightingPhoto, sighting.id)
        #expect(world.server.assetUploads(photoID) == 1)

        for text in ["stick", "grumpy stick", "grumpy penguin"] {
            world.clock.advance(minutes: 1)
            try phoneA.setLookalike(text, of: sighting.id)
            await phoneA.syncNow()
        }
        // SYNC-03: Lookalike edits change the Sighting record only.
        #expect(world.server.assetUploads(photoID) == 1)
        #expect(world.server.record(CloudRecordID(.sighting, sighting.id))?.fields[CloudField.lookalike] == .string("grumpy penguin"))
        #expect(world.server.record(CloudRecordID(.sighting, sighting.id))?.asset == nil)
    }

    @Test func sightingsShowPlaceholdersUntilTheirPhotosArrive() async throws {
        let world = SyncWorld()
        let phoneA = try world.device("A"), phoneB = try world.device("B")
        try await phoneA.takeWalk(walkingMinutes: 10, sightings: 3)
        await phoneA.syncNow()

        // SYNC-08: the Sighting records arrive first; each photo follows on its own.
        let changes = world.server.changes(since: 0)
        let metadata = changes.modifications.filter { $0.id.type != .sightingPhoto }
        let photos = changes.modifications.filter { $0.id.type == .sightingPhoto }
        phoneB.sync.cloudTransport(didFetch: metadata, deletions: [])
        #expect(try phoneB.sightings().count == 3)
        #expect(try phoneB.sightings().allSatisfy { $0.photoFileName.isEmpty })

        phoneB.sync.cloudTransport(didFetch: [photos[0]], deletions: [])
        let arrived = try #require(try phoneB.sighting(photos[0].id.id))
        #expect(phoneB.photoExists(for: arrived.id))
        #expect(try phoneB.sightings().filter { $0.photoFileName.isEmpty }.count == 2)
    }

    @Test func aPhotoThatArrivesBeforeItsSightingIsKept() async throws {
        let world = SyncWorld()
        let phoneA = try world.device("A"), phoneB = try world.device("B")
        try await phoneA.takeWalk(walkingMinutes: 10)
        await phoneA.syncNow()
        let changes = world.server.changes(since: 0)
        phoneB.sync.cloudTransport(didFetch: changes.modifications.filter { $0.id.type == .sightingPhoto }, deletions: [])
        phoneB.sync.cloudTransport(didFetch: changes.modifications.filter { $0.id.type != .sightingPhoto }, deletions: [])
        let sighting = try #require(try phoneB.sightings().first)
        #expect(phoneB.photoExists(for: sighting.id))
    }

    @Test func deletingASightingRemovesItEverywhere() async throws {
        let world = SyncWorld()
        let phoneA = try world.device("A"), phoneB = try world.device("B")
        let walk = try await phoneA.takeWalk(walkingMinutes: 10, sightings: 2)
        await phoneA.syncNow()
        await phoneB.syncNow()
        let doomed = try #require(try phoneA.sightings().first)
        let fileOnB = try #require(try phoneB.sighting(doomed.id)?.photoFileName)

        try phoneA.deleteSighting(doomed.id)
        await phoneA.syncNow()
        await phoneB.syncNow()

        // SIGHT-12: the record and the photo are gone from the other device and from iCloud.
        #expect(try phoneB.sighting(doomed.id) == nil)
        #expect(!FileManager.default.fileExists(atPath: phoneB.photos.url(for: fileOnB).path))
        #expect(world.server.record(CloudRecordID(.sighting, doomed.id)) == nil)
        #expect(world.server.record(CloudRecordID(.sightingPhoto, doomed.id)) == nil)
        // SIGHT-11: the Walk keeps its outcome.
        #expect(try phoneB.store.walk(id: walk.id)?.outcome == .completed)
        #expect(try phoneA.store.pendingChanges().isEmpty)
    }

    @Test func deletingASightingDuringTheWalkNeverReachesICloud() async throws {
        let world = SyncWorld()
        let phoneA = try world.device("A")
        try phoneA.controller.startWalk()
        let sighting = try await phoneA.controller.addSighting(photo: samplePhotoData(), capturedAt: world.clock.now)
        try phoneA.controller.deleteSighting(sighting)
        #expect(try phoneA.store.pendingChanges().isEmpty)
    }

    // MARK: Guardrails

    /// `DATA-01`, `PRIV-02`: sync uses the private database only, and SwiftData never mirrors the store to
    /// CloudKit by itself. Public-database and sharing APIs are checked in the built app by the guardrail script.
    @Test func onlyThePrivateDatabase() throws {
        #expect(CloudKitTransport.databaseScope == .private)
        let folder = FileManager.default.temporaryDirectory.appending(path: "TouchGrassStore-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        // `CloudKitDatabase` is not `Equatable`, so values are compared by their descriptions.
        let none = String(describing: ModelConfiguration.CloudKitDatabase.none)
        #expect(none != String(describing: ModelConfiguration.CloudKitDatabase.automatic))
        for store in [try WalkStore.inMemory(), try WalkStore.open(at: folder.appending(path: "TouchGrass.store"))] {
            #expect(!store.container.configurations.isEmpty)
            for configuration in store.container.configurations {
                #expect(String(describing: configuration.cloudKitDatabase) == none)
            }
        }
    }
}
