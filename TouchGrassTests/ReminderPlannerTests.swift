import Foundation
import Testing
@testable import TouchGrass

/// The daily reminder plan (M5-T3, M5-T4): one per date at the picked time, none on a Walked day, following the
/// phone's local clock, with a line for the Plant's state that rotates from date to date.
@Suite("Reminder planner")
struct ReminderPlannerTests {
    private typealias R = ProgressRecords

    private func plan(
        now: Date,
        minutes: Int = ReminderRules.defaultMinutes,
        zone: TimeZone = R.london,
        walks: [ProgressEngine.Walk] = [],
        spends: [ProgressEngine.Spend] = []
    ) -> [PlannedReminder] {
        ReminderPlanner.plan(.init(
            now: now, timeZone: zone, timeZones: .single(zone), reminderMinutes: minutes, walks: walks, spends: spends
        ))
    }

    // MARK: REM-01: at most one per date, at the picked time

    @Test func oneReminderPerDateForTwoWeeksAtThePickedTime() {
        let reminders = plan(now: R.at("2026-12-01", "07:00"))
        #expect(reminders.count == ReminderRules.daysAhead)
        #expect(reminders.map(\.date) == R.date("2026-12-01").through(R.date("2026-12-14")))
        #expect(Set(reminders.map(\.identifier)).count == reminders.count)
        for reminder in reminders {
            #expect(reminder.fireComponents.hour == 8)
            #expect(reminder.fireComponents.minute == 0)
            #expect(reminder.fireDate == R.at(reminder.date.description, "08:00"))
        }
    }

    @Test func aTimeAlreadyPassedTodayStartsTomorrow() {
        let reminders = plan(now: R.at("2026-12-01", "08:00"))
        #expect(reminders.first?.date == R.date("2026-12-02"))
        #expect(reminders.count == ReminderRules.daysAhead - 1)
    }

    @Test(arguments: [0, 1, 7 * 60 + 59, 12 * 60 + 30, 23 * 60 + 59])
    func anyMinuteOfTheDayCanBePicked(minutes: Int) {
        let reminders = plan(now: R.at("2026-12-01", "00:00"), minutes: minutes)
        let expected = String(format: "%02d:%02d", minutes / 60, minutes % 60)
        // At exactly midnight, a midnight reminder is not in the future, so it starts the next date.
        #expect(reminders.first?.fireDate == R.at(minutes == 0 ? "2026-12-02" : "2026-12-01", expected))
        #expect(reminders.allSatisfy { $0.fireComponents.hour == minutes / 60 && $0.fireComponents.minute == minutes % 60 })
    }

    @Test func aReminderTimeOutOfRangeIsKeptToTheDay() {
        #expect(ReminderRules.clampedMinutes(-5) == 0)
        #expect(ReminderRules.clampedMinutes(24 * 60) == 24 * 60 - 1)
        #expect(plan(now: R.at("2026-12-01", "07:00"), minutes: 5_000).first?.fireComponents.hour == 23)
    }

    // MARK: REM-03: no reminder on a Walked day

    @Test func aWalkedDayBeforeTheReminderTimeGetsNoReminder() {
        let reminders = plan(now: R.at("2026-12-01", "07:00"), walks: [R.walk("2026-12-01", "06:00")])
        #expect(reminders.first?.date == R.date("2026-12-02"))
    }

    @Test func aWalkInProgressThatMetTheBarCountsAsWalked() {
        let start = R.at("2026-12-01", "07:30")
        let walk = ProgressEngine.Walk(id: UUID(), startDate: R.date("2026-12-01"), endTime: nil, outcome: nil, barMetAt: start.addingTimeInterval(600))
        let reminders = plan(now: R.at("2026-12-01", "07:45"), walks: [walk])
        #expect(reminders.first?.date == R.date("2026-12-02"))
    }

    @Test func aWalkInProgressThatHasNotMetTheBarKeepsTheReminder() {
        let reminders = plan(now: R.at("2026-12-01", "07:45"), walks: [R.inProgress("2026-12-01", "07:30")])
        #expect(reminders.first?.date == R.date("2026-12-01"))
    }

