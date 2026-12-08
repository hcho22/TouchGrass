import Foundation
import Testing
@testable import TouchGrass

/// The Growth engine: Growth, Growth Stages, the loss on a Streak break, and Wilting (M4-T3, section 6.7).
@Suite("Growth engine")
struct GrowthEngineTests {
    private typealias R = ProgressRecords

    // MARK: PLANT-02

    @Test func onlyWalkedDaysAddGrowth() {
        let walks = [
            R.walk("2026-12-01"), R.walk("2026-12-01", "17:00"), // a bonus Completed Walk adds nothing (WALK-13)
            R.unfinished("2026-12-02"), R.walk("2026-12-02", "18:00"),
            R.unfinished("2026-12-03"), R.unfinished("2026-12-03", "15:00"), // Unfinished Walks add nothing
        ]
        let progress = R.evaluate(walks, now: R.at("2026-12-03", "20:00"))
        #expect(progress.growth == 2)
        #expect(progress.walkedDayMoments.count == 2)
        #expect(progress.walkedDayMoments[R.date("2026-12-01")]?.walkID == walks[0].id)
        #expect(progress.moment(forWalk: walks[1].id) == nil) // the bonus Walk brought no moment
    }

    // MARK: PLANT-03

    @Test func growthStageBoundariesMatchTheTable() {
        let table: [(Int, GrowthStage?)] = [
            (0, nil), (1, .sprout), (2, .sprout), (3, .grassTuft), (6, .grassTuft), (7, .seedling), (13, .seedling),
            (14, .sapling), (29, .sapling), (30, .youngTree), (59, .youngTree), (60, .tree), (99, .tree),
            (100, .floweringTree), (364, .floweringTree), (365, .ancientTree), (5_000, .ancientTree),
        ]
        for (growth, stage) in table {
            #expect(GrowthRules.stage(for: growth) == stage, "Growth \(growth)")
        }
    }

    @Test func thresholdsComeFromOneConfigurationAndKeepTheirFrontLoadedShape() {
        let thresholds = GrowthRules.stageThresholds
        #expect(thresholds.map(\.stage) == GrowthStage.allCases)
        #expect(thresholds.map(\.startsAt) == [1, 3, 7, 14, 30, 60, 100, 365])
        // Each stage starts later than the one before and takes at least as long as the one before it.
        for index in thresholds.indices.dropFirst() {
            #expect(thresholds[index].startsAt > thresholds[index - 1].startsAt)
        }
        let spans = zip(thresholds.dropFirst(), thresholds).map { $0.startsAt - $1.startsAt }
        #expect(spans == spans.sorted())
        for stage in GrowthStage.allCases {
            #expect(stage.threshold == thresholds.first { $0.stage == stage }?.startsAt)
        }
    }

    @Test func progressToTheNextStage() {
        #expect(GrowthRules.growthToNextStage(from: 0) == 1)
        #expect(GrowthRules.growthToNextStage(from: 20) == 10)
        #expect(GrowthRules.growthToNextStage(from: 364) == 1)
        #expect(GrowthRules.growthToNextStage(from: 365) == nil)
        #expect(GrowthRules.fractionToNextStage(from: 14) == 0)
        #expect(GrowthRules.fractionToNextStage(from: 22) == 0.5)
        #expect(GrowthRules.fractionToNextStage(from: 400) == nil)
    }

    @Test func aWalkedDayCanReachANewGrowthStage() {
        let walks = R.walks(from: "2026-12-01", days: 7)
        let progress = R.evaluate(walks, now: R.at("2026-12-07", "18:00"))
        #expect(progress.walkedDayMoments[R.date("2026-12-01")]?.newStage == .sprout)
        #expect(progress.walkedDayMoments[R.date("2026-12-02")]?.newStage == nil)
        #expect(progress.walkedDayMoments[R.date("2026-12-03")]?.newStage == .grassTuft)
        #expect(progress.walkedDayMoments[R.date("2026-12-07")]?.newStage == .seedling)
        #expect(progress.stage == .seedling)
    }

