import Foundation

/// A local calendar date, such as the date a Walk started in the phone's time zone at that moment.
///
/// It is stored as `yyyy-MM-dd` and never recomputed from an instant later,
/// so a time-zone change cannot move a Walk to another date (`DAY-02`).
nonisolated struct LocalDate: Hashable, Comparable, Sendable, CustomStringConvertible {
    let year: Int
    let month: Int
    let day: Int

    init(year: Int, month: Int, day: Int) {
        self.year = year
        self.month = month
        self.day = day
    }

    init(_ instant: Date, in timeZone: TimeZone) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let components = calendar.dateComponents([.year, .month, .day], from: instant)
        self.init(year: components.year ?? 1970, month: components.month ?? 1, day: components.day ?? 1)
    }

    init?(_ string: String) {
        let parts = string.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3, (1...12).contains(parts[1]), (1...31).contains(parts[2]) else { return nil }
        self.init(year: parts[0], month: parts[1], day: parts[2])
    }

    var description: String {
        String(format: "%04d-%02d-%02d", year, month, day)
    }

    static func < (lhs: LocalDate, rhs: LocalDate) -> Bool {
        (lhs.year, lhs.month, lhs.day) < (rhs.year, rhs.month, rhs.day)
    }
}

// MARK: Calendar arithmetic

/// Date arithmetic on the calendar itself, which is the same in every time zone.
///
/// Each date is anchored at noon UTC, so adding days never meets a daylight-saving change or a time-zone jump.
nonisolated extension LocalDate {
    private static let utcCalendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    /// Noon UTC on this date: an instant that names this date in UTC, for arithmetic only.
    private var anchor: Date {
        Self.utcCalendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12)) ?? .distantPast
    }

    func adding(days: Int) -> LocalDate {
        LocalDate(Self.utcCalendar.date(byAdding: .day, value: days, to: anchor) ?? anchor, in: TimeZone(identifier: "UTC")!)
    }

    var next: LocalDate { adding(days: 1) }
    var previous: LocalDate { adding(days: -1) }

    /// Whole days from `other` to this date: 1 when this date is the day after `other`.
    func days(since other: LocalDate) -> Int {
        Self.utcCalendar.dateComponents([.day], from: other.anchor, to: anchor).day ?? 0
    }

    /// The first date of this date's month.
    var firstOfMonth: LocalDate { LocalDate(year: year, month: month, day: 1) }

    /// The first date of the month `count` months later (earlier when negative).
    func addingMonths(_ count: Int) -> LocalDate {
        let total = year * 12 + (month - 1) + count
        return LocalDate(year: total / 12, month: total % 12 + 1, day: 1)
    }

    /// The number of dates in this date's month.
    var daysInMonth: Int {
        Self.utcCalendar.range(of: .day, in: .month, for: anchor)?.count ?? 30
    }

    /// The day of the week, 1 for Sunday to 7 for Saturday, as `Calendar` numbers them.
    var weekday: Int {
        Self.utcCalendar.component(.weekday, from: anchor)
    }

    /// The dates from this one to `last`, both included; empty when `last` is earlier.
    func through(_ last: LocalDate) -> [LocalDate] {
        guard self <= last else { return [] }
        return (0...last.days(since: self)).map { adding(days: $0) }
    }

    /// An instant on this date in `timeZone`, for formatting it for the Walker: midday, which exists on every date.
    func representativeInstant(in timeZone: TimeZone = .current) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12)) ?? anchor
    }
}
