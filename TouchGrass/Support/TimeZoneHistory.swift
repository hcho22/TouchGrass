import Foundation

/// Keeps this phone's `TimeZoneTimeline`, so the Walked-day engine can tell a date the phone jumped over from a
/// missed one (`DAY-08`).
///
/// It is a fact about this phone rather than Walker data, so it stays on the device and does not sync: another
/// phone keeps its own.
struct TimeZoneHistory {
    static let key = "TGTimeZoneTimeline"

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    var timeline: TimeZoneTimeline {
        guard let data = defaults.data(forKey: Self.key),
              let timeline = try? JSONDecoder().decode(TimeZoneTimeline.self, from: data) else { return TimeZoneTimeline() }
        return timeline
    }

    /// Notes the phone's time zone at `instant`; nothing is written unless it changed.
    func record(_ timeZone: TimeZone, at instant: Date) {
        var timeline = timeline
        // The first zone ever seen also stands for everything before it.
        let when = timeline.entries.isEmpty ? Date.distantPast : instant
        guard timeline.record(timeZone, at: when), let data = try? JSONEncoder().encode(timeline) else { return }
        defaults.set(data, forKey: Self.key)
    }
}
