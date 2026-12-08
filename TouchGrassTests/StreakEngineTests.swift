import Foundation
import Testing
@testable import TouchGrass

/// The Streak engine (M4-T1, section 6.5).
@Suite("Streak engine")
struct StreakEngineTests {
    private typealias R = ProgressRecords

    // MARK: STRK-01

    @Test func consecutiveWalkedDaysCount() {
        let progress = R.evaluate(R.walks(from: "2026-12-01", days: 5), now: R.at("2026-12-05", "18:00"))
        #expect(progress.streak == 5)
        #expect(progress.longestStreak == 5)
    }

    @Test func aCoveredDateKeepsTheStreakAliveAndAddsNothing() {
        // 7 Walked days earn a Streak Freeze; 8 December is missed and covered on the 9th; the 9th is walked.
        let walks = R.walks(from: "2026-12-01", days: 7) + [R.walk("2026-12-09")]
        let spends = [R.spend("2026-12-08", at: R.at("2026-12-09", "08:00"))]
        let progress = R.evaluate(walks, spends, now: R.at("2026-12-10", "09:00"))
        #expect(progress.streak == 8)
        #expect(progress.coveredDates[R.date("2026-12-08")] == spends[0].id)
        #expect(progress.breaks == 0)
    }

    @Test func aRunOfCoveredDatesStillCountsOnlyWalkedDays() {
        // 14 Walked days earn 2; both are spent in advance on the next two dates, then the Walker walks again.
        let walks = R.walks(from: "2026-12-01", days: 14) + [R.walk("2026-12-17")]
        let spends = [
            R.spend("2026-12-15", at: R.at("2026-12-14", "20:00")),
            R.spend("2026-12-16", at: R.at("2026-12-14", "20:01")),
        ]
        let progress = R.evaluate(walks, spends, now: R.at("2026-12-17", "18:00"))
        #expect(progress.streak == 15)
        #expect(progress.heldStreakFreezes == 0)
    }

    // MARK: STRK-02

    @Test func beforeTheCurrentDateIsWalkedTheStreakCountsThroughThePreviousDate() {
        let walks = R.walks(from: "2026-12-01", days: 3)
        let morning = R.evaluate(walks, now: R.at("2026-12-04", "08:00"))
        #expect(morning.streak == 3)
        #expect(!morning.walkedDays.contains(R.date("2026-12-04")))

        let afterWalking = R.evaluate(walks + [R.walk("2026-12-04")], now: R.at("2026-12-04", "12:30"))
        #expect(afterWalking.streak == 4)

        let lateEvening = R.evaluate(walks, now: R.at("2026-12-04", "23:59:59"))
        #expect(lateEvening.streak == 3)
        #expect(lateEvening.breaks == 0)
    }

    // MARK: STRK-03

    @Test func withNoStreakFreezeHeldAMissedDateBreaksTheStreakAtItsOwnEnd() {
        let walks = R.walks(from: "2026-12-01", days: 3)
        #expect(R.evaluate(walks, now: R.at("2026-12-04", "23:59:59")).streak == 3)
        let broken = R.evaluate(walks, now: R.at("2026-12-05", "00:00"))
        #expect(broken.streak == 0)
        #expect(broken.breaks == 1)
        #expect(broken.coverableMisses.isEmpty)
    }

    @Test func withAStreakFreezeHeldAMissedDateBreaksTheStreakAtTheEndOfTheFollowingDate() {
        let walks = R.walks(from: "2026-12-01", days: 7) // the 7th earns a Streak Freeze
        let nextDay = R.evaluate(walks, now: R.at("2026-12-09", "23:59:59"))
        #expect(nextDay.streak == 7)
        #expect(nextDay.heldStreakFreezes == 1)
        #expect(nextDay.coverableMisses == [CoverableMiss(date: R.date("2026-12-08"), deadline: R.at("2026-12-10", "00:00"))])
        #expect(nextDay.missToCover?.date == R.date("2026-12-08"))

        let after = R.evaluate(walks, now: R.at("2026-12-10", "00:00"))
        #expect(after.streak == 0)
        #expect(after.breaks == 1)
        #expect(after.coverableMisses.isEmpty)
        #expect(after.heldStreakFreezes == 1) // never spent by itself (FRZ-04), and kept after the break (FRZ-03)
    }

