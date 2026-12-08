#if DEBUG
import Foundation

/// Moves the app to another time zone at an instant of the app clock, the way iOS does when the phone travels, for the
/// time-zone edge cases in the UI tests (M6-T6, `DAY-05`, `DAY-08`, `REM-08`).
///
/// Launch with `-TGTimeZoneChange Pacific/Kiritimati@2026-12-07T11:30:00Z`: the app starts in the zone the `TZ`
/// environment variable names, and switches at that instant of the app clock (`-TGClockStart`, `-TGTimeScale`).
/// Relaunching after that instant switches at once.
nonisolated struct DebugTimeZoneChange: Sendable, Equatable {
    var zone: TimeZone
    var instant: Date

    /// Reads `Zone/Identifier@ISO-8601 instant`.
    init?(_ value: String?) {
        guard let value, let separator = value.lastIndex(of: "@"),
              let zone = TimeZone(identifier: String(value[..<separator])),
              let instant = try? Date(String(value[value.index(after: separator)...]), strategy: .iso8601) else { return nil }
        self.zone = zone
        self.instant = instant
    }

    /// Waits for the instant on `now`, then switches.
    @MainActor
    func run(now: () -> Date) async {
        while now() < instant {
            try? await Task.sleep(for: .milliseconds(200))
            if Task.isCancelled { return }
        }
        Self.switchTo(zone)
    }

    /// Changes the process's time zone everywhere it is read: `TimeZone.current` and `.autoupdatingCurrent`, calendars,
    /// and formatters, then tells the app as the system does.
    @MainActor
    static func switchTo(_ zone: TimeZone) {
        setenv("TZ", zone.identifier, 1)
        tzset()
        NSTimeZone.resetSystemTimeZone()
        NotificationCenter.default.post(name: .NSSystemTimeZoneDidChange, object: nil)
    }
}
#endif
