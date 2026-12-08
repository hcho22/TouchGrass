import Foundation
import Testing
@testable import TouchGrass

/// "Delete all data" (`SET-05`, `OQ-28`, ADR 0007): every Walk, Sighting, Streak Freeze spend, Favourite Sighting pick,
/// the Plant, and the preferences leave this phone and the Walker's iCloud, and the app returns to its first launch,
/// following ADR 0005's rules for unsent changes and iCloud accounts.
@Suite("Delete all data", .serialized)
struct DeleteAllDataTests {
    private typealias R = ProgressRecords

    /// A phone with everything a Walker can have: Walks with Sightings and a Lookalike, a Favourite Sighting pick, a
    /// spent Streak Freeze, the Plant, and the preferences, all synced to a second phone.
    private func walkersPhones() async throws -> (SyncWorld, SyncDevice, SyncDevice) {
        let world = SyncWorld()
        let phoneA = try world.device("A"), phoneB = try world.device("B")
        try phoneA.store.completeOnboarding(plantName: "Fern", reminderMinutes: 8 * 60, date: R.date("2026-12-01"), at: world.clock.now)
        try await phoneA.walkDays(from: R.date("2026-12-01"), count: 7)
        let sighting = try #require(try phoneA.sightings().first)
        try phoneA.setLookalike("grumpy penguin", of: sighting.id)
        try phoneA.store.chooseFavourite(sighting, on: R.date("2026-12-07"), at: world.clock.now)
        try phoneA.controller.spendStreakFreeze(on: R.date("2026-12-09"))
        await phoneA.syncNow()
        await phoneB.syncNow()
        #expect(try phoneB.store.allWalks().count == 7)
        #expect(!world.server.recordNames.isEmpty)
        return (world, phoneA, phoneB)
    }

    private func eraser(for phone: SyncDevice, onboarding: Onboarding? = nil) -> (DataEraser, Onboarding) {
        let defaults = UserDefaults(suiteName: "TouchGrassErase-\(UUID().uuidString)")!
        let onboarding = onboarding ?? {
            let made = Onboarding(store: phone.store, defaults: defaults)
            return made
        }()
        return (DataEraser(controller: phone.controller, sync: phone.sync, scheduler: phone.scheduler, photoSaver: phone.photoSaver,
                           onboarding: onboarding, defaults: defaults), onboarding)
    }

    private func expectEmpty(_ phone: SyncDevice) throws {
        #expect(try phone.store.isEmpty())
        #expect(try phone.store.allWalks().isEmpty)
        #expect(try phone.store.allSightings().isEmpty)
        #expect(try phone.store.plants().isEmpty)
        #expect(try phone.store.preferences() == nil)
        #expect(try phone.store.streakFreezeSpends().isEmpty)
        #expect(try phone.store.favouriteSightings().isEmpty)
        #expect(phone.controller.walkerProgress().growth == 0)
    }

