import Foundation
import Testing
@testable import TouchGrass

/// Merge rules for concurrent changes on two devices, in every order the devices can reconnect in (M2-T4).
@Suite("Conflict resolution", .serialized)
struct ConflictTests {
    /// Two devices that both have one synced Walk with one Sighting, then go offline.
    private func twoOfflinePhonesSharingASighting() async throws -> (SyncWorld, SyncDevice, SyncDevice, UUID) {
        let world = SyncWorld()
        let phoneA = try world.device("A"), phoneB = try world.device("B")
        try await phoneA.takeWalk(walkingMinutes: 10)
        await phoneA.syncNow()
        await phoneB.syncNow()
        let id = try #require(try phoneB.sightings().first?.id)
        phoneA.isOnline = false
        phoneB.isOnline = false
        return (world, phoneA, phoneB, id)
    }

    private func reconnect(_ first: SyncDevice, then second: SyncDevice) async {
        first.isOnline = true
        second.isOnline = true
        await first.syncNow()
        await second.syncNow()
        await first.syncNow()
    }

    @Test(arguments: [false, true])
    func concurrentLookalikeEditsKeepTheMostRecent(laterDeviceSyncsFirst: Bool) async throws {
        let (world, phoneA, phoneB, id) = try await twoOfflinePhonesSharingASighting()
        try phoneA.setLookalike("sleepy dragon", of: id)
        world.clock.advance(minutes: 2)
        try phoneB.setLookalike("grumpy penguin", of: id) // the more recent edit

        if laterDeviceSyncsFirst {
            await reconnect(phoneB, then: phoneA)
        } else {
            await reconnect(phoneA, then: phoneB)
        }
        // SYNC-03, SYNC-01: both phones agree on the most recent edit without asking.
        #expect(try phoneA.sighting(id)?.lookalike == "grumpy penguin")
        #expect(try phoneB.sighting(id)?.lookalike == "grumpy penguin")
        #expect(world.server.record(CloudRecordID(.sighting, id))?.fields[CloudField.lookalike] == .string("grumpy penguin"))
        #expect(try phoneA.store.pendingChanges().isEmpty && phoneB.store.pendingChanges().isEmpty)
    }

    @Test(arguments: [false, true])
    func aDeletionWinsOverAConcurrentEdit(deleterSyncsFirst: Bool) async throws {
        let (world, phoneA, phoneB, id) = try await twoOfflinePhonesSharingASighting()
        try phoneA.deleteSighting(id)
        world.clock.advance(minutes: 2)
        try phoneB.setLookalike("edited after the deletion", of: id)

        if deleterSyncsFirst {
            await reconnect(phoneA, then: phoneB)
        } else {
            await reconnect(phoneB, then: phoneA)
        }
        // SYNC-03: the Sighting is gone everywhere, whichever device reconnects first.
        #expect(try phoneA.sighting(id) == nil)
        #expect(try phoneB.sighting(id) == nil)
        #expect(!phoneB.photoExists(for: id))
        #expect(world.server.record(CloudRecordID(.sighting, id)) == nil)
        #expect(world.server.record(CloudRecordID(.sightingPhoto, id)) == nil)
        #expect(try phoneA.store.pendingChanges().isEmpty && phoneB.store.pendingChanges().isEmpty)
    }

    @Test func aFetchedEditNeverBringsBackALocallyDeletedSighting() async throws {
        let (world, phoneA, phoneB, id) = try await twoOfflinePhonesSharingASighting()
        try phoneB.setLookalike("edited first", of: id)
        phoneB.isOnline = true
        await phoneB.syncNow()
        world.clock.advance(minutes: 1)
        try phoneA.deleteSighting(id)
        phoneA.isOnline = true
        // Phone A fetches B's edit before its own deletion goes out.
        try await phoneA.transport.fetchChanges()
        #expect(try phoneA.sighting(id) == nil)
        await phoneA.syncNow()
        await phoneB.syncNow()
        #expect(try phoneB.sighting(id) == nil)
    }

