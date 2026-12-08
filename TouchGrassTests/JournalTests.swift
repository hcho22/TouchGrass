import Foundation
import Testing
@testable import TouchGrass

/// The Journal grid's data and the Lookalike field (M2-T6).
@Suite("Journal", .serialized)
struct JournalTests {
    @Test func lookalikesAreTrimmedCappedAndAcceptAnything() {
        // SIGHT-08
        #expect(Lookalike.normalized("  grumpy penguin \n") == "grumpy penguin")
        #expect(Lookalike.normalized("   ") == "")
        #expect(Lookalike.normalized("🐧🐧") == "🐧🐧")
        let family = "👨‍👩‍👧‍👦"
        #expect(Lookalike.normalized(String(repeating: family, count: 90)).count == 80)
        #expect(Lookalike.normalized(String(repeating: family, count: 90)) == String(repeating: family, count: 80))
        #expect(Lookalike.capped(String(repeating: "a", count: 81)).count == 80)
        #expect(Lookalike.capped("trailing space ") == "trailing space ") // typing a space keeps working
        #expect(Lookalike.normalized("Ünïcødé & ünusual: 你好 ✨") == "Ünïcødé & ünusual: 你好 ✨")
    }

    @Test func theGridListsEverySightingNewestFirst() async throws {
        let world = SyncWorld()
        let phone = try world.device("A")
        let completed = try await phone.takeWalk(walkingMinutes: 12, sightings: 2)
        world.clock.advance(minutes: 60)
        let unfinished = try await phone.takeWalk(walkingMinutes: 3, sightings: 1)
        let sightings = try phone.store.allSightings()
        // JRNL-04: newest first, including the Unfinished Walk's Sighting.
        #expect(sightings.map(\.walkID) == [unfinished.id, completed.id, completed.id])
        #expect(sightings.map(\.capturedAt) == sightings.map(\.capturedAt).sorted(by: >))
        #expect(try phone.store.walk(id: unfinished.id)?.outcome == .unfinished)
    }

    @Test func aLookalikeCanBeSetChangedAndClearedAfterTheWalk() async throws {
        let world = SyncWorld()
        let phone = try world.device("A")
        try await phone.takeWalk(walkingMinutes: 10)
        let sighting = try #require(try phone.sightings().first)
        // SIGHT-07: days later is fine.
        world.clock.advance(minutes: 3 * 24 * 60)
        #expect(try phone.store.setLookalike("  a dragon 🐉 ", of: sighting, at: world.clock.now) == "a dragon 🐉")
        #expect(sighting.lookalike == "a dragon 🐉")
        #expect(sighting.lookalikeEditedAt == world.clock.now)
        #expect(try phone.store.pendingChanges().contains(.save(CloudRecordID(.sighting, sighting.id))))
        try phone.store.setLookalike("", of: sighting, at: world.clock.now)
        #expect(sighting.lookalike == "")
        try phone.relaunch()
        #expect(try phone.sighting(sighting.id)?.lookalike == "")
    }

    @Test func aLookalikeEditedDuringTheWalkWaitsForTheWalkToEnd() async throws {
        let world = SyncWorld()
        let phone = try world.device("A")
        try phone.controller.startWalk()
        let sighting = try await phone.controller.addSighting(photo: samplePhotoData(), capturedAt: world.clock.now)
        try phone.store.setLookalike("puddle face", of: sighting, at: world.clock.now)
        #expect(try phone.store.pendingChanges().isEmpty) // SYNC-02
    }

    @Test func theJournalNeedsNoPhotosLibrary() async throws {
        // JRNL-11: with Photos access denied, the Journal still shows every Sighting with its photo from the app's own
        // store and folder, and never touches the Photos library.
        let world = SyncWorld()
        let phone = try world.device("phone")
        phone.photoLibrary.access = .denied
        let walk = try await phone.takeWalk(walkingMinutes: 10, sightings: 2)
        try phone.relaunch()
        let index = try phone.store.journalIndex()
        let day = try #require(index.days.values.first { $0.walks.contains { $0.id == walk.id } })
        #expect(day.sightings.count == 2)
        for sighting in day.sightings {
            #expect(phone.photoExists(for: sighting.id))
        }
        #expect(phone.photoLibrary.promptCount == 0)
        #expect(phone.photoLibrary.items.isEmpty)
    }
}
