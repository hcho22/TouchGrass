import Foundation

/// The app's source of the current time.
///
/// Production uses the phone's clock as it is (`DAY-09`); tests and debug builds can inject another one.
struct AppClock {
    var now: () -> Date
    /// How often a Walk in the foreground refreshes its display (`WALK-16` asks for at least every 5 seconds).
    var tickInterval: Duration

    static let system = AppClock(now: { Date() }, tickInterval: .seconds(1))
}