    @Test func everythingLeavesThisPhoneAndICloudAndTheAppStartsOver() async throws {
        let (_, phoneA, phoneB) = try await walkersPhones()
        let photoURLs = try phoneA.sightings().map { phoneA.photos.url(for: $0.photoFileName) }
        #expect(await phoneA.photoSaver.setAutoSave(true) == .granted)
        phoneA.scheduler.reschedule()
        await phoneA.scheduler.settle()
        #expect(!phoneA.notifications.pending.isEmpty)
        let (eraser, onboarding) = eraser(for: phoneA)
        onboarding.skipForDebug()

        try await eraser.eraseEverything()
        await phoneA.syncNow()

        try expectEmpty(phoneA)
        for url in photoURLs { #expect(!FileManager.default.fileExists(atPath: url.path)) }
        #expect(phoneA.notifications.pending.isEmpty)
        #expect(!phoneA.photoSaver.isAutoSaveOn)
        #expect(onboarding.step == .welcome) // back to the first launch
        #expect(phoneA.transport.server.recordNames.isEmpty) // and gone from iCloud
        #expect(try phoneA.store.pendingChanges().isEmpty)

        // The other phone on the same iCloud loses them too, like any deletion (SIGHT-12).
        await phoneB.syncNow()
        try expectEmpty(phoneB)
    }

    @Test func recordsAnotherPhoneSentSinceTheLastSyncAreDeletedToo() async throws {
        let (world, phoneA, phoneB) = try await walkersPhones()
        world.clock.now = R.at("2026-12-10")
        let late = try await phoneB.takeWalk(walkingMinutes: 12)
        await phoneB.syncNow()
        #expect(world.server.record(CloudRecordID(.walk, late.id)) != nil)

        try await eraser(for: phoneA).0.eraseEverything()
        await phoneA.syncNow()
        #expect(world.server.recordNames.isEmpty)
    }

    @Test func offlineTheDeletionWaitsAndAFetchNeverBringsAnythingBack() async throws {
        let (world, phoneA, _) = try await walkersPhones()
        let before = world.server.recordNames
        phoneA.isOnline = false
        try await eraser(for: phoneA).0.eraseEverything()
        try expectEmpty(phoneA)
        #expect(world.server.recordNames == before)
        #expect(try phoneA.store.pendingChanges().allSatisfy { if case .delete = $0 { true } else { false } })

        phoneA.isOnline = true
        await phoneA.syncNow() // fetches first, then sends the deletions
        try expectEmpty(phoneA)
        #expect(world.server.recordNames.isEmpty)
    }

    @Test func anUnsentEditOnAnotherPhoneLosesToTheDeletion() async throws {
        let (world, phoneA, phoneB) = try await walkersPhones()
        let sighting = try #require(try phoneB.sightings().first)
        phoneB.isOnline = false
        world.clock.advance(minutes: 5)
        try phoneB.setLookalike("sleepy dragon", of: sighting.id)

        try await eraser(for: phoneA).0.eraseEverything()
        await phoneA.syncNow()
        phoneB.isOnline = true
        await phoneB.syncNow()
        #expect(try phoneB.sighting(sighting.id) == nil) // SYNC-03: a deletion wins over a concurrent edit
        #expect(world.server.record(CloudRecordID(.sighting, sighting.id)) == nil)
    }

    @Test func onboardingAgainAfterwardsSyncsTheNewPlantAndPreferences() async throws {
        let (world, phoneA, phoneB) = try await walkersPhones()
        phoneA.isOnline = false
        let (eraser, onboarding) = eraser(for: phoneA)
        try await eraser.eraseEverything()

        // The Walker onboards again before the deletion has reached iCloud.
        world.clock.now = R.at("2026-12-12")
        await onboarding.runRestoreCheck(phoneA.sync)
        #expect(onboarding.restoreResult == .couldNotCheck)
        onboarding.continueFromWelcome()
        #expect(onboarding.step == .namePlant)
        onboarding.plantName = "Basil"
        onboarding.submitPlantName()
        onboarding.reminderMinutes = 9 * 60
        await onboarding.submitReminder(phoneA.scheduler)
        try onboarding.finish(store: phoneA.store, now: world.clock.now, timeZone: R.london)

        phoneA.isOnline = true
        await phoneA.syncNow()
        await phoneA.syncNow()
        await phoneB.syncNow()
        for phone in [phoneA, phoneB] {
            #expect(try phone.store.plants().map(\.name) == ["Basil"])
            #expect(try phone.store.reminderSettings() == ReminderSettings(minutes: 9 * 60, isEnabled: true))
            #expect(try phone.store.preferences()?.onboardingDate == "2026-12-12")
            #expect(try phone.store.allWalks().isEmpty)
        }
        #expect(world.server.record(CloudRecordID(.preferences, StableID.preferences)) != nil)
    }

    @Test func aWalkInProgressIsDeletedAndForgotten() async throws {
        let (world, phoneA, _) = try await walkersPhones()
        world.clock.now = R.at("2026-12-10")
        try phoneA.controller.startWalk()
        #expect(phoneA.controller.activeWalk != nil)
        try await eraser(for: phoneA).0.eraseEverything()
        #expect(phoneA.controller.activeWalk == nil)
        #expect(phoneA.controller.finishedWalk == nil)
        #expect(try phoneA.store.inProgressWalk() == nil)
        #expect(phoneA.notifications.pending.isEmpty) // its nudge too
    }

    // MARK: ADR 0005: accounts

    @Test func anotherAccountsHiddenRecordsAreLeftAlone() async throws {
        let (world, phoneA, _) = try await walkersPhones()
        let serverB = FakeCloudServer()
        let otherB = try SyncDevice("otherB", server: serverB, clock: world.clock, accountID: "walkerB")
        let walkB = try await otherB.takeWalk(walkingMinutes: 12)
        await otherB.syncNow()
        // The phone switches to account B, deletes all of B's data, and switches back to A.
        phoneA.transport.signIn(to: serverB, as: "walkerB")
        await phoneA.syncNow()
        #expect(try phoneA.store.allWalks().map(\.id) == [walkB.id])
        try await eraser(for: phoneA).0.eraseEverything()
        await phoneA.syncNow()
        #expect(serverB.recordNames.isEmpty)
        #expect(!world.server.recordNames.isEmpty) // account A's iCloud is untouched

        phoneA.transport.signIn(to: world.server, as: "walker")
        await phoneA.syncNow()
        #expect(try phoneA.store.allWalks().count == 7) // account A's records were never this Walker's to delete
        #expect(phoneA.controller.plantName() == "Fern")
    }

    @Test func deletionsWaitForTheirAccountWhenTheAccountChangesBeforeTheyAreSent() async throws {
        let (world, phoneA, _) = try await walkersPhones()
        let serverB = FakeCloudServer()
        let before = world.server.recordNames
        phoneA.isOnline = false
        try await eraser(for: phoneA).0.eraseEverything()
        phoneA.isOnline = true
        phoneA.transport.signIn(to: serverB, as: "walkerB")
        await phoneA.syncNow()
        #expect(serverB.recordNames.isEmpty) // no deletion goes to the wrong account
        #expect(world.server.recordNames == before)

        phoneA.transport.signIn(to: world.server, as: "walker")
        await phoneA.syncNow()
        #expect(world.server.recordNames.isEmpty)
        #expect(try phoneA.store.isEmpty())
    }

    @Test func aPhoneThatNeverSignedInHasNothingToDeleteFromICloud() async throws {
        let world = SyncWorld()
        let phone = try world.device("A")
        phone.transport.signOut()
        try phone.store.completeOnboarding(plantName: "Fern", reminderMinutes: 8 * 60, date: R.date("2026-12-01"), at: world.clock.now)
        try await phone.takeWalk(walkingMinutes: 10)
        #expect(try !phone.store.pendingChanges().isEmpty)
        try await eraser(for: phone).0.eraseEverything()
        try expectEmpty(phone)
        #expect(try phone.store.pendingChanges().isEmpty)
        #expect(try phone.store.recordStates().isEmpty)
    }
}
