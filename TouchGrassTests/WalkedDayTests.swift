import Foundation
import Testing
@testable import TouchGrass

/// The Walked-day engine (M3-T1, section 6.4).
@Suite("Walked days")
struct WalkedDayTests {
    typealias Entry = WalkedDays.Entry

    static let london = TimeZone(identifier: "Europe/London")!
    static let tokyo = TimeZone(identifier: "Asia/Tokyo")!
    static let newYork = TimeZone(identifier: "America/New_York")!
    static let honolulu = TimeZone(identifier: "Pacific/Honolulu")!
    static let kiritimati = TimeZone(identifier: "Pacific/Kiritimati")!

    static func date(_ string: String) -> LocalDate { LocalDate(string)! }

    static func instant(_ iso: String) -> Date { try! Date(iso, strategy: .iso8601) }

    static func completed(_ date: String) -> Entry { Entry(startDate: Self.date(date), outcome: .completed) }
    static func unfinished(_ date: String) -> Entry { Entry(startDate: Self.date(date), outcome: .unfinished) }
    static func inProgress(_ date: String) -> Entry { Entry(startDate: Self.date(date), outcome: nil) }

    // MARK: DAY-01, DAY-04, WALK-12, WALK-13

    @Test func severalCompletedWalksOnOneDateMakeOneWalkedDay() {
        let walks = [Self.completed("2026-12-01"), Self.completed("2026-12-01"), Self.completed("2026-12-03")]
        let days = WalkedDays.evaluate(walks, now: Self.instant("2026-12-04T12:00:00Z"), currentTimeZone: Self.london)
        #expect(days.walkedDays == [Self.date("2026-12-01"), Self.date("2026-12-03")])
        #expect(days.status(of: Self.date("2026-12-01")) == .walked)
        #expect(days.status(of: Self.date("2026-12-02")) == .missed)
        #expect(days.status(of: Self.date("2026-12-04")) == .open)
    }

    @Test func unfinishedWalksNeverAddUpToAWalkedDay() {
        // WALK-12: two Walks of 6 walking minutes each are two Unfinished Walks.
        let days = WalkedDays.evaluate([Self.unfinished("2026-12-01"), Self.unfinished("2026-12-01")],
                                       now: Self.instant("2026-12-01T20:00:00Z"), currentTimeZone: Self.london)
        #expect(days.walkedDays.isEmpty)
        #expect(!days.isTodayWalked)
    }

    @Test func aSecondCompletedWalkOnAWalkedDayChangesNothing() {
        // WALK-13
        let now = Self.instant("2026-12-05T18:00:00Z")
        let once = WalkedDays.evaluate([Self.completed("2026-12-01"), Self.completed("2026-12-05")], now: now, currentTimeZone: Self.london)
        let twice = WalkedDays.evaluate([Self.completed("2026-12-01"), Self.completed("2026-12-05"), Self.completed("2026-12-05")],
                                        now: now, currentTimeZone: Self.london)
        #expect(once == twice)
        #expect(twice.isTodayWalked)
    }

    // MARK: DAY-03

    @Test func aWalkFrom2355To0008MakesTheEarlierDateTheWalkedDay() async throws {
        let world = SyncWorld()
        let phone = try world.device("phone")
        world.clock.now = Self.instant("2026-12-01T23:55:00Z") // London is on UTC in December
        let walk = try await phone.takeWalk(walkingMinutes: 13)
        #expect(walk.endTime! > Self.instant("2026-12-02T00:07:00Z"))
        #expect(try phone.store.walk(id: walk.id)?.outcome == .completed)

        let days = phone.controller.walkedDays()
        #expect(days.today == Self.date("2026-12-02"))
        #expect(days.walkedDays == [Self.date("2026-12-01")])
        #expect(!days.isTodayWalked) // the next date still needs its own Completed Walk
    }

    @Test func duringAWalkAcrossMidnightTheStartDateIsStillOpen() async throws {
        let world = SyncWorld()
        let phone = try world.device("phone")
        world.clock.now = Self.instant("2026-12-01T23:55:00Z")
        try phone.controller.startWalk()
        world.clock.now = Self.instant("2026-12-02T00:05:00Z")
        let days = phone.controller.walkedDays()
        #expect(days.today == Self.date("2026-12-02"))
        #expect(days.status(of: Self.date("2026-12-01")) == .walkInProgress)
        #expect(phone.controller.activeWalk?.localStartDate == Self.date("2026-12-01"))
    }

