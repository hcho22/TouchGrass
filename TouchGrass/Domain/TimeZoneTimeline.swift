import Foundation

/// The time zones this phone has been in, and from when, as far as the app has seen them.
///
/// The Walked-day engine uses it to tell which local dates the phone actually showed (`DAY-08`): a date that a
/// time-zone change jumps over entirely is never a missed date. Changes are recorded when the app sees them, so a
/// change made while the app was not running counts from the moment the app next became active.
nonisolated struct TimeZoneTimeline: Equatable, Sendable, Codable {
    nonisolated struct Entry: Equatable, Sendable, Codable {
        /// When the phone was first seen in this time zone.
        var since: Date
        var identifier: String

        var timeZone: TimeZone { TimeZone(identifier: identifier) ?? .gmt }
    }

    /// Ordered by `since`. The first entry also covers everything before it.
    private(set) var entries: [Entry]

    init(entries: [Entry] = []) {
        self.entries = entries.sorted { $0.since < $1.since }
    }

    /// A phone that has only ever been in one time zone.
    static func single(_ timeZone: TimeZone) -> TimeZoneTimeline {
        TimeZoneTimeline(entries: [Entry(since: .distantPast, identifier: timeZone.identifier)])
    }

    /// Notes that the phone is in `timeZone` at `instant`; returns whether that is a change.
    @discardableResult
    mutating func record(_ timeZone: TimeZone, at instant: Date) -> Bool {
        guard entries.last?.identifier != timeZone.identifier else { return false }
        // A clock set back can make a new observation older than the last one; keep the order by time anyway.
        entries.append(Entry(since: max(instant, entries.last?.since ?? instant), identifier: timeZone.identifier))
        return true
    }

    /// One stretch of time and the zone the phone was in during it, as `from ..< to`.
    nonisolated struct Segment: Equatable, Sendable {
        var from: Date
        var to: Date
        var zone: TimeZone
    }

    /// The zones in effect over all time: the recorded ones, then the phone's current zone from `now` on when the
    /// app has not recorded it yet. The first segment also covers everything before it.
    func segments(now: Date, current: TimeZone) -> [Segment] {
        let all = entries.isEmpty ? [Entry(since: .distantPast, identifier: current.identifier)] : entries
        var segments: [Segment] = []
        for (index, entry) in all.enumerated() {
            let from = index == 0 ? Date.distantPast : entry.since
            let to = index + 1 < all.count ? all[index + 1].since : Date.distantFuture
            segments.append(Segment(from: from, to: to, zone: entry.timeZone))
        }
        // The phone's zone right now holds from now on, even before the app has recorded it.
        if let last = segments.last, last.zone.identifier != current.identifier {
            segments[segments.count - 1].to = max(now, last.from)
            segments.append(Segment(from: max(now, last.from), to: .distantFuture, zone: current))
        }
        return segments
    }

    /// The zone the phone was in at `instant`, from `segments(now:current:)` (`DAY-05`).
    static func zone(at instant: Date, segments: [Segment]) -> TimeZone? {
        segments.last { $0.from <= instant }?.zone
    }

    /// The end of `date`: the moment after which the phone never shows `date` or an earlier date again (`DAY-05`).
    ///
    /// It is local midnight at the end of the date in the zone the phone was in then. A date a time-zone change makes
    /// the phone show a second time ends after its second occurrence (`DAY-08`), and a date the phone jumped over
    /// ends at the jump.
    static func end(of date: LocalDate, segments: [Segment]) -> Date {
        var end = Date.distantPast
        for segment in segments where segment.from < segment.to {
            let next = Self.startOfDay(date.next, in: segment.zone)
            // This stretch showed `date` or an earlier one for a while: from its start until the next date began.
            if segment.from < next { end = max(end, min(segment.to, next)) }
        }
        return end
    }

    /// The first moment of `date` in `zone`, or of the first date after it that the zone shows.
    static func startOfDay(_ date: LocalDate, in zone: TimeZone) -> Date {
        let calendar = LocalDate.calendar(in: zone)
        let components = DateComponents(year: date.year, month: date.month, day: date.day)
        guard let guess = calendar.date(from: components) else { return date.representativeInstant(in: zone) }
        // A date a zone skipped entirely resolves into the next one; the start of that day is still the right
        // boundary, since every instant before it shows an earlier date.
        return calendar.startOfDay(for: guess)
    }

    /// Whether the phone showed `date` at some moment before `now`, as the time zones in effect showed it.
    ///
    /// A date a time-zone change jumps over is never shown, and neither is a date a zone's own rules skip (as Samoa
    /// skipped 30 December 2011).
    static func wasShown(_ date: LocalDate, segments: [Segment], before now: Date) -> Bool {
        for segment in segments where segment.from < segment.to {
            let start = startOfDay(date, in: segment.zone)
            // The zone skipped this date altogether.
            guard LocalDate(start, in: segment.zone) == date else { continue }
            let end = startOfDay(date.next, in: segment.zone)
            if max(start, segment.from) < min(end, segment.to, now) { return true }
        }
        return false
    }
}
