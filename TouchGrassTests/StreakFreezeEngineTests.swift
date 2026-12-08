import Foundation
import Testing
@testable import TouchGrass

/// The Streak Freeze engine: earning, holding, spending, taking back, and returning (M4-T2, section 6.6).
@Suite("Streak Freeze engine")
struct StreakFreezeEngineTests {
    private typealias R = ProgressRecords

    // MARK: FRZ-01, FRZ-02

    @Test func oneIsEarnedAtStreak7And14And21AndOneEarnedWhileHolding2IsNotKept() {
        let walks = R.walks(from: "2026-12-01", days: 21)
        let progress = R.evaluate(walks, now: R.at("2026-12-21", "18:00"))
        #expect(progress.heldStreakFreezes == 2)
        #expect(progress.walkedDayMoments[R.date("2026-12-07")]?.earnedFreeze == .kept)
        #expect(progress.walkedDayMoments[R.date("2026-12-14")]?.earnedFreeze == .kept)
        #expect(progress.walkedDayMoments[R.date("2026-12-21")]?.earnedFreeze == .notKept)
        let earningDates = progress.walkedDayMoments.values.filter { $0.earnedFreeze != nil }.map(\.date).sorted()
        #expect(earningDates == [R.date("2026-12-07"), R.date("2026-12-14"), R.date("2026-12-21")])
        #expect(R.evaluate(Array(walks.prefix(6)), now: R.at("2026-12-06", "18:00")).heldStreakFreezes == 0)
    }

    @Test func coveredDatesNeitherCountTowardsEarningNorResetIt() {
        // OQ-14: 6 Walked days, a covered date, then the 7th Walked day earns.
        let walks = R.walks(from: "2026-12-01", days: 7) + R.walks(from: "2026-12-09", days: 7)
        let spends = [R.spend("2026-12-08", at: R.at("2026-12-07", "19:00"))]
        let progress = R.evaluate(walks, spends, now: R.at("2026-12-15", "18:00"))
        #expect(progress.streak == 14)
        #expect(progress.walkedDayMoments[R.date("2026-12-15")]?.earnedFreeze == .kept)
        #expect(progress.heldStreakFreezes == 1)
    }

    @Test func afterABreakTheStreakEarnsAgainAt7() {
        let walks = R.walks(from: "2026-12-01", days: 3) + R.walks(from: "2026-12-06", days: 7)
        let progress = R.evaluate(walks, now: R.at("2026-12-12", "18:00"))
        #expect(progress.streak == 7)
        #expect(progress.heldStreakFreezes == 1)
    }

    // MARK: FRZ-03, FRZ-04

    @Test func heldStreakFreezesStayHeldWhenTheStreakBreaksAndNeverSpendThemselves() {
        let walks = R.walks(from: "2026-12-01", days: 14) // 2 held
        let progress = R.evaluate(walks, now: R.at("2026-12-25", "12:00"))
        #expect(progress.streak == 0)
        #expect(progress.breaks == 1)
        #expect(progress.heldStreakFreezes == 2)
        #expect(progress.coveredDates.isEmpty)
    }

    // MARK: FRZ-05

    @Test func aSpendOnAMissedDateIsValidUntilTheEndOfTheFollowingDate() {
        let walks = R.walks(from: "2026-12-01", days: 7) + [R.walk("2026-12-09")]
        let inTime = R.spend("2026-12-08", at: R.at("2026-12-09", "23:59:59"))
        let covered = R.evaluate(walks, [inTime], now: R.at("2026-12-10", "09:00"))
        #expect(covered.spendOutcomes[inTime.id] == .covering)
        #expect(covered.streak == 8)
        #expect(covered.heldStreakFreezes == 0)
        #expect(covered.breaks == 0)

        let late = R.spend("2026-12-08", at: R.at("2026-12-10", "00:00"))
        let refused = R.evaluate(walks, [late], now: R.at("2026-12-10", "09:00"))
        #expect(refused.spendOutcomes[late.id] == .refused(.notCoverable))
        #expect(refused.streak == 1) // only the 9th is left after the break
        #expect(refused.breaks == 1)
        #expect(refused.heldStreakFreezes == 1)
    }

