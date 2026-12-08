import Foundation

/// The app's source of the current time.
///
/// Production uses the phone's clock as it is (`DAY-09`); tests and debug builds can inject another one.
struct AppClock {
    var now: () -> Date
    /// How often a Walk in the foreground refreshes its display (`WALK-16` asks for at least every 5 seconds).
    var tickInterval: Duration
    /// How many times faster than real time this clock runs: 1 except in debug builds that speed it up.
    var scale: Double = 1

    static let system = AppClock(now: { Date() }, tickInterval: .seconds(1))

    /// The real time until this clock shows `instant`, for timers the system runs on its own clock, such as a
    /// notification's delay; never less than a second.
    func realInterval(until instant: Date) -> TimeInterval {
        max(1, instant.timeIntervalSince(now()) / max(scale, 1))
    }
}