    @Test func anUnfinishedWalkKeepsTheReminder() {
        let reminders = plan(now: R.at("2026-12-01", "07:45"), walks: [R.unfinished("2026-12-01", "07:00")])
        #expect(reminders.first?.date == R.date("2026-12-01"))
    }

    // MARK: REM-08: the picked time on the phone's new local clock

    @Test func theTimeFollowsTheNewLocalClockAfterATimeZoneChange() {
        let now = R.instant("2026-12-01T06:00:00Z") // 06:00 in London, 15:00 in Tokyo
        let london = plan(now: now, zone: R.london)
        let tokyo = plan(now: now, zone: R.tokyo)
        // The components carry no time zone, so the system fires them on whatever clock the phone shows then.
        #expect(london.allSatisfy { $0.fireComponents.timeZone == nil })
        #expect(tokyo.first?.fireComponents == london.dropFirst().first?.fireComponents)
        // In Tokyo it is already past 8:00, so the next reminder is tomorrow at 8:00 Tokyo time.
        #expect(london.first?.date == R.date("2026-12-01"))
        #expect(tokyo.first?.date == R.date("2026-12-02"))
        #expect(tokyo.first?.fireDate == R.instant("2026-12-01T23:00:00Z"))
    }

    @Test func aWalkedDayKeepsItsDateAfterMovingEastAcrossMidnight() {
        // Walked on 1 December in London; Tokyo is already on 2 December, which still needs its own Walk (DAY-02, DAY-05).
        let walks = [R.walk("2026-12-01", "07:00")]
        let reminders = ReminderPlanner.plan(.init(
            now: R.instant("2026-12-01T16:00:00Z"), timeZone: R.tokyo,
            timeZones: TimeZoneTimeline(entries: [.init(since: .distantPast, identifier: "Europe/London"),
                                                  .init(since: R.instant("2026-12-01T15:00:00Z"), identifier: "Asia/Tokyo")]),
            reminderMinutes: 8 * 60, walks: walks, spends: []
        ))
        #expect(reminders.first?.date == R.date("2026-12-02"))
        #expect(reminders.first?.fireDate == R.instant("2026-12-01T23:00:00Z"))
    }

    @Test func aTimeADaylightSavingChangeSkipsStillGetsItsReminder() {
        let newYork = TimeZone(identifier: "America/New_York")!
        let reminders = plan(now: R.at("2027-03-13", "12:00", in: newYork), minutes: 2 * 60 + 30, zone: newYork)
        let springForward = try? #require(reminders.first { $0.date == R.date("2027-03-14") })
        // 02:30 does not exist that night, so it comes an hour later, at 03:30, still on the same date.
        #expect(springForward?.fireDate == R.at("2027-03-14", "03:30", in: newYork))
        #expect(Set(reminders.map(\.date)).count == reminders.count)
    }

    @Test func aTimeShownTwiceGetsOneReminder() {
        let newYork = TimeZone(identifier: "America/New_York")!
        let reminders = plan(now: R.at("2026-10-31", "12:00", in: newYork), minutes: 60 + 30, zone: newYork)
        #expect(reminders.filter { $0.date == R.date("2026-11-01") }.count == 1)
    }

    @Test func aDateTheTimeZoneSkipsGetsNoReminder() {
        // Samoa moved across the date line and never showed 30 December 2011.
        let apia = TimeZone(identifier: "Pacific/Apia")!
        let reminders = plan(now: R.at("2011-12-29", "12:00", in: apia), zone: apia)
        #expect(!reminders.map(\.date).contains(R.date("2011-12-30")))
        #expect(reminders.first?.date == R.date("2011-12-31"))
    }

    // MARK: REM-04, REM-05: the line follows the Plant's state

    @Test func aSeedGetsSeedLines() {
        let reminders = plan(now: R.at("2026-12-01", "07:00"))
        #expect(reminders.allSatisfy { if case .seed = $0.line { true } else { false } })
    }