    // MARK: DAY-02, DAY-05

    @Test func aWalkKeepsItsStartDateWhenThePhoneMovesToAnotherZone() throws {
        let tokyoPhone = try LifecycleHarness(timeZone: Self.tokyo)
        tokyoPhone.clock.now = Self.instant("2026-12-01T20:00:00Z") // 05:00 on 2 December in Tokyo
        try tokyoPhone.controller.startWalk()
        let walk = try #require(tokyoPhone.controller.activeWalk)
        #expect(walk.startDate == "2026-12-02")
        #expect(walk.startTimeZoneIdentifier == "Asia/Tokyo")

        // The phone flies to New York: the Walk keeps its date, and the current date follows the new zone.
        let entries = try tokyoPhone.store.walkedDayEntries().map { Entry(startDate: $0.startDate, outcome: .completed) }
        let days = WalkedDays.evaluate(entries, now: Self.instant("2026-12-02T02:00:00Z"), currentTimeZone: Self.newYork)
        #expect(days.today == Self.date("2026-12-01"))
        #expect(days.walkedDays == [Self.date("2026-12-02")])
        #expect(try tokyoPhone.store.walk(id: walk.id)?.startDate == "2026-12-02")
    }

    // MARK: DAY-06, DAY-07

    @Test func onlyDatesAfterTheFirstWalkedDayCanBeMissed() {
        let days = WalkedDays.evaluate([Self.unfinished("2026-11-20"), Self.completed("2026-11-25"), Self.completed("2026-11-28")],
                                       now: Self.instant("2026-12-01T09:00:00Z"), currentTimeZone: Self.london)
        #expect(days.status(of: Self.date("2026-11-20")) == .beforeFirstWalkedDay)
        #expect(days.status(of: Self.date("2026-11-24")) == .beforeFirstWalkedDay)
        #expect(days.missedDates == [Self.date("2026-11-26"), Self.date("2026-11-27"), Self.date("2026-11-29"), Self.date("2026-11-30")])
        #expect(days.status(of: Self.date("2026-12-01")) == .open) // the current date never counts as missed yet
    }

    @Test func aDateWithAWalkInProgressAtMidnightIsJudgedWhenTheWalkEnds() {
        let now = Self.instant("2026-12-02T00:30:00Z")
        let during = WalkedDays.evaluate([Self.completed("2026-11-30"), Self.inProgress("2026-12-01")], now: now, currentTimeZone: Self.london)
        #expect(during.status(of: Self.date("2026-12-01")) == .walkInProgress)
        #expect(during.missedDates.isEmpty)

        let completed = WalkedDays.evaluate([Self.completed("2026-11-30"), Self.completed("2026-12-01")], now: now, currentTimeZone: Self.london)
        #expect(completed.status(of: Self.date("2026-12-01")) == .walked)

        let unfinished = WalkedDays.evaluate([Self.completed("2026-11-30"), Self.unfinished("2026-12-01")], now: now, currentTimeZone: Self.london)
        #expect(unfinished.status(of: Self.date("2026-12-01")) == .missed)
    }

    // MARK: DAY-08

    @Test func aDateATimeZoneChangeJumpsOverIsNeverMissed() {
        // Honolulu (UTC-10) to Kiritimati (UTC+14) at Honolulu's midnight: 2 December never shows on the phone.
        let timeline = TimeZoneTimeline(entries: [
            .init(since: .distantPast, identifier: Self.honolulu.identifier),
            .init(since: Self.instant("2026-12-02T10:00:00Z"), identifier: Self.kiritimati.identifier),
        ])
        let days = WalkedDays.evaluate([Self.completed("2026-11-30")], now: Self.instant("2026-12-04T22:00:00Z"),
                                       currentTimeZone: Self.kiritimati, timeZones: timeline)
        #expect(days.today == Self.date("2026-12-05"))
        #expect(days.status(of: Self.date("2026-12-02")) == .jumpedOver)
        #expect(days.missedDates == [Self.date("2026-12-01"), Self.date("2026-12-03"), Self.date("2026-12-04")])
    }