    @Test func theScreensOfferTheSameSpendTheReplayAccepts() {
        let walks = R.walks(from: "2026-12-01", days: 7)
        let during = R.evaluate(walks, now: R.at("2026-12-09", "15:00"))
        #expect(during.checkSpend(on: R.date("2026-12-08")) == .allowed(.missedDate(deadline: R.at("2026-12-10", "00:00"))))
        #expect(during.checkSpend(on: R.date("2026-12-07")) == .refused(.walkedDay))
        #expect(during.checkSpend(on: R.date("2026-12-06")) == .refused(.walkedDay))

        let after = R.evaluate(walks, now: R.at("2026-12-10", "00:00"))
        #expect(after.checkSpend(on: R.date("2026-12-08")) == .refused(.notCoverable))
        #expect(after.missToCover == nil)
    }

    @Test func aMissedDateBeforeTheFirstWalkedDayCannotBeCovered() {
        let progress = R.evaluate([R.walk("2026-12-05")], now: R.at("2026-12-05", "18:00"))
        #expect(progress.checkSpend(on: R.date("2026-12-04")) == .refused(.notCoverable))
    }

    // MARK: FRZ-06

    @Test func anAdvanceSpendCoversTheCurrentDateOrAnyOfTheNext6() {
        let progress = R.evaluate(R.walks(from: "2026-12-01", days: 7), now: R.at("2026-12-08", "09:00"))
        #expect(progress.checkSpend(on: R.date("2026-12-08")) == .allowed(.advance))
        #expect(progress.checkSpend(on: R.date("2026-12-14")) == .allowed(.advance))
        #expect(progress.checkSpend(on: R.date("2026-12-15")) == .refused(.tooFarAhead))
    }

    @Test func anAdvanceSpendCanBeTakenBackUntilItsDateBegins() {
        let walks = R.walks(from: "2026-12-01", days: 7)
        let spentAt = R.at("2026-12-07", "18:00")
        let kept = R.spend("2026-12-09", at: spentAt)
        let spent = R.evaluate(walks, [kept], now: R.at("2026-12-08", "09:00"))
        #expect(spent.heldStreakFreezes == 0)
        #expect(spent.spendToTakeBack(on: R.date("2026-12-09")) == kept.id)

        let takenBack = R.spend("2026-12-09", at: spentAt, takenBackAt: R.at("2026-12-08", "23:59"), id: kept.id)
        let returned = R.evaluate(walks, [takenBack], now: R.at("2026-12-09", "09:00"))
        #expect(returned.spendOutcomes[kept.id] == .takenBack(kept: true))
        #expect(returned.heldStreakFreezes == 1)
        #expect(returned.coveredDates.isEmpty)

        // Once the date has begun it can no longer be taken back.
        #expect(R.evaluate(walks, [kept], now: R.at("2026-12-09", "00:00")).spendToTakeBack(on: R.date("2026-12-09")) == nil)
        let tooLate = R.spend("2026-12-09", at: spentAt, takenBackAt: R.at("2026-12-09", "00:00"), id: kept.id)
        let stands = R.evaluate(walks, [tooLate], now: R.at("2026-12-09", "09:00"))
        #expect(stands.spendOutcomes[kept.id] == .covering)
        #expect(stands.heldStreakFreezes == 0)
    }

    @Test func anAdvanceSpendReturnsWhenItsDateBecomesAWalkedDay() {
        let walks = R.walks(from: "2026-12-01", days: 8)
        let spend = R.spend("2026-12-08", at: R.at("2026-12-07", "18:00"))
        let progress = R.evaluate(walks, [spend], now: R.at("2026-12-08", "18:00"))
        #expect(progress.spendOutcomes[spend.id] == .returnedOnWalkedDay(kept: true))
        #expect(progress.heldStreakFreezes == 1)
        #expect(progress.coveredDates.isEmpty)
        #expect(progress.walkedDayMoments[R.date("2026-12-08")]?.returnedFreeze == .kept)
    }