    // MARK: PLANT-04

    @Test func beforeTheFirstWalkedDayThePlantIsASeedThatNeverWilts() {
        let progress = R.evaluate([R.unfinished("2026-11-20"), R.unfinished("2026-11-25")], now: R.at("2026-12-05"))
        #expect(progress.growth == 0)
        #expect(progress.stage == nil)
        #expect(!progress.isWilting)
        #expect(R.evaluate([], now: R.at("2026-12-05")).stage == nil)
    }

    // MARK: PLANT-07

    @Test func aBreakGoesBackToTheStartOfTheCurrentGrowthStage() {
        #expect(GrowthRules.growthAfterBreak(20) == 14)
        #expect(GrowthRules.growthAfterBreak(14) == 14)
        #expect(GrowthRules.growthAfterBreak(4) == 3)
        #expect(GrowthRules.growthAfterBreak(2) == 1)
        #expect(GrowthRules.growthAfterBreak(1) == 1)
        #expect(GrowthRules.growthAfterBreak(400) == 365)
    }

    @Test func noBreakEverLowersTheGrowthStage() {
        for growth in 1...800 {
            #expect(GrowthRules.stage(for: GrowthRules.growthAfterBreak(growth)) == GrowthRules.stage(for: growth), "Growth \(growth)")
            #expect(GrowthRules.growthAfterBreak(growth) >= 1)
        }
    }

    @Test(arguments: [(20, 14), (14, 14), (4, 3), (2, 1)])
    func aRealBreakCostsGrowthOnlyDownToTheStageThreshold(walkedDays: Int, expected: Int) {
        let walks = R.walks(from: "2026-11-01", days: walkedDays)
        let lastWalked = R.date("2026-11-01").adding(days: walkedDays - 1)
        let progress = R.evaluate(walks, now: R.at(lastWalked.adding(days: 4).description, "12:00"))
        #expect(progress.breaks == 1)
        #expect(progress.streak == 0)
        #expect(progress.growth == expected)
    }

    // MARK: PLANT-08

    @Test func aLongAbsenceAfterOneBreakCostsNothingMore() {
        let walks = R.walks(from: "2026-11-01", days: 20)
        let afterOneBreak = R.evaluate(walks, now: R.at("2026-11-25", "12:00"))
        let monthsLater = R.evaluate(walks, now: R.at("2027-03-01", "12:00"))
        #expect(afterOneBreak.growth == 14)
        #expect(monthsLater.growth == 14)
        #expect(monthsLater.breaks == 1)
        #expect(monthsLater.isWilting)
    }

    @Test func repeatedBreaksAtAStagesThresholdCostNothing() {
        // 14 Walked days reach sapling; then one Walked day every third date: each break takes back only that day.
        var walks = R.walks(from: "2026-11-01", days: 14)
        for offset in stride(from: 16, to: 40, by: 3) {
            walks.append(R.walk(R.date("2026-11-01").adding(days: offset).description))
        }
        let progress = R.evaluate(walks, now: R.at("2026-12-20", "12:00"))
        #expect(progress.breaks > 1)
        #expect(progress.growth == 14)
        #expect(progress.stage == .sapling)

        let onlyFirstBreak = R.evaluate(R.walks(from: "2026-11-01", days: 14), now: R.at("2026-12-20", "12:00"))
        #expect(onlyFirstBreak.growth == 14) // already at its threshold: the break cost nothing
    }

    // MARK: PLANT-09

    @Test func aCoveredDatePreventsTheLoss() {
        let walks = R.walks(from: "2026-11-01", days: 20) + [R.walk("2026-11-22")]
        let covered = R.evaluate(walks, [R.spend("2026-11-21", at: R.at("2026-11-22", "08:00"))], now: R.at("2026-11-23", "09:00"))
        #expect(covered.growth == 21)
        #expect(covered.breaks == 0)
    }

