import Foundation
import Testing
@testable import TouchGrass

/// The sync rules for Streak Freeze spends across devices (M4-T8): spends follow M2's sync, merge, and account
/// ownership rules, and every device replays the same records to the same Streak, Streak Freezes, and Growth.
@Suite("Streak Freeze sync", .serialized)
struct StreakFreezeSyncTests {
    private typealias R = ProgressRecords

    /// Two phones that both hold the same Walked days from 1 December, then go offline.
    private func twoOfflinePhones(walkedDays: Int) async throws -> (SyncWorld, SyncDevice, SyncDevice) {
        let world = SyncWorld()
        let phoneA = try world.device("A"), phoneB = try world.device("B")
        try await phoneA.walkDays(from: R.date("2026-12-01"), count: walkedDays)
        await phoneA.syncNow()
        await phoneB.syncNow()
        #expect(phoneB.controller.walkerProgress().streak == walkedDays)
        phoneA.isOnline = false
        phoneB.isOnline = false
        return (world, phoneA, phoneB)
    }

    private func reconnect(_ first: SyncDevice, then second: SyncDevice) async {
        first.isOnline = true
        second.isOnline = true
        await first.syncNow()
        await second.syncNow()
        await first.syncNow()
    }

    // MARK: SYNC-06

    @Test(arguments: [false, true])
    func twoPhonesCoveringTheSameDateOfflineSpendOneAndReturnTheOther(laterPhoneSyncsFirst: Bool) async throws {
        let (world, phoneA, phoneB) = try await twoOfflinePhones(walkedDays: 14) // 2 held
        world.clock.now = R.at("2026-12-14", "18:00")
        let spendA = try phoneA.controller.spendStreakFreeze(on: R.date("2026-12-16"))
        world.clock.now = R.at("2026-12-14", "18:05")
        let spendB = try phoneB.controller.spendStreakFreeze(on: R.date("2026-12-16"))
        #expect(phoneA.controller.walkerProgress().heldStreakFreezes == 1)
        #expect(phoneB.controller.walkerProgress().heldStreakFreezes == 1)

        if laterPhoneSyncsFirst {
            await reconnect(phoneB, then: phoneA)
        } else {
            await reconnect(phoneA, then: phoneB)
        }
        let progressA = phoneA.controller.walkerProgress(), progressB = phoneB.controller.walkerProgress()
        #expect(try phoneA.store.streakFreezeSpends().count == 2) // nothing is deleted; the replay decides
        #expect(progressA.coveredDates == [R.date("2026-12-16"): spendA.id])
        #expect(progressA.spendOutcomes[spendB.id] == .alreadyCovered)
        #expect(progressA.heldStreakFreezes == 1) // one spent, the other returned
        #expect(progressA.undoneSpends.isEmpty)
        // SYNC-07: both phones show the same Streak, Streak Freezes, Growth, and Wilting.
        #expect(progressA == progressB)
        #expect(phoneA.controller.undoneStreakFreezes().isEmpty && phoneB.controller.undoneStreakFreezes().isEmpty)
        #expect(try phoneA.store.pendingChanges().isEmpty && phoneB.store.pendingChanges().isEmpty)
    }

    @Test(arguments: [false, true])
    func spendingMoreThanWasHeldUndoesTheLaterSpendAndSaysWhichDate(laterPhoneSyncsFirst: Bool) async throws {
        let (world, phoneA, phoneB) = try await twoOfflinePhones(walkedDays: 7) // 1 held
        world.clock.now = R.at("2026-12-07", "18:00")
        let earlier = try phoneA.controller.spendStreakFreeze(on: R.date("2026-12-09"))
        _ = phoneA.controller.walkerProgress()
        world.clock.now = R.at("2026-12-07", "18:30")
        let later = try phoneB.controller.spendStreakFreeze(on: R.date("2026-12-10"))
        // Phone B showed the 10th as covered before the merge.
        #expect(phoneB.controller.walkerProgress().coveredDates[R.date("2026-12-10")] == later.id)

        if laterPhoneSyncsFirst {
            await reconnect(phoneB, then: phoneA)
        } else {
            await reconnect(phoneA, then: phoneB)
        }
        let progressA = phoneA.controller.walkerProgress(), progressB = phoneB.controller.walkerProgress()
        #expect(progressA.coveredDates == [R.date("2026-12-09"): earlier.id])
        #expect(progressA.undoneSpends == [later.id: R.date("2026-12-10")])
        #expect(progressA.heldStreakFreezes == 0)
        #expect(progressA == progressB)

        // The phone that showed the undone date as covered tells the Walker which date it was; the other never showed it.
        #expect(phoneB.controller.undoneStreakFreezes().map(\.date) == [R.date("2026-12-10")])
        #expect(phoneA.controller.undoneStreakFreezes().isEmpty)
        phoneB.controller.dismissUndoneStreakFreeze(later.id)
        #expect(phoneB.controller.undoneStreakFreezes().isEmpty)
    }

