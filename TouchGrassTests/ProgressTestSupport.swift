import Foundation
@testable import TouchGrass

/// Builds Walk and Streak Freeze records for the Progress engine, by local date in London, where December is on
/// UTC, so an instant such as `at("2026-12-01", "12:00")` reads the same in both.
enum ProgressRecords {
    static let london = TimeZone(identifier: "Europe/London")!
    static let tokyo = TimeZone(identifier: "Asia/Tokyo")!
    static let honolulu = TimeZone(identifier: "Pacific/Honolulu")!
    static let kiritimati = TimeZone(identifier: "Pacific/Kiritimati")!

    static func date(_ string: String) -> LocalDate { LocalDate(string)! }

    /// An instant at a local time on a date in `zone`.
    static func at(_ date: String, _ time: String = "12:00", in zone: TimeZone = london) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let day = Self.date(date)
        let parts = time.split(separator: ":").compactMap { Int($0) }
        return calendar.date(from: DateComponents(
            year: day.year, month: day.month, day: day.day,
            hour: parts[0], minute: parts[1], second: parts.count > 2 ? parts[2] : 0
        ))!
    }

    static func instant(_ iso: String) -> Date { try! Date(iso, strategy: .iso8601) }

    /// A Completed Walk that starts at `time` on `date` and meets the bar 10 minutes later.
    static func walk(_ date: String, _ time: String = "12:00", in zone: TimeZone = london, id: UUID = UUID()) -> ProgressEngine.Walk {
        let start = at(date, time, in: zone)
        return ProgressEngine.Walk(
            id: id, startDate: Self.date(date), endTime: start.addingTimeInterval(15 * 60), outcome: .completed,
            barMetAt: start.addingTimeInterval(10 * 60)
        )
    }

    static func unfinished(_ date: String, _ time: String = "12:00", in zone: TimeZone = london) -> ProgressEngine.Walk {
        let start = at(date, time, in: zone)
        return ProgressEngine.Walk(id: UUID(), startDate: Self.date(date), endTime: start.addingTimeInterval(6 * 60), outcome: .unfinished, barMetAt: nil)
    }

    static func inProgress(_ date: String, _ time: String = "12:00", in zone: TimeZone = london) -> ProgressEngine.Walk {
        ProgressEngine.Walk(id: UUID(), startDate: Self.date(date), endTime: nil, outcome: nil, barMetAt: nil)
    }

    /// A Completed Walk on each of `count` dates from `first`.
    static func walks(from first: String, days count: Int) -> [ProgressEngine.Walk] {
        (0..<count).map { walk(date(first).adding(days: $0).description) }
    }

    static func spend(_ date: String, at instant: Date, takenBackAt: Date? = nil, id: UUID = UUID()) -> ProgressEngine.Spend {
        ProgressEngine.Spend(id: id, coveredDate: Self.date(date), spentAt: instant, withdrawnAt: takenBackAt)
    }

    static func evaluate(
        _ walks: [ProgressEngine.Walk],
        _ spends: [ProgressEngine.Spend] = [],
        now: Date,
        zone: TimeZone = london,
        timeline: TimeZoneTimeline? = nil
    ) -> WalkerProgress {
        ProgressEngine.evaluate(walks: walks, spends: spends, now: now, currentTimeZone: zone, timeZones: timeline ?? .single(zone))
    }
}

extension SyncDevice {
    /// Takes one Completed Walk at noon on each of `count` dates, starting on `first`, on the shared clock.
    func walkDays(from first: LocalDate, count: Int) async throws {
        for offset in 0..<count {
            clock.now = ProgressRecords.at(first.adding(days: offset).description, "12:00")
            try await takeWalk(walkingMinutes: 10)
        }
    }
}
