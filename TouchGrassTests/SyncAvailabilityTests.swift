import Foundation
import Testing
@testable import TouchGrass

/// iCloud unavailable states (M2-T5) and the first-launch restore (M2-T7).
@Suite("iCloud availability and restore", .serialized)
struct SyncAvailabilityTests {
    // MARK: Unavailable iCloud (M2-T5)

    @Test(arguments: [
        (CloudAccountStatus.noAccount, SyncUnavailableReason.noAccount),
        (.restricted, .restricted),
        (.temporarilyUnavailable, .temporarilyUnavailable),
    ])
    func everyFeatureWorksWithoutICloud(account: CloudAccountStatus, reason: SyncUnavailableReason) async throws {
        let world = SyncWorld()
        let phone = try world.device("A")
        phone.transport.account = account
        // OFF-03: Walks, Sightings, Lookalikes, and deletions all work on the device.
        let walk = try await phone.takeWalk(walkingMinutes: 10, sightings: 2)
        let sightings = try phone.sightings()
        try phone.setLookalike("teapot", of: sightings[0].id)
        try phone.deleteSighting(sightings[1].id)
        await phone.syncNow()
        #expect(try phone.store.walk(id: walk.id)?.outcome == .completed)
        #expect(try phone.sighting(sightings[0].id)?.lookalike == "teapot")
        #expect(phone.sync.status == .unavailable(reason))
        #expect(world.server.recordNames.isEmpty)

        // When iCloud comes back, everything goes up with no action by the Walker.
        phone.transport.account = .available
        await phone.syncNow()
        #expect(world.server.record(CloudRecordID(.walk, walk.id)) != nil)
        #expect(world.server.record(CloudRecordID(.sighting, sightings[0].id))?.fields[CloudField.lookalike] == .string("teapot"))
        #expect(world.server.record(CloudRecordID(.sighting, sightings[1].id)) == nil)
        #expect(phone.sync.status == .upToDate(lastSynced: world.clock.now))
    }

    @Test func fullICloudStorageKeepsDataOnThePhone() async throws {
        let world = SyncWorld()
        let phone = try world.device("A")
        world.server.quotaExceeded = true
        let walk = try await phone.takeWalk(walkingMinutes: 10)
        await phone.syncNow()
        #expect(phone.sync.status == .unavailable(.storageFull))
        #expect(phone.sync.pendingCount == 3)
        #expect(try phone.store.walk(id: walk.id) != nil)

        world.server.quotaExceeded = false
        await phone.syncNow()
        #expect(phone.sync.status == .upToDate(lastSynced: world.clock.now))
        #expect(phone.sync.pendingCount == 0)
    }

    @Test func noConnectionIsNotUnavailable() async throws {
        let world = SyncWorld()
        let phone = try world.device("A")
        phone.isOnline = false
        await phone.syncNow()
        #expect(phone.sync.status == .waitingForNetwork)
        #expect(!phone.sync.isNoticeShown) // being offline is normal (`OFF-01`), not sync stopping
    }

    @Test func theHomeNoticeShowsOnlyTheFirstTimeSyncStops() async throws {
        let world = SyncWorld()
        let phone = try world.device("A")
        await phone.syncNow()
        #expect(!phone.sync.isNoticeShown)

        phone.transport.account = .noAccount
        await phone.syncNow()
        #expect(phone.sync.isNoticeShown) // OFF-03
        phone.sync.dismissNotice()
        #expect(!phone.sync.isNoticeShown)

        phone.transport.account = .available
        await phone.syncNow()
        world.server.quotaExceeded = true
        try await phone.takeWalk(walkingMinutes: 10)
        await phone.syncNow()
        #expect(phone.sync.status == .unavailable(.storageFull))
        #expect(!phone.sync.isNoticeShown) // one time only

        try phone.relaunch()
        await phone.syncNow()
        #expect(!phone.sync.isNoticeShown)
    }

    @Test func aBuildWithoutICloudSaysSoAndNeverShowsTheNotice() async throws {
        let store = try WalkStore.inMemory()
        let defaults = UserDefaults(suiteName: "TouchGrassSync-\(UUID().uuidString)")!
        let sync = SyncCoordinator(store: store, photos: SightingPhotoStore(directory: FileManager.default.temporaryDirectory),
                                   transport: nil, defaults: defaults, sendDelay: nil)
        await sync.sceneDidBecomeActive()
        #expect(sync.status == .notConfigured)
        #expect(!sync.isNoticeShown)
        #expect(await sync.checkForExistingData() == .couldNotCheck)
    }

    // MARK: Restore (M2-T7)

    @Test func aReinstallBringsBackEveryWalkSightingAndLookalike() async throws {
        let world = SyncWorld()
        let phone = try world.device("A")
        for _ in 0..<3 {
            try await phone.takeWalk(walkingMinutes: 11, sightings: 2)
            world.clock.advance(minutes: 24 * 60)
        }
        try await phone.takeWalk(walkingMinutes: 3) // an Unfinished Walk
        for (index, sighting) in try phone.sightings().enumerated() where index.isMultiple(of: 2) {
            try phone.setLookalike("Lookalike \(index) 🐧", of: sighting.id)
        }
        await phone.syncNow()
        let walks = Set(try phone.store.allWalks().map(\.id))
        let lookalikes = Dictionary(uniqueKeysWithValues: try phone.sightings().map { ($0.id, $0.lookalike) })
        let walkedDays = try phone.store.walkedDays()

        try phone.reinstall()
        #expect(try phone.store.isEmpty())
        // ONB-06: the first launch finds the data well within 10 seconds.
        let started = ContinuousClock.now
        #expect(await phone.sync.checkForExistingData() == .found)
        #expect(ContinuousClock.now - started < .seconds(10))
        await phone.syncNow()

        // SYNC-08: every Walk, Sighting, Lookalike, and photo is back, and so are the Walked days.
        #expect(Set(try phone.store.allWalks().map(\.id)) == walks)
        #expect(Dictionary(uniqueKeysWithValues: try phone.sightings().map { ($0.id, $0.lookalike) }) == lookalikes)
        for sighting in try phone.sightings() { #expect(phone.photoExists(for: sighting.id)) }
        #expect(try phone.store.walkedDays() == walkedDays)
        #expect(try phone.store.pendingChanges().isEmpty) // restoring sends nothing back
    }

    @Test func aNewPhoneFindsNothingInAnEmptyICloud() async throws {
        let phone = try SyncWorld().device("A")
        #expect(await phone.sync.checkForExistingData() == .nothingFound)
    }

    @Test func aSignedOutPhoneCannotCheck() async throws {
        let phone = try SyncWorld().device("A")
        phone.transport.account = .noAccount
        #expect(await phone.sync.checkForExistingData() == .couldNotCheck)
        phone.transport.account = .available
        phone.isOnline = false
        #expect(await phone.sync.checkForExistingData() == .couldNotCheck)
    }

    @Test func theCheckGivesUpAtItsTimeLimitAndTheRestoreCarriesOn() async throws {
        let world = SyncWorld()
        let old = try world.device("old")
        try await old.takeWalk(walkingMinutes: 10)
        await old.syncNow()

        let phone = try world.device("new")
        phone.transport.fetchDelay = .milliseconds(800)
        #expect(await phone.sync.checkForExistingData(timeout: .milliseconds(200)) == .timedOut)
        // The fetch the check started keeps going and still brings the data.
        try await Task.sleep(for: .seconds(1))
        #expect(try phone.store.allWalks().count == 1)
    }
}