    @Test func aWalkedDayWhileAMissedDateWaitsKeepsCountingThenTheBreakLeavesOnlyLaterDates() {
        // 8 December is missed with a Streak Freeze held; the Walker walks on the 9th but never covers the 8th.
        let walks = R.walks(from: "2026-12-01", days: 7) + [R.walk("2026-12-09")]
        #expect(R.evaluate(walks, now: R.at("2026-12-09", "18:00")).streak == 8)
        let broken = R.evaluate(walks, now: R.at("2026-12-10", "09:00"))
        // The current unbroken sequence is the 9th alone (STRK-01).
        #expect(broken.streak == 1)
        #expect(broken.breaks == 1)
    }

    // MARK: STRK-04

    @Test func afterABreakTheStreakIsZeroUntilTheNextWalkedDayMakesItOne() {
        let walks = R.walks(from: "2026-12-01", days: 3)
        #expect(R.evaluate(walks, now: R.at("2026-12-06", "09:00")).streak == 0)
        #expect(R.evaluate(walks + [R.walk("2026-12-06")], now: R.at("2026-12-06", "13:00")).streak == 1)
        #expect(R.evaluate(walks + [R.walk("2026-12-06"), R.walk("2026-12-07")], now: R.at("2026-12-07", "13:00")).streak == 2)
    }

    // MARK: STRK-06

    @Test func theLongestStreakSurvivesBreaks() {
        let walks = R.walks(from: "2026-12-01", days: 10) + R.walks(from: "2026-12-14", days: 3)
        let progress = R.evaluate(walks, now: R.at("2026-12-16", "18:00"))
        #expect(progress.streak == 3)
        #expect(progress.longestStreak == 10)
        #expect(progress.breaks == 1)
    }

    @Test func theLongestStreakIsZeroBeforeTheFirstWalkedDay() {
        let progress = R.evaluate([R.unfinished("2026-12-01")], now: R.at("2026-12-05"))
        #expect(progress.longestStreak == 0)
        #expect(progress.streak == 0)
    }

    // MARK: Walked days (M3 definition)

    @Test func onlyCompletedWalksCountAndSeveralOnOneDateCountOnce() {
        // WALK-12, WALK-13, DAY-04
        let walks = [R.walk("2026-12-01"), R.walk("2026-12-01", "18:00"), R.unfinished("2026-12-02"), R.unfinished("2026-12-02", "13:00")]
        let progress = R.evaluate(walks, now: R.at("2026-12-02", "20:00"))
        #expect(progress.streak == 1)
        #expect(progress.growth == 1)
    }

    @Test func aWalkAcrossMidnightCountsForItsStartDate() {
        // DAY-03: started at 23:55 on the 3rd, completed at 00:05 on the 4th.
        let late = R.walk("2026-12-03", "23:55")
        let walks = R.walks(from: "2026-12-01", days: 2) + [late]
        let progress = R.evaluate(walks, now: R.at("2026-12-04", "08:00"))
        #expect(progress.walkedDays.contains(R.date("2026-12-03")))
        #expect(!progress.walkedDays.contains(R.date("2026-12-04")))
        #expect(progress.streak == 3)
        #expect(progress.breaks == 0)
    }

    @Test func aDateWithAWalkInProgressAtMidnightIsJudgedWhenTheWalkEnds() {
        // DAY-07
        let walks = R.walks(from: "2026-12-01", days: 3)
        let during = R.evaluate(walks + [R.inProgress("2026-12-04", "23:55")], now: R.at("2026-12-05", "00:05"))
        #expect(during.streak == 3)
        #expect(during.breaks == 0)

        var completed = R.walk("2026-12-04", "23:55")
        completed.barMetAt = R.at("2026-12-05", "00:08")
        completed.endTime = R.at("2026-12-05", "00:12")
        #expect(R.evaluate(walks + [completed], now: R.at("2026-12-05", "00:20")).streak == 4)

        var unfinished = R.unfinished("2026-12-04", "23:55")
        unfinished.endTime = R.at("2026-12-05", "00:10")
        #expect(R.evaluate(walks + [unfinished], now: R.at("2026-12-05", "00:09")).streak == 3)
        let judged = R.evaluate(walks + [unfinished], now: R.at("2026-12-05", "00:10"))
        #expect(judged.streak == 0)
        #expect(judged.breaks == 1)
    }

    // MARK: Time zones