    @Test func aGrowingPlantGetsGrowingLinesUntilAMissedDateMakesItWilt() {
        // Walked on 30 November: 1 December is open, and if it goes by unwalked the Plant wilts from 2 December.
        let reminders = plan(now: R.at("2026-12-01", "07:00"), walks: [R.walk("2026-11-30")])
        guard case .growing = reminders[0].line else { Issue.record("expected a growing line, got \(reminders[0].line)"); return }
        guard case .wilting = reminders[1].line else { Issue.record("expected a Wilting line, got \(reminders[1].line)"); return }
    }

    @Test func aMissedDateAStreakFreezeCanCoverStatesTheDeadline() {
        // 14 Walked days hold 2 Streak Freezes; 15 December was missed and can be covered until the end of 16 December.
        let walks = R.walks(from: "2026-12-01", days: 14)
        let reminders = plan(now: R.at("2026-12-16", "07:00"), walks: walks)
        #expect(reminders.first?.date == R.date("2026-12-16"))
        #expect(reminders.first?.line == .coverableMiss(date: R.date("2026-12-15"), lastDate: R.date("2026-12-16"), variant: 0)
            || reminders.first?.line == .coverableMiss(date: R.date("2026-12-15"), lastDate: R.date("2026-12-16"), variant: 1))
        let text = L10n.Reminder.text(reminders[0].line, plantName: "Fern", on: reminders[0].date)
        #expect(text.body.contains("Tuesday")) // 15 December 2026
        #expect(text.body.contains("midnight tonight"))
        #expect(text.body.contains("Fern"))
    }

    @Test func consecutiveDatesInTheSameStateReadDifferently() {
        var growing = WalkerProgress.empty
        growing.growth = 5
        var wilting = growing
        wilting.isWilting = true
        let seed = WalkerProgress.empty
        for progress in [growing, wilting, seed] {
            for first in R.date("2026-12-01").through(R.date("2026-12-31")) {
                let today = ReminderPlanner.line(for: progress, on: first, in: R.london)
                let tomorrow = ReminderPlanner.line(for: progress, on: first.next, in: R.london)
                #expect(today != tomorrow)
                #expect(L10n.Reminder.text(today, plantName: "Fern", on: first).body
                    != L10n.Reminder.text(tomorrow, plantName: "Fern", on: first.next).body)
            }
        }
    }

    @Test func everyLineUsesThePlantsName() {
        let lines: [ReminderLine] = (0..<ReminderLine.seedCount).map { .seed(variant: $0) }
            + (0..<ReminderLine.growingCount).map { .growing(variant: $0) }
            + (0..<ReminderLine.wiltingCount).map { .wilting(variant: $0) }
            + (0..<ReminderLine.coverableMissCount).flatMap { variant in
                [ReminderLine.coverableMiss(date: R.date("2026-12-15"), lastDate: R.date("2026-12-16"), variant: variant),
                 .coverableMiss(date: R.date("2026-12-15"), lastDate: R.date("2026-12-17"), variant: variant)]
            }
        var bodies = Set<String>()
        for line in lines {
            let text = L10n.Reminder.text(line, plantName: "Zinnia", on: R.date("2026-12-16"))
            #expect(text.body.contains("Zinnia"), "\(line)")
            #expect(!text.title.isEmpty)
            bodies.insert(text.body)
        }
        #expect(bodies.count == lines.count) // no two lines repeat
    }

    @Test func noLineShamesOrGuiltTrips() {
        let lines: [ReminderLine] = (0..<ReminderLine.seedCount).map { .seed(variant: $0) }
            + (0..<ReminderLine.growingCount).map { .growing(variant: $0) }
            + (0..<ReminderLine.wiltingCount).map { .wilting(variant: $0) }
            + (0..<ReminderLine.coverableMissCount).map { .coverableMiss(date: R.date("2026-12-15"), lastDate: R.date("2026-12-16"), variant: $0) }
        let banned = ["lazy", "fail", "should have", "disappoint", "guilt", "shame", "weight", "calorie", "fat", "fitness", "dying", "dead", "neglect", "forgot"]
        for line in lines {
            let text = L10n.Reminder.text(line, plantName: "Fern", on: R.date("2026-12-16"))
            let lower = (text.title + " " + text.body).lowercased()
            for word in banned { #expect(!lower.contains(word), "\(line) says \(word)") }
        }
    }
}
