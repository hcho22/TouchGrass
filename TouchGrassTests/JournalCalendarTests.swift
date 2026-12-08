import Foundation
import Testing
@testable import TouchGrass

/// The Journal by date: Favourite Sightings (M3-T4), the calendar (M3-T5), and deleting Sightings (M3-T3).
@Suite("Journal calendar", .serialized)
struct JournalCalendarTests {
    static func date(_ string: String) -> LocalDate { LocalDate(string)! }

    // MARK: Favourite Sighting rule (JRNL-06, JRNL-07, OQ-17)

    @Test func theDefaultIsTheEarliestSightingFromTheDatesCompletedWalks() {
        let early = UUID(), fromCompleted = UUID(), later = UUID()
        let candidates = [
            FavouriteSightingRule.Candidate(id: early, capturedAt: Date(timeIntervalSince1970: 100), isFromCompletedWalk: false),
            FavouriteSightingRule.Candidate(id: later, capturedAt: Date(timeIntervalSince1970: 300), isFromCompletedWalk: true),
            FavouriteSightingRule.Candidate(id: fromCompleted, capturedAt: Date(timeIntervalSince1970: 200), isFromCompletedWalk: true),
        ]
        #expect(FavouriteSightingRule.defaultFavourite(among: candidates) == fromCompleted)
        // The Walker may pick any Sighting of the date, an Unfinished Walk's included.
        #expect(FavouriteSightingRule.favourite(among: candidates, picked: early) == early)
        // A pick whose Sighting is gone falls back to the default (JRNL-07).
        #expect(FavouriteSightingRule.favourite(among: candidates, picked: UUID()) == fromCompleted)
        // With every Completed Walk's Sighting deleted, the earliest remaining Sighting still represents the date.
        #expect(FavouriteSightingRule.defaultFavourite(among: [candidates[0]]) == early)
        #expect(FavouriteSightingRule.defaultFavourite(among: []) == nil)
    }

    @Test func pickingDeletingAndFallingBackThroughTheStore() async throws {
        let world = SyncWorld()
        let phone = try world.device("phone")
        let unfinished = try await phone.takeWalk(walkingMinutes: 4, sightings: 1)
        world.clock.advance(minutes: 30)
        let completed = try await phone.takeWalk(walkingMinutes: 12, sightings: 2)
        let day = try #require(try phone.store.journalIndex().day(Self.date("2026-12-01")))
        #expect(day.isWalkedDay)
        #expect(day.walks.map(\.id) == [unfinished.id, completed.id]) // JRNL-03: in time order
        let completedSightings = try phone.store.sightings(forWalk: completed.id)
        let unfinishedSighting = try #require(try phone.store.sightings(forWalk: unfinished.id).first)
        #expect(day.favouriteSightingID == completedSightings[0].id)

        // Pick the second; then delete it: the default comes back (JRNL-07).
        try phone.store.chooseFavourite(completedSightings[1], on: day.date, at: world.clock.now)
        #expect(try phone.store.journalIndex().day(day.date)?.favouriteSightingID == completedSightings[1].id)
        try phone.deleteSighting(completedSightings[1].id)
        #expect(try phone.store.journalIndex().day(day.date)?.favouriteSightingID == completedSightings[0].id)

        // Only the Unfinished Walk's Sighting left: it represents the Walked day.
        try phone.deleteSighting(completedSightings[0].id)
        #expect(try phone.store.journalIndex().day(day.date)?.favouriteSightingID == unfinishedSighting.id)

        // No Sightings left: still a Walked day, shown with the placeholder.
        try phone.deleteSighting(unfinishedSighting.id)
        let empty = try #require(try phone.store.journalIndex().day(day.date))
        #expect(empty.isWalkedDay)
        #expect(empty.isWalkedDayWithoutSightings)
        #expect(empty.favouriteSightingID == nil)
    }

    @Test func aDateWithOnlyUnfinishedWalksHasNoFavouriteAndShowsTheDot() async throws {
        let world = SyncWorld()
        let phone = try world.device("phone")
        try await phone.takeWalk(walkingMinutes: 3, sightings: 2)
        let day = try #require(try phone.store.journalIndex().day(Self.date("2026-12-01")))
        #expect(!day.isWalkedDay) // JRNL-05
        #expect(day.hasOnlyUnfinishedWalks)
        #expect(day.favouriteSightingID == nil)
        #expect(day.sightings.count == 2)
    }