    @Test(arguments: [false, true])
    func theFavouriteSightingKeepsTheMostRecentChoice(laterDeviceSyncsFirst: Bool) async throws {
        let world = SyncWorld()
        let phoneA = try world.device("A"), phoneB = try world.device("B")
        try await phoneA.takeWalk(walkingMinutes: 10, sightings: 2)
        await phoneA.syncNow()
        await phoneB.syncNow()
        let date = LocalDate(year: 2026, month: 12, day: 1)
        let sightings = try phoneA.sightings()
        phoneA.isOnline = false
        phoneB.isOnline = false
        try phoneA.store.chooseFavourite(sightings[0], on: date, at: world.clock.now)
        world.clock.advance(minutes: 1)
        try phoneB.store.chooseFavourite(try #require(try phoneB.sighting(sightings[1].id)), on: date, at: world.clock.now)

        await laterDeviceSyncsFirst ? reconnect(phoneB, then: phoneA) : reconnect(phoneA, then: phoneB)
        // SYNC-04
        #expect(try phoneA.store.favouriteSighting(on: date)?.sightingID == sightings[1].id)
        #expect(try phoneB.store.favouriteSighting(on: date)?.sightingID == sightings[1].id)
        #expect(try phoneA.store.favouriteSightings().count == 1)
    }

    @Test(arguments: [false, true])
    func thePlantNameKeepsTheMostRecentRename(laterDeviceSyncsFirst: Bool) async throws {
        let world = SyncWorld()
        let phoneA = try world.device("A"), phoneB = try world.device("B")
        try phoneA.store.createPlant(named: "Fern", at: world.clock.now)
        await phoneA.syncNow()
        await phoneB.syncNow()
        phoneA.isOnline = false
        phoneB.isOnline = false
        world.clock.advance(minutes: 1)
        try phoneB.store.renamePlant(try #require(try phoneB.store.plants().first), to: "Moss", at: world.clock.now)
        world.clock.advance(minutes: 1)
        try phoneA.store.renamePlant(try #require(try phoneA.store.plants().first), to: "Basil", at: world.clock.now)

        await laterDeviceSyncsFirst ? reconnect(phoneA, then: phoneB) : reconnect(phoneB, then: phoneA)
        // SYNC-04
        #expect(try phoneA.store.plants().map(\.name) == ["Basil"])
        #expect(try phoneB.store.plants().map(\.name) == ["Basil"])
    }

    @Test func eachPreferenceKeepsItsOwnMostRecentChange() async throws {
        let world = SyncWorld()
        let phoneA = try world.device("A"), phoneB = try world.device("B")
        phoneA.isOnline = false
        phoneB.isOnline = false
        // Both phones create the one Preferences record while offline, and change different preferences.
        try phoneA.store.updatePreferences(at: world.clock.now) {
            $0.reminderMinutes = 8 * 60
            $0.reminderMinutesEditedAt = world.clock.now
            $0.onboardingDate = "2026-12-01"
        }
        world.clock.advance(minutes: 1)
        try phoneB.store.updatePreferences(at: world.clock.now) {
            $0.doesNotWalkOnFoot = true
            $0.doesNotWalkOnFootEditedAt = world.clock.now
            $0.onboardingDate = "2026-12-05"
        }
        world.clock.advance(minutes: 1)
        try phoneB.store.updatePreferences(at: world.clock.now) {
            $0.reminderMinutes = 9 * 60
            $0.reminderMinutesEditedAt = world.clock.now
        }

        await reconnect(phoneB, then: phoneA)
        for phone in [phoneA, phoneB] {
            let preferences = try #require(try phone.store.preferences())
            #expect(preferences.reminderMinutes == 9 * 60) // SYNC-04: the most recent change
            #expect(preferences.doesNotWalkOnFoot)
            #expect(preferences.onboardingDate == "2026-12-01") // ONB-08: the first device's date
        }
    }

    @Test(arguments: [false, true])
    func twoPlantsBecomeTheOneCreatedFirst(secondPlantSyncsFirst: Bool) async throws {
        let world = SyncWorld()
        let phoneA = try world.device("A"), phoneB = try world.device("B")
        phoneA.isOnline = false
        phoneB.isOnline = false
        let first = try phoneA.store.createPlant(named: "Fern", at: world.clock.now)
        world.clock.advance(minutes: 5)
        try phoneB.store.createPlant(named: "Moss", at: world.clock.now)
        try await phoneB.takeWalk(walkingMinutes: 10)

        await secondPlantSyncsFirst ? reconnect(phoneB, then: phoneA) : reconnect(phoneA, then: phoneB)
        await phoneB.syncNow()
        // SYNC-05: the Plant created first stays, with its name, and nothing else is lost.
        for phone in [phoneA, phoneB] {
            #expect(try phone.store.plants().map(\.id) == [first.id])
            #expect(try phone.store.plants().map(\.name) == ["Fern"])
            #expect(try phone.store.walkedDays().count == 1)
        }
        #expect(world.server.recordNames.filter { $0.hasPrefix("Plant.") } == [CloudRecordID(.plant, first.id).recordName])
    }

    @Test func derivedValuesAreRecomputedAfterEveryMerge() async throws {
        let world = SyncWorld()
        let phoneA = try world.device("A"), phoneB = try world.device("B")
        phoneA.isOnline = false
        phoneB.isOnline = false
        try await phoneA.takeWalk(walkingMinutes: 12)                  // 1 December, completed
        world.clock.advance(minutes: 24 * 60)
        try await phoneB.takeWalk(walkingMinutes: 4)                   // 2 December, unfinished
        world.clock.advance(minutes: 24 * 60)
        try await phoneB.takeWalk(walkingMinutes: 11)                  // 3 December, completed
        #expect(try phoneA.store.walkedDays().count == 1)

        await reconnect(phoneA, then: phoneB)
        // SYNC-07: Walked days come only from the merged Walk records, so both phones agree.
        let expected: Set = [LocalDate(year: 2026, month: 12, day: 1), LocalDate(year: 2026, month: 12, day: 3)]
        #expect(try phoneA.store.walkedDays() == expected)
        #expect(try phoneB.store.walkedDays() == expected)
    }

    @Test func aDeletedZoneIsFilledAgainAndNothingLocalIsLost() async throws {
        let world = SyncWorld()
        let phoneA = try world.device("A"), phoneB = try world.device("B")
        try await phoneA.takeWalk(walkingMinutes: 10)
        await phoneA.syncNow()
        await phoneB.syncNow()
        world.server.deleteZone()
        await phoneA.syncNow()
        await phoneA.syncNow()
        // REL-02: the Walker's data stays on the phone and goes back up.
        #expect(try phoneA.store.allWalks().count == 1)
        #expect(try phoneA.sightings().count == 1)
        #expect(world.server.recordNames.count == 3)
        await phoneB.syncNow()
        #expect(try phoneB.store.allWalks().count == 1)
    }

    // MARK: Pure rules

    @Test func mostRecentIsTheSameWhicheverSideIsLocal() {
        let early = MergeRules.Stamped(value: "a", editedAt: Date(timeIntervalSince1970: 10))
        let late = MergeRules.Stamped(value: "b", editedAt: Date(timeIntervalSince1970: 20))
        #expect(MergeRules.mostRecent(early, late) == late)
        #expect(MergeRules.mostRecent(late, early) == late)
        // A tie, down to iCloud's millisecond, is broken by the value, the same way on both devices.
        let tieA = MergeRules.Stamped(value: "a", editedAt: Date(timeIntervalSince1970: 30))
        let tieB = MergeRules.Stamped(value: "b", editedAt: Date(timeIntervalSince1970: 30.0004))
        #expect(MergeRules.mostRecent(tieA, tieB).value == "b")
        #expect(MergeRules.mostRecent(tieB, tieA).value == "b")
        let undated = MergeRules.Stamped(value: "z", editedAt: nil)
        #expect(MergeRules.mostRecent(undated, early) == early)
    }

    @Test func thePlantCreatedFirstIsKept() {
        let a = UUID(), b = UUID()
        #expect(MergeRules.plantToKeep([(a, Date(timeIntervalSince1970: 20)), (b, Date(timeIntervalSince1970: 10))]) == b)
        let tie = Date(timeIntervalSince1970: 5)
        let smaller = min(a.uuidString, b.uuidString)
        #expect(MergeRules.plantToKeep([(a, tie), (b, tie)])?.uuidString == smaller)
    }

    @Test func valuesMatchAfterTheRoundTripThroughICloud() {
        #expect(CloudValue.date(Date(timeIntervalSince1970: 1.0001)).matches(.date(Date(timeIntervalSince1970: 1))))
        #expect(!CloudValue.date(Date(timeIntervalSince1970: 1.01)).matches(.date(Date(timeIntervalSince1970: 1))))
        #expect(CloudValue.bool(true).matches(.int(1)))
        #expect(CloudValue.double(600).matches(.int(600)))
        #expect(!CloudValue.string("a").matches(nil))
    }
}