    // MARK: PLANT-06

    @Test func wiltingStartsAtTheEndOfAMissedDate() {
        let walks = R.walks(from: "2026-12-01", days: 3)
        #expect(!R.evaluate(walks, now: R.at("2026-12-04", "23:59:59")).isWilting)
        #expect(R.evaluate(walks, now: R.at("2026-12-05", "00:00")).isWilting)
    }

    @Test func wiltingWhileAMissedDateCanStillBeCovered() {
        // The demo: miss a date with a Streak Freeze held, and the Plant wilts while the banner offers to cover it.
        let walks = R.walks(from: "2026-12-01", days: 7)
        let progress = R.evaluate(walks, now: R.at("2026-12-09", "09:00"))
        #expect(progress.isWilting)
        #expect(progress.missToCover?.date == R.date("2026-12-08"))
        #expect(progress.growth == 7)
    }

    @Test func aCompletedWalkRevivesThePlantButAnUnfinishedWalkDoesNot() {
        // OQ-09
        let walks = R.walks(from: "2026-12-01", days: 3)
        #expect(R.evaluate(walks + [R.unfinished("2026-12-05")], now: R.at("2026-12-05", "13:00")).isWilting)
        #expect(!R.evaluate(walks + [R.walk("2026-12-05")], now: R.at("2026-12-05", "13:00")).isWilting)
        // A later missed date makes it wilt again.
        #expect(R.evaluate(walks + [R.walk("2026-12-05")], now: R.at("2026-12-07", "09:00")).isWilting)
    }

    @Test func aBonusCompletedWalkAlsoRevivesThePlant() {
        // One iPhone's Walk from 23:50 on 4 December ends unfinished at 00:30, so the 4th is judged missed only then,
        // after another iPhone's Completed Walk already made the 5th a Walked day (DAY-07). The Plant wilts from 00:30,
        // and a bonus Completed Walk later on the 5th revives it.
        var lateUnfinished = R.unfinished("2026-12-04", "23:50")
        lateUnfinished.endTime = R.at("2026-12-05", "00:30")
        let walks = R.walks(from: "2026-12-01", days: 3) + [lateUnfinished, R.walk("2026-12-05", "00:05")]
        #expect(R.evaluate(walks, now: R.at("2026-12-05", "09:00")).isWilting)
        #expect(!R.evaluate(walks + [R.walk("2026-12-05", "12:00")], now: R.at("2026-12-05", "13:00")).isWilting)
    }

    @Test func anAdvanceCoveredDateCausesNoWilting() {
        let walks = R.walks(from: "2026-12-01", days: 7)
        let spends = [R.spend("2026-12-08", at: R.at("2026-12-07", "20:00"))]
        let progress = R.evaluate(walks, spends, now: R.at("2026-12-09", "08:00"))
        #expect(!progress.isWilting)
        #expect(progress.streak == 7)
    }

    @Test func coveringAMissedDateStopsTheWiltingItCaused() {
        let walks = R.walks(from: "2026-12-01", days: 7)
        #expect(R.evaluate(walks, now: R.at("2026-12-09", "10:00")).isWilting)
        let spends = [R.spend("2026-12-08", at: R.at("2026-12-09", "10:00"))]
        let covered = R.evaluate(walks, spends, now: R.at("2026-12-09", "10:01"))
        #expect(!covered.isWilting)
        #expect(covered.growth == 7)
    }

    @Test func wiltingIsALookOnlyAndChangesNoGrowth() {
        let walks = R.walks(from: "2026-12-01", days: 7)
        let wilting = R.evaluate(walks, now: R.at("2026-12-09", "10:00"))
        let before = R.evaluate(walks, now: R.at("2026-12-08", "10:00"))
        #expect(wilting.isWilting && !before.isWilting)
        #expect(wilting.growth == before.growth)
    }
}
