import Foundation
import Testing
@testable import TouchGrass

/// The Streak, Streak Freezes, and the Plant as the app reads them from its store, and the spends it records (M4).
@Suite("Progress in the app", .serialized)
struct ProgressControllerTests {
    private typealias R = ProgressRecords

    @Test func theSeventhWalkedDayEarnsAStreakFreezeOnTheFinishScreen() async throws {
        let world = SyncWorld()
        let phone = try world.device("phone")
        try await phone.walkDays(from: R.date("2026-12-01"), count: 6)
        world.clock.now = R.at("2026-12-07", "12:00")
        let seventh = try await phone.takeWalk(walkingMinutes: 10)
        let moment = try #require(phone.controller.walkerProgress().moment(forWalk: seventh.id))
        #expect(moment.date == R.date("2026-12-07"))
        #expect(moment.growth == 7 && moment.growthBefore == 6)
        #expect(moment.newStage == .seedling)
        #expect(moment.streak == 7)
        #expect(moment.earnedFreeze == .kept)

        // WALK-13: a second Completed Walk that date is a bonus and brings no moment.
        let bonus = try await phone.takeWalk(walkingMinutes: 10)
        #expect(phone.controller.walkerProgress().moment(forWalk: bonus.id) == nil)
        #expect(phone.controller.walkerProgress().growth == 7)
    }

    @Test func aSpendIsRecordedOnlyWhenTheRulesAllowIt() async throws {
        let world = SyncWorld()
        let phone = try world.device("phone")
        try await phone.walkDays(from: R.date("2026-12-01"), count: 3)
        world.clock.now = R.at("2026-12-03", "18:00")
        #expect(throws: StreakFreezeError.refused(.walkedDay)) { try phone.controller.spendStreakFreeze(on: R.date("2026-12-03")) }
        #expect(throws: StreakFreezeError.refused(.noneHeld)) { try phone.controller.spendStreakFreeze(on: R.date("2026-12-04")) }
        #expect(try phone.store.streakFreezeSpends().isEmpty)

        try await phone.walkDays(from: R.date("2026-12-04"), count: 4) // the 7th earns one
        world.clock.now = R.at("2026-12-09", "10:00") // the 8th was missed
        #expect(phone.controller.walkerProgress().isWilting)
        #expect(throws: StreakFreezeError.refused(.tooFarAhead)) { try phone.controller.spendStreakFreeze(on: R.date("2026-12-16")) }
        let spend = try phone.controller.spendStreakFreeze(on: R.date("2026-12-08"))
        #expect(spend.spentAt == world.clock.now)
        #expect(spend.coveredDate == "2026-12-08")
        let progress = phone.controller.walkerProgress()
        #expect(!progress.isWilting)
        #expect(progress.streak == 7)
        #expect(progress.heldStreakFreezes == 0)
        // FRZ-11: the record says which date it covers and when it was spent, and it is queued for iCloud.
        #expect(try phone.store.pendingChanges().contains(.save(CloudRecordID(.streakFreezeSpend, spend.id))))
    }

    @Test func anAdvanceSpendIsTakenBackOnlyBeforeItsDateBegins() async throws {
        let world = SyncWorld()
        let phone = try world.device("phone")
        try await phone.walkDays(from: R.date("2026-12-01"), count: 7)
        world.clock.now = R.at("2026-12-07", "18:00")
        let first = try phone.controller.spendStreakFreeze(on: R.date("2026-12-09"))
        #expect(phone.controller.walkerProgress().heldStreakFreezes == 0)

        world.clock.now = R.at("2026-12-08", "10:00")
        try phone.controller.takeBackStreakFreeze(on: R.date("2026-12-09"))
        #expect(first.withdrawnAt == world.clock.now)
        #expect(try phone.store.pendingChanges().contains(.save(CloudRecordID(.streakFreezeSpend, first.id))))
        #expect(phone.controller.walkerProgress().heldStreakFreezes == 1)
        #expect(phone.controller.walkerProgress().coveredDates.isEmpty)

        world.clock.now = R.at("2026-12-08", "10:05")
        try phone.controller.spendStreakFreeze(on: R.date("2026-12-09"))
        world.clock.now = R.at("2026-12-09", "00:30")
        #expect(throws: StreakFreezeError.cannotTakeBack) { try phone.controller.takeBackStreakFreeze(on: R.date("2026-12-09")) }
        #expect(phone.controller.walkerProgress().coveredDates.keys.sorted() == [R.date("2026-12-09")])
    }

    @Test func onlyWalksAndSpendsRecomputeTheProgress() async throws {
        let world = SyncWorld()
        let phone = try world.device("phone")
        try await phone.walkDays(from: R.date("2026-12-01"), count: 1)
        let revision = phone.store.progressRevision
        let sighting = try #require(try phone.sightings().first)
        try phone.setLookalike("grumpy penguin", of: sighting.id)
        try phone.store.chooseFavourite(sighting, on: R.date("2026-12-01"), at: world.clock.now)
        #expect(phone.store.progressRevision == revision)
        try phone.controller.startWalk()
        #expect(phone.store.progressRevision > revision)
    }

    @Test func thePlantNameComesFromThePlantRecord() async throws {
        let world = SyncWorld()
        let phone = try world.device("phone")
        #expect(phone.controller.plantName() == nil)
        #expect(L10n.Plant.name(phone.controller.plantName()) == "Your Plant")
        try phone.store.createPlant(named: "Fern", at: world.clock.now)
        #expect(phone.controller.plantName() == "Fern")
    }
}