    @Test func aReturnedStreakFreezeIsNotKeptWhile2AreHeld() {
        // 14 Walked days hold 2; one is spent on the 22nd; the 21st earns another, so the 22nd's return is not kept.
        let walks = R.walks(from: "2026-12-01", days: 22)
        let spend = R.spend("2026-12-22", at: R.at("2026-12-20", "08:00"))
        let progress = R.evaluate(walks, [spend], now: R.at("2026-12-22", "18:00"))
        #expect(progress.walkedDayMoments[R.date("2026-12-21")]?.earnedFreeze == .kept)
        #expect(progress.spendOutcomes[spend.id] == .returnedOnWalkedDay(kept: false))
        #expect(progress.walkedDayMoments[R.date("2026-12-22")]?.returnedFreeze == .notKept)
        #expect(progress.heldStreakFreezes == 2)
    }

    @Test func anAdvanceCoveredDateKeepsTheStreakAndMakesNothingWilt() {
        let walks = R.walks(from: "2026-12-01", days: 8)
        let spends = [R.spend("2026-12-09", at: R.at("2026-12-08", "09:00"))]
        let progress = R.evaluate(walks, spends, now: R.at("2026-12-10", "12:00"))
        #expect(progress.streak == 8)
        #expect(!progress.isWilting)
        #expect(progress.coverableMisses.isEmpty)
        #expect(progress.coveredDates[R.date("2026-12-09")] == spends[0].id)
    }

    // MARK: FRZ-07

    @Test func aDateCannotBeCoveredTwiceAndAWalkedDayCannotBeCovered() {
        let walks = R.walks(from: "2026-12-01", days: 14)
        let first = R.spend("2026-12-16", at: R.at("2026-12-14", "18:00"))
        let second = R.spend("2026-12-16", at: R.at("2026-12-14", "18:01"))
        let onWalkedDay = R.spend("2026-12-14", at: R.at("2026-12-14", "18:02"))
        let progress = R.evaluate(walks, [first, second, onWalkedDay], now: R.at("2026-12-14", "19:00"))
        #expect(progress.spendOutcomes[first.id] == .covering)
        #expect(progress.spendOutcomes[second.id] == .alreadyCovered)
        #expect(progress.spendOutcomes[onWalkedDay.id] == .refused(.walkedDay))
        #expect(progress.heldStreakFreezes == 1)
        #expect(progress.checkSpend(on: R.date("2026-12-16")) == .refused(.alreadyCovered))
        #expect(progress.checkSpend(on: R.date("2026-12-14")) == .refused(.walkedDay))
    }

    // MARK: FRZ-08

    @Test func twoConsecutiveMissedDatesAreEachCoverableWithinTheirOwnDeadline() {
        let walks = R.walks(from: "2026-12-01", days: 14) // 2 held
        let firstDay = R.evaluate(walks, now: R.at("2026-12-16", "12:00"))
        #expect(firstDay.coverableMisses == [CoverableMiss(date: R.date("2026-12-15"), deadline: R.at("2026-12-17", "00:00"))])

        let first = R.spend("2026-12-15", at: R.at("2026-12-16", "12:00"))
        let secondDay = R.evaluate(walks, [first], now: R.at("2026-12-17", "12:00"))
        #expect(secondDay.coverableMisses == [CoverableMiss(date: R.date("2026-12-16"), deadline: R.at("2026-12-18", "00:00"))])
        #expect(secondDay.heldStreakFreezes == 1)

        let second = R.spend("2026-12-16", at: R.at("2026-12-17", "23:00"))
        let saved = R.evaluate(walks, [first, second], now: R.at("2026-12-17", "23:30"))
        #expect(saved.streak == 14)
        #expect(saved.breaks == 0)
        #expect(saved.heldStreakFreezes == 0)
        #expect(!saved.isWilting)
    }

