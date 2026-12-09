import Foundation

/// Where UI tests start the app clock (`-TGClockStart`): noon today on this phone.
///
/// Started from the real time instead, a 60x clock launched late in the evening crosses midnight within seconds, so the
/// app's today no longer matches the seeded history ending yesterday or the test's own dates. Noon leaves 12 hours of
/// app time, 12 real minutes at 60x. Relaunches in the same test pass the same start, so the clock carries on.
enum UITestClock {
    static var noonToday: String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        return calendar.date(bySettingHour: 12, minute: 0, second: 0, of: Date())!.ISO8601Format()
    }
}