    @Test func theEndOfADateFollowsThePhonesTimeZoneAtThatMoment() {
        // DAY-05: the phone flies from London to Tokyo, where 4 December ends at 15:00 UTC.
        let walks = R.walks(from: "2026-12-01", days: 3)
        let timeline = TimeZoneTimeline(entries: [
            .init(since: .distantPast, identifier: R.london.identifier),
            .init(since: R.instant("2026-12-04T10:00:00Z"), identifier: R.tokyo.identifier),
        ])
        let now = R.instant("2026-12-04T16:00:00Z") // 01:00 on the 5th in Tokyo, 16:00 on the 4th in London
        let inTokyo = R.evaluate(walks, now: now, zone: R.tokyo, timeline: timeline)
        #expect(inTokyo.today == R.date("2026-12-05"))
        #expect(inTokyo.streak == 0)
        let stayedHome = R.evaluate(walks, now: now)
        #expect(stayedHome.today == R.date("2026-12-04"))
        #expect(stayedHome.streak == 3)
    }

    @Test func aDateATimeZoneChangeJumpsOverNeverBreaksTheStreak() {
        // DAY-08: Honolulu to Kiritimati at Honolulu's midnight, so 2 December never shows.
        let walks = (0..<4).map { R.walk(R.date("2026-11-28").adding(days: $0).description, in: R.honolulu) }
            + [R.walk("2026-12-03", in: R.kiritimati)]
        let timeline = TimeZoneTimeline(entries: [
            .init(since: .distantPast, identifier: R.honolulu.identifier),
            .init(since: R.instant("2026-12-02T10:00:00Z"), identifier: R.kiritimati.identifier),
        ])
        let progress = R.evaluate(walks, now: R.at("2026-12-03", "18:00", in: R.kiritimati), zone: R.kiritimati, timeline: timeline)
        #expect(progress.streak == 5)
        #expect(progress.breaks == 0)
        #expect(!progress.isWilting)
    }

    @Test func aDateShownTwiceCanStillBecomeAWalkedDay() {
        // DAY-08: Tokyo to Honolulu at 10:00 on 3 December in Tokyo shows 2 December a second time.
        let walks = (0..<2).map { R.walk(R.date("2026-11-30").adding(days: $0).description, in: R.tokyo) }
        let timeline = TimeZoneTimeline(entries: [
            .init(since: .distantPast, identifier: R.tokyo.identifier),
            .init(since: R.instant("2026-12-03T01:00:00Z"), identifier: R.honolulu.identifier),
        ])
        let now = R.instant("2026-12-03T03:00:00Z") // 17:00 on 2 December in Honolulu
        let before = R.evaluate(walks, now: now, zone: R.honolulu, timeline: timeline)
        #expect(before.today == R.date("2026-12-02"))
        #expect(before.streak == 2)
        #expect(before.breaks == 0)

        let second = R.walk("2026-12-02", "15:00", in: R.honolulu) // 01:00 UTC on the 3rd, during the second occurrence
        let after = R.evaluate(walks + [second], now: now, zone: R.honolulu, timeline: timeline)
        #expect(after.streak == 3)
        #expect(after.breaks == 0)
    }

    // MARK: DATA-03

    @Test func theStreakIsComputedFromTheRecordsWhateverTheirOrder() {
        let walks = R.walks(from: "2026-12-01", days: 9) + [R.unfinished("2026-12-10"), R.walk("2026-12-12")]
        let spends = [R.spend("2026-12-10", at: R.at("2026-12-11", "09:00")), R.spend("2026-12-11", at: R.at("2026-12-11", "09:05"))]
        let now = R.at("2026-12-13", "10:00")
        let reference = R.evaluate(walks, spends, now: now)
        for seed in 0..<5 {
            var generator = SeededGenerator(seed: UInt64(seed))
            #expect(R.evaluate(walks.shuffled(using: &generator), spends.shuffled(using: &generator), now: now) == reference)
        }
    }

    @Test func tenYearsOfRecordsEvaluateQuickly() {
        // Home and the Plant screen evaluate on every change, so the engine stays fast on a long history.
        var walks: [ProgressEngine.Walk] = []
        var date = R.date("2017-01-01")
        for index in 0..<3_650 {
            if index % 9 != 4 { walks.append(R.walk(date.description)) }
            date = date.next
        }
        let clock = ContinuousClock()
        let elapsed = clock.measure { _ = R.evaluate(walks, now: R.at("2026-12-28", "12:00")) }
        #expect(elapsed < .seconds(1))
    }
}

/// A small deterministic random number generator, so shuffled inputs repeat run to run.
struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) { state = seed &+ 0x9E37_79B9_7F4A_7C15 }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
