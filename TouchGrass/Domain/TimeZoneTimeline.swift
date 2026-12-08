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

    /// Every local date the phone showed between `start` and `end`, as the time zones in effect showed them.
    ///
    /// A time zone's own rule changes are included: a zone that skipped a date (as Samoa did in 2011) never shows it.
    func shownDates(from start: Date, to end: Date, current: TimeZone) -> Set<LocalDate> {
        guard start <= end else { return [] }
        var segments: [(from: Date, to: Date, zone: TimeZone)] = []
        let all = entries.isEmpty ? [Entry(since: .distantPast, identifier: current.identifier)] : entries
        for (index, entry) in all.enumerated() {
            let from = index == 0 ? Date.distantPast : entry.since
            let to = index + 1 < all.count ? all[index + 1].since : Date.distantFuture
            segments.append((from, to, entry.timeZone))
        }
        // The phone's zone right now holds from now on, even before the app has recorded it.
        if let last = segments.last, last.zone.identifier != current.identifier {
            segments[segments.count - 1].to = end
            segments.append((end, .distantFuture, current))
        }

        var shown = Set<LocalDate>()
        for segment in segments {
            let from = max(segment.from, start)
            // A segment ends just before the next one starts: the instant of a change already shows the new zone.
            let to = min(segment.to.addingTimeInterval(-0.001), end)
            guard from <= to else { continue }
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = segment.zone
            var cursor = from
            while cursor <= to {
                shown.insert(LocalDate(cursor, in: segment.zone))
                guard let day = calendar.dateInterval(of: .day, for: cursor), day.end > cursor else { break }
                cursor = day.end
            }
        }
        return shown
    }
}
