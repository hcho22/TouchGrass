import Foundation
import Synchronization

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
        let components = Self.calendar(in: timeZone).dateComponents([.year, .month, .day], from: instant)
        self.init(year: components.year ?? 1970, month: components.month ?? 1, day: components.day ?? 1)
    }

    init?(_ string: String) {
        let parts = string.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3, (1...12).contains(parts[1]), (1...31).contains(parts[2]) else { return nil }
        self.init(year: parts[0], month: parts[1], day: parts[2])
    }

    /// A Gregorian calendar in `timeZone`, made once per zone: making one is slow enough to matter when the
    /// Progress engine reads hundreds of dates.
    static func calendar(in timeZone: TimeZone) -> Calendar {
        calendars.withLock { cache in
            if let calendar = cache[timeZone.identifier] { return calendar }
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = timeZone
            cache[timeZone.identifier] = calendar
            return calendar
        }
    }

    private static let calendars = Mutex<[String: Calendar]>([:])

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
/// It counts whole days on the proleptic Gregorian calendar with plain integer arithmetic, so adding days never meets a
/// daylight-saving change or a time-zone jump, and the Progress engine can walk years of dates quickly.
nonisolated extension LocalDate {
    /// Days since 1 January 1970 (negative before it), by Howard Hinnant's `days_from_civil`.
    var dayNumber: Int {
        let y = month <= 2 ? year - 1 : year
        let era = (y >= 0 ? y : y - 399) / 400
        let yearOfEra = y - era * 400
        let dayOfYear = (153 * (month + (month > 2 ? -3 : 9)) + 2) / 5 + day - 1
        let dayOfEra = yearOfEra * 365 + yearOfEra / 4 - yearOfEra / 100 + dayOfYear
        return era * 146_097 + dayOfEra - 719_468
    }

    /// The date `dayNumber` days after 1 January 1970, by Howard Hinnant's `civil_from_days`.
    init(dayNumber: Int) {
        let z = dayNumber + 719_468
        let era = (z >= 0 ? z : z - 146_096) / 146_097
        let dayOfEra = z - era * 146_097
        let yearOfEra = (dayOfEra - dayOfEra / 1_460 + dayOfEra / 36_524 - dayOfEra / 146_096) / 365
        let dayOfYear = dayOfEra - (365 * yearOfEra + yearOfEra / 4 - yearOfEra / 100)
        let monthIndex = (5 * dayOfYear + 2) / 153
        let day = dayOfYear - (153 * monthIndex + 2) / 5 + 1
        let month = monthIndex < 10 ? monthIndex + 3 : monthIndex - 9
        self.init(year: yearOfEra + era * 400 + (month <= 2 ? 1 : 0), month: month, day: day)
    }

    func adding(days: Int) -> LocalDate {
        LocalDate(dayNumber: dayNumber + days)
    }

    var next: LocalDate { adding(days: 1) }
    var previous: LocalDate { adding(days: -1) }

    /// Whole days from `other` to this date: 1 when this date is the day after `other`.
    func days(since other: LocalDate) -> Int {
        dayNumber - other.dayNumber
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
        firstOfMonth.addingMonths(1).days(since: firstOfMonth)
    }

    /// The day of the week, 1 for Sunday to 7 for Saturday, as `Calendar` numbers them.
    var weekday: Int {
        // 1 January 1970 was a Thursday.
        ((dayNumber % 7 + 7) % 7 + 4) % 7 + 1
    }

    /// The dates from this one to `last`, both included; empty when `last` is earlier.
    func through(_ last: LocalDate) -> [LocalDate] {
        guard self <= last else { return [] }
        let first = dayNumber
        return (first...last.dayNumber).map(LocalDate.init(dayNumber:))
    }

    /// An instant on this date in `timeZone`, for formatting it for the Walker: midday, which exists on every date.
    func representativeInstant(in timeZone: TimeZone = .current) -> Date {
        Self.calendar(in: timeZone).date(from: DateComponents(year: year, month: month, day: day, hour: 12))
            ?? Date(timeIntervalSince1970: TimeInterval(dayNumber) * 86_400 + 43_200)
    }
}