    @Test func takingBackAnAdvanceSpendReachesTheOtherPhone() async throws {
        let world = SyncWorld()
        let phoneA = try world.device("A"), phoneB = try world.device("B")
        try await phoneA.walkDays(from: R.date("2026-12-01"), count: 7)
        world.clock.now = R.at("2026-12-07", "18:00")
        try phoneA.controller.spendStreakFreeze(on: R.date("2026-12-09"))
        await phoneA.syncNow()
        await phoneB.syncNow()
        #expect(phoneB.controller.walkerProgress().coveredDates.keys.sorted() == [R.date("2026-12-09")])
        #expect(phoneB.controller.walkerProgress().heldStreakFreezes == 0)

        world.clock.now = R.at("2026-12-08", "09:00")
        try phoneB.controller.takeBackStreakFreeze(on: R.date("2026-12-09"))
        await phoneB.syncNow()
        await phoneA.syncNow()
        #expect(phoneA.controller.walkerProgress().coveredDates.isEmpty)
        #expect(phoneA.controller.walkerProgress().heldStreakFreezes == 1)
        #expect(phoneA.controller.walkerProgress() == phoneB.controller.walkerProgress())
    }

    // MARK: SYNC-07, STRK-06

    @Test func walksFromTwoPhonesJoinIntoOneStreakAndLongestStreakAfterTheMerge() async throws {
        let world = SyncWorld()
        let phoneA = try world.device("A"), phoneB = try world.device("B")
        phoneA.isOnline = false
        phoneB.isOnline = false
        try await phoneA.walkDays(from: R.date("2026-12-01"), count: 3)
        try await phoneB.walkDays(from: R.date("2026-12-04"), count: 3)
        world.clock.now = R.at("2026-12-06", "20:00")
        #expect(phoneA.controller.walkerProgress().streak == 0) // it has not seen phone B's Walks yet
        #expect(phoneB.controller.walkerProgress().longestStreak == 3)

        await reconnect(phoneA, then: phoneB)
        let progressA = phoneA.controller.walkerProgress()
        #expect(progressA.streak == 6)
        #expect(progressA.longestStreak == 6)
        #expect(progressA.growth == 6)
        #expect(!progressA.isWilting)
        #expect(progressA == phoneB.controller.walkerProgress())
    }

    // MARK: Account ownership (ADR 0005)

    @Test func aSpendBelongsToTheSignedInAccountAndNeverReachesAnother() async throws {
        let world = SyncWorld()
        let serverB = FakeCloudServer()
        let phone = try world.device("phone")
        try await phone.walkDays(from: R.date("2026-12-01"), count: 7)
        world.clock.now = R.at("2026-12-07", "18:00")
        let spend = try phone.controller.spendStreakFreeze(on: R.date("2026-12-08"))
        await phone.syncNow()
        #expect(spend.account == "walker")
        #expect(world.server.record(CloudRecordID(.streakFreezeSpend, spend.id)) != nil)

        phone.transport.signIn(to: serverB, as: "walkerB")
        await phone.syncNow()
        let other = phone.controller.walkerProgress()
        #expect(other.coveredDates.isEmpty)
        #expect(other.streak == 0)
        #expect(serverB.record(CloudRecordID(.streakFreezeSpend, spend.id)) == nil)

        // Back on the first account, its Streak Freeze is there again.
        phone.transport.signIn(to: world.server, as: "walker")
        await phone.syncNow()
        #expect(phone.controller.walkerProgress().coveredDates == [R.date("2026-12-08"): spend.id])
    }
}