    @Test func theFirstDeadlinePassingUncoveredBreaksTheStreakWhateverHappensToTheSecond() {
        let walks = R.walks(from: "2026-12-01", days: 14)
        let broken = R.evaluate(walks, now: R.at("2026-12-17", "00:00"))
        #expect(broken.streak == 0)
        #expect(broken.breaks == 1)
        #expect(broken.coverableMisses.isEmpty) // the 16th can no longer save a Streak
        #expect(broken.heldStreakFreezes == 2)

        let lateSpend = R.spend("2026-12-16", at: R.at("2026-12-17", "08:00"))
        let still = R.evaluate(walks, [lateSpend], now: R.at("2026-12-17", "09:00"))
        #expect(still.spendOutcomes[lateSpend.id] == .refused(.notCoverable))
        #expect(still.streak == 0)
        #expect(still.heldStreakFreezes == 2)
    }

    @Test func withOneHeldCoveringTheFirstOfTwoMissedDatesLeavesTheSecondFinalAtItsEnd() {
        // STRK-03: no Streak Freeze is held when the second missed date ends, so it breaks the Streak at once.
        let walks = R.walks(from: "2026-12-01", days: 7)
        let spend = R.spend("2026-12-08", at: R.at("2026-12-09", "10:00"))
        let progress = R.evaluate(walks, [spend], now: R.at("2026-12-10", "00:00"))
        #expect(progress.coveredDates[R.date("2026-12-08")] == spend.id)
        #expect(progress.streak == 0)
        #expect(progress.breaks == 1)
    }

    // MARK: FRZ-09

    @Test func aCoveredDateAddsNoGrowthAndPreventsTheGrowthLoss() {
        let walks = R.walks(from: "2026-12-01", days: 7) + [R.walk("2026-12-09")]
        let covered = R.evaluate(walks, [R.spend("2026-12-08", at: R.at("2026-12-09", "08:00"))], now: R.at("2026-12-10", "09:00"))
        #expect(covered.growth == 8)
        #expect(covered.breaks == 0)

        let uncovered = R.evaluate(walks, now: R.at("2026-12-10", "09:00"))
        #expect(uncovered.growth == 7) // back to the start of the seedling stage
        #expect(uncovered.breaks == 1)
    }

    // MARK: SYNC-06, OQ-38

    @Test func moreSpendsThanHeldUndoTheLaterOnes() {
        let walks = R.walks(from: "2026-12-01", days: 7) // 1 held
        let earlier = R.spend("2026-12-09", at: R.at("2026-12-07", "18:00"))
        let later = R.spend("2026-12-10", at: R.at("2026-12-07", "18:30"))
        let progress = R.evaluate(walks, [later, earlier], now: R.at("2026-12-08", "09:00"))
        #expect(progress.spendOutcomes[earlier.id] == .covering)
        #expect(progress.spendOutcomes[later.id] == .undone)
        #expect(progress.undoneSpends == [later.id: R.date("2026-12-10")])
        #expect(progress.coveredDates == [R.date("2026-12-09"): earlier.id])
        #expect(progress.heldStreakFreezes == 0)
    }

    @Test func twoSpendsOnTheSameDateSpendOneAndReturnTheOther() {
        let walks = R.walks(from: "2026-12-01", days: 14) // 2 held
        let first = R.spend("2026-12-15", at: R.at("2026-12-16", "08:00"))
        let second = R.spend("2026-12-15", at: R.at("2026-12-16", "08:05"))
        let progress = R.evaluate(walks, [second, first], now: R.at("2026-12-16", "09:00"))
        #expect(progress.spendOutcomes[first.id] == .covering)
        #expect(progress.spendOutcomes[second.id] == .alreadyCovered)
        #expect(progress.heldStreakFreezes == 1)
    }

    @Test func spendsAtTheSameMomentAreOrderedTheSameWayEverywhere() {
        let walks = R.walks(from: "2026-12-01", days: 7)
        let instant = R.at("2026-12-07", "18:00")
        let lower = R.spend("2026-12-09", at: instant, id: UUID(uuidString: "00000000-0000-4000-8000-000000000001")!)
        let higher = R.spend("2026-12-10", at: instant, id: UUID(uuidString: "00000000-0000-4000-8000-000000000002")!)
        for spends in [[lower, higher], [higher, lower]] {
            let progress = R.evaluate(walks, spends, now: R.at("2026-12-08", "09:00"))
            #expect(progress.spendOutcomes[lower.id] == .covering)
            #expect(progress.spendOutcomes[higher.id] == .undone)
        }
    }
}