    @Test func aDateAZoneSkipsInItsOwnRulesIsNeverMissed() {
        // Samoa moved across the date line at the end of 29 December 2011, so 30 December never happened there.
        let apia = TimeZone(identifier: "Pacific/Apia")!
        let days = WalkedDays.evaluate([Self.completed("2011-12-27")], now: Self.instant("2012-01-01T12:00:00Z"),
                                       currentTimeZone: apia, timeZones: .single(apia))
        #expect(days.status(of: Self.date("2011-12-30")) == .jumpedOver)
        #expect(days.status(of: Self.date("2011-12-29")) == .missed)
        #expect(days.status(of: Self.date("2011-12-31")) == .missed)
    }

    @Test func aDateShownTwiceCanBecomeAWalkedDayInItsSecondOccurrence() {
        // Tokyo to Honolulu: at 10:00 on 3 December in Tokyo the phone shows 15:00 on 2 December again.
        let timeline = TimeZoneTimeline(entries: [
            .init(since: .distantPast, identifier: Self.tokyo.identifier),
            .init(since: Self.instant("2026-12-03T01:00:00Z"), identifier: Self.honolulu.identifier),
        ])
        let now = Self.instant("2026-12-03T03:00:00Z") // 17:00 on 2 December in Honolulu
        let before = WalkedDays.evaluate([Self.completed("2026-11-30")], now: now, currentTimeZone: Self.honolulu, timeZones: timeline)
        #expect(before.today == Self.date("2026-12-02"))
        #expect(before.status(of: Self.date("2026-12-02")) == .open) // the same date, open again, not missed
        #expect(before.status(of: Self.date("2026-12-03")) == .open)

        let after = WalkedDays.evaluate([Self.completed("2026-11-30"), Self.completed("2026-12-02")], now: now,
                                        currentTimeZone: Self.honolulu, timeZones: timeline)
        #expect(after.isTodayWalked)
        #expect(after.status(of: Self.date("2026-12-02")) == .walked)
    }

    @Test func thePhoneRecordsOnlyTimeZoneChanges() throws {
        let defaults = UserDefaults(suiteName: "TimeZoneHistory-\(UUID().uuidString)")!
        let history = TimeZoneHistory(defaults: defaults)
        history.record(Self.london, at: Self.instant("2026-12-01T09:00:00Z"))
        history.record(Self.london, at: Self.instant("2026-12-02T09:00:00Z"))
        history.record(Self.tokyo, at: Self.instant("2026-12-03T09:00:00Z"))
        let entries = history.timeline.entries
        #expect(entries.map(\.identifier) == ["Europe/London", "Asia/Tokyo"])
        #expect(entries.first?.since == .distantPast) // the first zone stands for everything before it
        #expect(entries.last?.since == Self.instant("2026-12-03T09:00:00Z"))
    }

    // MARK: DAY-09

    @Test func theCurrentTimeComesFromTheInjectedClockWithNoTamperCheck() async throws {
        let world = SyncWorld()
        let phone = try world.device("phone")
        world.clock.now = Self.instant("2026-12-10T12:00:00Z")
        try await phone.takeWalk(walkingMinutes: 11)
        // The Walker sets the phone's clock back a week: the engine takes it as it is.
        world.clock.now = Self.instant("2026-12-03T12:00:00Z")
        let days = phone.controller.walkedDays()
        #expect(days.today == Self.date("2026-12-03"))
        #expect(days.walkedDays == [Self.date("2026-12-10")])
        #expect(days.status(of: Self.date("2026-12-10")) == .walked)
    }

    // MARK: Calendar arithmetic

    @Test func localDatesCountDaysAcrossMonthsAndYears() {
        #expect(Self.date("2026-12-31").next == Self.date("2027-01-01"))
        #expect(Self.date("2028-03-01").previous == Self.date("2028-02-29"))
        #expect(Self.date("2027-01-02").days(since: Self.date("2026-12-30")) == 3)
        #expect(Self.date("2026-12-07").addingMonths(-12) == Self.date("2025-12-01"))
        #expect(Self.date("2026-02-14").daysInMonth == 28)
        #expect(Self.date("2026-12-01").weekday == 3) // a Tuesday
    }
}