    @Test func theFavouritePickSyncsAndTheMostRecentPickWins() async throws {
        // SYNC-04
        let world = SyncWorld()
        let phoneA = try world.device("A")
        let phoneB = try world.device("B")
        try await phoneA.takeWalk(walkingMinutes: 12, sightings: 3)
        await phoneA.syncNow()
        await phoneB.syncNow()
        let date = Self.date("2026-12-01")
        let sightings = try phoneA.store.sightings(forWalk: try #require(try phoneA.store.allWalks().first).id)
        try phoneA.store.chooseFavourite(sightings[2], on: date, at: world.clock.now)
        await phoneA.syncNow()
        await phoneB.syncNow()
        #expect(try phoneB.store.journalIndex().day(date)?.favouriteSightingID == sightings[2].id)

        world.clock.advance(minutes: 5)
        try phoneB.store.chooseFavourite(try #require(try phoneB.sighting(sightings[1].id)), on: date, at: world.clock.now)
        await phoneB.syncNow()
        await phoneA.syncNow()
        #expect(try phoneA.store.journalIndex().day(date)?.favouriteSightingID == sightings[1].id)
        #expect(try phoneB.store.journalIndex().day(date)?.favouriteSightingID == sightings[1].id)
    }

    @Test func aFavouritePickBelongsToItsSightingsAccount() async throws {
        // M2's rule: everything recorded for a Walk belongs to the Walk's account, never to whichever account is
        // signed in when it is written.
        let world = SyncWorld()
        let serverB = FakeCloudServer()
        let phone = try world.device("phone")
        try await phone.takeWalk(walkingMinutes: 12, sightings: 2)
        await phone.syncNow()
        let sighting = try #require(try phone.sightings().last)

        phone.transport.signIn(to: serverB, as: "walkerB")
        try phone.store.chooseFavourite(sighting, on: Self.date("2026-12-01"), at: world.clock.now)
        await phone.syncNow()
        #expect(serverB.recordNames.isEmpty)
        #expect(try phone.store.favouriteSightings().isEmpty) // hidden while account B is signed in

        phone.transport.signIn(to: world.server, as: "walker")
        await phone.syncNow()
        let id = CloudRecordID(.favouriteSighting, StableID.favouriteSighting(on: Self.date("2026-12-01")))
        #expect(world.server.record(id) != nil)
        #expect(try phone.store.journalIndex().day(Self.date("2026-12-01"))?.favouriteSightingID == sighting.id)
    }

    // MARK: Calendar (JRNL-01, JRNL-02)

    @Test func theCalendarRunsFromTheFirstMonthWithAWalkToTheCurrentMonth() {
        let today = Self.date("2026-12-07")
        #expect(JournalCalendar.months(firstWalkDate: Self.date("2026-09-30"), today: today) == Self.date("2026-09-01")...Self.date("2026-12-01"))
        #expect(JournalCalendar.months(firstWalkDate: nil, today: today) == Self.date("2026-12-01")...Self.date("2026-12-01"))
        // A Walk dated after today (a date shown twice) never opens a future month.
        #expect(JournalCalendar.months(firstWalkDate: Self.date("2027-01-01"), today: today) == Self.date("2026-12-01")...Self.date("2026-12-01"))
    }

    @Test func monthsAreLaidOutInWeeksFromTheLocalesFirstWeekday() {
        let sundayFirst = JournalCalendar.weeks(of: Self.date("2026-12-01"), firstWeekday: 1)
        #expect(sundayFirst.count == 5)
        #expect(sundayFirst.allSatisfy { $0.count == 7 })
        #expect(sundayFirst[0].prefix(3) == [nil, nil, Self.date("2026-12-01")])
        #expect(sundayFirst.flatMap { $0 }.compactMap { $0 }.count == 31)
        let mondayFirst = JournalCalendar.weeks(of: Self.date("2026-12-01"), firstWeekday: 2)
        #expect(mondayFirst[0].prefix(2) == [nil, Self.date("2026-12-01")])
        #expect(JournalCalendar.weeks(of: Self.date("2026-02-01"), firstWeekday: 1).count == 4) // February 2026 fills four rows
    }

    @Test func aSightingBelongsToTheDateItsWalkStarted() {
        // SIGHT-03: a Sighting taken after midnight belongs to the date the Walk started.
        let walk = JournalIndex.Walk(id: UUID(), startTime: Date(timeIntervalSince1970: 0), startDate: Self.date("2026-12-01"),
                                     outcome: .completed, isHonourWalk: false, walkingSeconds: 800)
        let sighting = JournalIndex.Sighting(id: UUID(), walkID: walk.id, capturedAt: Date(timeIntervalSince1970: 600), lookalike: "", photoFileName: "a.heic")
        let orphan = JournalIndex.Sighting(id: UUID(), walkID: UUID(), capturedAt: Date(timeIntervalSince1970: 700), lookalike: "", photoFileName: "b.heic")
        let index = JournalIndex(walks: [walk], sightings: [sighting, orphan], picks: [:])
        #expect(index.dateOfSighting[sighting.id] == Self.date("2026-12-01"))
        #expect(index.dateOfSighting[orphan.id] == nil) // its Walk has not arrived from iCloud yet
        #expect(index.isFavourite(sighting.id))
        #expect(index.mostRecentWalkedDay == Self.date("2026-12-01"))
    }

    @Test func oneDateReadsTheSameAsTheWholeJournal() async throws {
        let world = SyncWorld()
        let phone = try world.device("phone")
        let first = try await phone.takeWalk(walkingMinutes: 11, sightings: 2)
        try await phone.takeWalk(walkingMinutes: 2, sightings: 1)
        world.clock.advance(minutes: 24 * 60)
        try await phone.takeWalk(walkingMinutes: 3, sightings: 1)
        let picked = try #require(try phone.store.sightings(forWalk: first.id).last)
        let firstDate = try #require(first.localStartDate)
        try phone.store.chooseFavourite(picked, on: firstDate, at: world.clock.now)
        let index = try phone.store.journalIndex()
        #expect(index.days.count == 2)
        for date in index.days.keys {
            #expect(try phone.store.journalDay(date) == index.day(date))
        }
        #expect(try phone.store.journalDay(firstDate)?.favouriteSightingID == picked.id)
        #expect(try phone.store.journalDay(firstDate.adding(days: -1)) == nil)
    }

    // MARK: Deleting Sightings (SIGHT-11, SIGHT-13)

    @Test func deletingSightingsChangesNoOutcomeAndNoWalkedDay() async throws {
        let world = SyncWorld()
        let phone = try world.device("phone")
        let walk = try await phone.takeWalk(walkingMinutes: 11, sightings: 2)
        world.clock.advance(minutes: 24 * 60)
        try await phone.takeWalk(walkingMinutes: 12, sightings: 1)
        let before = phone.controller.walkedDays()
        for sighting in try phone.store.sightings(forWalk: walk.id) {
            try phone.deleteSighting(sighting.id)
        }
        #expect(try phone.store.walk(id: walk.id)?.outcome == .completed)
        #expect(phone.controller.walkedDays() == before)
        #expect(before.walkedDays.count == 2)
    }

    @Test func onlyTheWalkersDeleteRemovesASighting() async throws {
        // SIGHT-13: ending, relaunching, syncing, reinstalling, and switching accounts never remove a Sighting; only the
        // Walker's delete does, here or on another device.
        let world = SyncWorld()
        let serverB = FakeCloudServer()
        let phone = try world.device("phone")
        let other = try world.device("other")
        let completed = try await phone.takeWalk(walkingMinutes: 11, sightings: 2)
        world.clock.advance(minutes: 24 * 60)
        let unfinished = try await phone.takeWalk(walkingMinutes: 2, sightings: 1)
        let ids = Set(try phone.sightings().map(\.id))
        #expect(ids.count == 3)
        #expect(try phone.store.walk(id: unfinished.id)?.outcome == .unfinished)

        try phone.relaunch()
        await phone.syncNow()
        await other.syncNow()
        world.clock.advance(minutes: 3 * 24 * 60)
        try phone.relaunch()
        phone.transport.signIn(to: serverB, as: "walkerB")
        await phone.syncNow()
        phone.transport.signIn(to: world.server, as: "walker")
        await phone.syncNow()
        try other.reinstall()
        await other.syncNow()
        #expect(Set(try phone.sightings().map(\.id)) == ids)
        #expect(Set(try other.sightings().map(\.id)) == ids)

        let deleted = try #require(try phone.store.sightings(forWalk: completed.id).first).id
        try phone.deleteSighting(deleted)
        await phone.syncNow()
        await other.syncNow()
        #expect(Set(try phone.sightings().map(\.id)) == ids.subtracting([deleted]))
        #expect(Set(try other.sightings().map(\.id)) == ids.subtracting([deleted]))
    }

    @Test func sightingsOfUnfinishedWalksAreKept() async throws {
        let world = SyncWorld()
        let phone = try world.device("phone")
        let walk = try await phone.takeWalk(walkingMinutes: 2, sightings: 2)
        try phone.relaunch()
        await phone.syncNow()
        #expect(try phone.store.walk(id: walk.id)?.outcome == .unfinished)
        #expect(try phone.store.sightings(forWalk: walk.id).count == 2) // WALK-10, SIGHT-13
    }

    // MARK: Lookalikes never decide a Walk (SIGHT-10)

    @Test func aWalkWithNoLookalikesStillCompletes() async throws {
        let world = SyncWorld()
        let phone = try world.device("phone")
        let walk = try await phone.takeWalk(walkingMinutes: 10, sightings: 3)
        #expect(try phone.sightings().allSatisfy { $0.lookalike.isEmpty })
        #expect(try phone.store.walk(id: walk.id)?.outcome == .completed)
    }
}
