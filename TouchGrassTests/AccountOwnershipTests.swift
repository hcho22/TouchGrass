import Foundation
import Testing
@testable import TouchGrass

/// Every record belongs to one iCloud account: the first sign-in claims what was recorded before it, and another
/// account never sees or receives the previous account's records, which stay on the phone until it returns.
@Suite("Account ownership", .serialized)
struct AccountOwnershipTests {
    @Test func theFirstSignInUploadsWhatWasRecordedBefore() async throws {
        let world = SyncWorld()
        let phone = try world.device("phone")
        phone.transport.signOut()
        let walk = try await phone.takeWalk(walkingMinutes: 10)
        await phone.syncNow()
        #expect(world.server.recordNames.isEmpty)
        #expect(phone.sync.syncingAccount == nil)

        phone.transport.signIn(to: world.server, as: "walker")
        await phone.syncNow()
        #expect(phone.sync.syncingAccount == "walker")
        #expect(world.server.recordNames.count == 3) // the Walk, its Sighting, and the photo
        #expect(world.server.record(CloudRecordID(.walk, walk.id)) != nil)
        #expect(try phone.store.pendingChanges().isEmpty)
        #expect(try phone.store.allWalks().map(\.id) == [walk.id])
    }

    @Test func signingBackInToTheSameAccountSendsOnlyWhatChanged() async throws {
        let world = SyncWorld()
        let phone = try world.device("phone")
        let before = try await phone.takeWalk(walkingMinutes: 10)
        await phone.syncNow()
        let photoID = try CloudRecordID(.sightingPhoto, #require(try phone.sightings().first).id)

        phone.transport.signOut()
        let during = try await phone.takeWalk(walkingMinutes: 12)
        await phone.syncNow()
        #expect(world.server.record(CloudRecordID(.walk, during.id)) == nil)
        #expect(Set(try phone.store.allWalks().map(\.id)) == [before.id, during.id])

        phone.transport.signIn(to: world.server, as: "walker")
        await phone.syncNow()
        #expect(world.server.record(CloudRecordID(.walk, during.id)) != nil)
        #expect(world.server.recordNames.count == 6)
        #expect(world.server.assetUploads(photoID) == 1) // nothing already in iCloud is sent again
        #expect(Set(try phone.store.allWalks().map(\.id)) == [before.id, during.id])
        #expect(try phone.store.pendingChanges().isEmpty)
    }

    @Test func switchingAccountsHidesThePreviousAccountsDataAndNeverUploadsIt() async throws {
        let world = SyncWorld()
        let serverB = FakeCloudServer()
        let phone = try world.device("phone")
        let walkA = try await phone.takeWalk(walkingMinutes: 10, sightings: 2)
        await phone.syncNow()
        let photosA = try phone.sightings().map { phone.photos.url(for: $0.photoFileName) }
        try phone.store.createPlant(named: "Fern", at: world.clock.now)
        let otherB = try SyncDevice("otherB", server: serverB, clock: world.clock, accountID: "walkerB")
        let walkB = try await otherB.takeWalk(walkingMinutes: 12)
        await otherB.syncNow()
        let recordsB = serverB.recordNames

        phone.transport.signIn(to: serverB, as: "walkerB")
        await phone.syncNow()

        #expect(try phone.store.allWalks().map(\.id) == [walkB.id])
        #expect(try phone.sightings().map(\.walkID) == [walkB.id])
        #expect(try phone.store.plants().isEmpty)
        #expect(try phone.store.walkedDays() == otherB.store.walkedDays())
        #expect(serverB.recordNames == recordsB)
        #expect(world.server.record(CloudRecordID(.walk, walkA.id)) != nil)
        // Nothing of account A is deleted from the phone.
        for url in photosA { #expect(FileManager.default.fileExists(atPath: url.path)) }

        // The choice survives a relaunch, before sync runs again.
        try phone.relaunch()
        #expect(try phone.store.allWalks().map(\.id) == [walkB.id])
    }

    @Test func switchingAccountsShowsTheNewAccountsProgressAtOnce() async throws {
        let world = SyncWorld()
        let serverB = FakeCloudServer()
        let phone = try world.device("phone")
        try await phone.walkDays(from: ProgressRecords.date("2026-12-01"), count: 9)
        await phone.syncNow()
        #expect(phone.controller.walkerProgress().streak == 9)
        #expect(phone.controller.walkedDays().walkedDays.count == 9)

        phone.transport.signIn(to: serverB, as: "walkerB")
        await phone.syncNow()
        #expect(phone.store.account == "walkerB")
        #expect(phone.controller.walkerProgress().streak == 0)
        #expect(phone.controller.walkerProgress().walkedDays.isEmpty)
        #expect(phone.controller.walkedDays().walkedDays.isEmpty)

        phone.transport.signIn(to: world.server, as: "walker")
        await phone.syncNow()
        #expect(phone.controller.walkerProgress().streak == 9)
        #expect(phone.controller.walkedDays().walkedDays.count == 9)
    }

    @Test func returningToTheFirstAccountRestoresItsDataAndSendsItsPendingChanges() async throws {
        let world = SyncWorld()
        let serverB = FakeCloudServer()
        let phone = try world.device("phone")
        let walkA = try await phone.takeWalk(walkingMinutes: 10)
        await phone.syncNow()
        let sighting = try #require(try phone.sightings().first)
        let otherB = try SyncDevice("otherB", server: serverB, clock: world.clock, accountID: "walkerB")
        let walkB = try await otherB.takeWalk(walkingMinutes: 12)
        await otherB.syncNow()
        let recordsB = serverB.recordNames

        // Account A's changes are still waiting when the phone switches to account B.
        phone.isOnline = false
        try phone.setLookalike("grumpy penguin", of: sighting.id)
        let offlineWalkA = try await phone.takeWalk(walkingMinutes: 11)
        #expect(phone.sync.pendingCount == 4)
        phone.isOnline = true
        phone.transport.signIn(to: serverB, as: "walkerB")
        await phone.syncNow()
        #expect(serverB.recordNames == recordsB)
        #expect(phone.sync.pendingCount == 0)
        #expect(try phone.store.allWalks().map(\.id) == [walkB.id])

        phone.transport.signIn(to: world.server, as: "walker")
        await phone.syncNow()
        #expect(Set(try phone.store.allWalks().map(\.id)) == [walkA.id, offlineWalkA.id])
        #expect(try phone.sighting(sighting.id)?.lookalike == "grumpy penguin")
        #expect(world.server.record(CloudRecordID(.sighting, sighting.id))?.fields[CloudField.lookalike] == .string("grumpy penguin"))
        #expect(world.server.record(CloudRecordID(.walk, offlineWalkA.id)) != nil)
        #expect(serverB.recordNames == recordsB)
        #expect(try phone.store.pendingChanges().isEmpty)
    }

    @Test func aResetForTheAlreadyAdoptedAccountHandsItsPendingChangesBack() async throws {
        let world = SyncWorld()
        let phone = try world.device("phone")
        try await phone.takeWalk(walkingMinutes: 10)
        await phone.syncNow()
        let sighting = try #require(try phone.sightings().first)
        phone.isOnline = false
        try phone.setLookalike("grumpy penguin", of: sighting.id)
        await phone.syncNow()
        #expect(phone.sync.syncingAccount == "walker")

        // The engine notices the account only after the app adopted it, and forgets its pending changes.
        phone.transport.signIn(to: world.server, as: "walker")
        phone.isOnline = true
        await phone.syncNow()
        #expect(world.server.record(CloudRecordID(.sighting, sighting.id))?.fields[CloudField.lookalike] == .string("grumpy penguin"))
        #expect(try phone.store.pendingChanges().isEmpty)
    }

    @Test func aSightingSavedAfterASwitchStaysWithItsWalksAccount() async throws {
        let world = SyncWorld()
        let serverB = FakeCloudServer()
        let phone = try world.device("phone")
        await phone.syncNow()
        try phone.controller.startWalk()
        let walk = try #require(phone.controller.activeWalk)
        phone.motion.storedRecords = [MotionRecord(start: walk.startTime, kinds: .walking, confidence: .high)]

        // The capture was taken under account A; its save lands after the switch to account B.
        phone.transport.signIn(to: serverB, as: "walkerB")
        let fileName = try phone.photos.save(samplePhotoData(), id: UUID())
        let sighting = try phone.store.addSighting(id: UUID(), toWalk: walk, capturedAt: world.clock.now, photoFileName: fileName)
        #expect(sighting.account == "walker")
        #expect(try phone.sightings().isEmpty)
        #expect(phone.sync.pendingCount == 0)

        phone.transport.signIn(to: world.server, as: "walker")
        #expect(phone.controller.sightings.map(\.id) == [sighting.id])
        world.clock.advance(minutes: 11)
        await phone.controller.finish()
        await phone.syncNow()
        #expect(world.server.record(CloudRecordID(.sighting, sighting.id)) != nil)
        #expect(world.server.record(CloudRecordID(.sightingPhoto, sighting.id)) != nil)
        #expect(serverB.recordNames.isEmpty)
    }

    @Test func anAutomaticEndAfterASwitchStaysWithTheWalksAccount() async throws {
        let world = SyncWorld()
        let serverB = FakeCloudServer()
        let phone = try world.device("phone")
        await phone.syncNow()
        try phone.controller.startWalk()
        let walk = try #require(phone.controller.activeWalk)
        phone.motion.storedRecords = [MotionRecord(start: walk.startTime, kinds: .walking, confidence: .high)]
        let sighting = try await phone.controller.addSighting(photo: samplePhotoData(), capturedAt: world.clock.now)

        // The Walk ends itself just after the switch to account B, through a reference taken before it.
        phone.transport.signIn(to: serverB, as: "walkerB")
        world.clock.advance(minutes: 12)
        try phone.store.end(walk, at: world.clock.now, reason: .noWalkingMotion, walkingSeconds: 660, outcome: .completed)
        await phone.syncNow()
        #expect(serverB.recordNames.isEmpty)
        #expect(phone.sync.pendingCount == 0)
        #expect(phone.transport.pending.isEmpty)

        phone.transport.signIn(to: world.server, as: "walker")
        await phone.syncNow()
        #expect(world.server.record(CloudRecordID(.walk, walk.id))?.fields[CloudField.outcome] == .string(WalkOutcome.completed.rawValue))
        #expect(world.server.record(CloudRecordID(.sighting, sighting.id)) != nil)
        #expect(world.server.record(CloudRecordID(.sightingPhoto, sighting.id)) != nil)
        #expect(serverB.recordNames.isEmpty)
        #expect(try phone.store.pendingChanges().isEmpty)
    }

    @Test func aWalkInProgressStaysWithItsAccountAndNeverReachesAnother() async throws {
        let world = SyncWorld()
        let serverB = FakeCloudServer()
        let phone = try world.device("phone")
        await phone.syncNow()
        try phone.controller.startWalk()
        let walk = try #require(phone.controller.activeWalk)
        phone.motion.storedRecords = [MotionRecord(start: walk.startTime, kinds: .walking, confidence: .high)]
        try await phone.controller.addSighting(photo: samplePhotoData(), capturedAt: world.clock.now)

        phone.transport.signIn(to: serverB, as: "walkerB")
        #expect(phone.controller.activeWalk == nil)
        #expect(try phone.store.inProgressWalk() == nil)
        #expect(try phone.sightings().isEmpty)
        world.clock.advance(minutes: 11)
        await phone.syncNow()
        #expect(serverB.recordNames.isEmpty)

        phone.transport.signIn(to: world.server, as: "walker")
        #expect(phone.controller.activeWalk?.id == walk.id)
        #expect(phone.controller.sightings.count == 1)
        await phone.controller.finish()
        await phone.syncNow()
        #expect(world.server.record(CloudRecordID(.walk, walk.id)) != nil)
        #expect(world.server.recordNames.count == 3)
        #expect(serverB.recordNames.isEmpty)
    }
}
