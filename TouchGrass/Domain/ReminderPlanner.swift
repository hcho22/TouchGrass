import Foundation

/// The fixed rules of the daily reminder and the in-Walk nudge (section 6.10).
nonisolated enum ReminderRules {
    /// The reminder time onboarding starts from: 8:00 in the morning, as minutes after local midnight (`ONB-03`, `OQ-24`).
    static let defaultMinutes = 8 * 60

    /// How many dates ahead reminders are scheduled, today included.
    ///
    /// Each is a separate local notification, so reminders keep arriving while the app stays closed (`REM-07`), and
    /// each date's line can follow the state the Plant will be in that day (`REM-04`, `REM-05`). They are planned again
    /// every time the app is opened or anything they depend on changes; a Walker who stops opening the app gets two
    /// weeks of reminders and then quiet, which keeps well under the system's limit of 64 pending notifications.
    static let daysAhead = 14

    /// The in-Walk nudge arrives this long after a Walk started if it has no Sighting yet (`REM-09`, `OQ-05`).
    static let nudgeDelay: TimeInterval = 11 * 60

    /// Prefix of every daily reminder's notification identifier; the rest is the date, so a date has at most one.
    static let reminderPrefix = "reminder."
    /// The identifier of the in-Walk nudge for a Walk.
    static func nudgeIdentifier(walkID: UUID) -> String { "nudge.\(walkID.uuidString)" }

    static func reminderIdentifier(for date: LocalDate) -> String { reminderPrefix + date.description }

    /// The valid range of a reminder time, in minutes after local midnight.
    static func clampedMinutes(_ minutes: Int) -> Int { min(max(minutes, 0), 24 * 60 - 1) }
}

/// What a date's reminder says (`REM-04`, `REM-05`). Each case names a family of lines; `variant` picks one.
nonisolated enum ReminderLine: Equatable, Sendable {
    /// Before the first Walked day, while the Plant is a seed (`PLANT-04`).
    case seed(variant: Int)
    case growing(variant: Int)
    /// The Plant is Wilting after a missed date (`PLANT-06`).
    case wilting(variant: Int)
    /// A missed date can still be covered by a held Streak Freeze until the end of `lastDate` (`REM-05`).
    case coverableMiss(date: LocalDate, lastDate: LocalDate, variant: Int)

    /// How many lines each family has in the string catalog; the planner rotates through them.
    static let seedCount = 4
    static let growingCount = 8
    static let wiltingCount = 4
    static let coverableMissCount = 2
}

/// One date's reminder, ready to hand to the system.
nonisolated struct PlannedReminder: Equatable, Sendable {
    var date: LocalDate
    /// The picked time on `date`, with no time zone, so the system fires it at that time on whatever the phone's local
    /// clock is then, including after a time-zone change (`REM-08`).
    var fireComponents: DateComponents
    /// The instant it fires if the phone stays in the time zone it was planned in.
    var fireDate: Date
    var line: ReminderLine

    var identifier: String { ReminderRules.reminderIdentifier(for: date) }
}

/// Plans the daily reminders: at most one per date, at the picked time, never on a date that is already a Walked day
/// at that time, each with a line that fits the Plant's state at that moment (`REM-01`, `REM-03`, `REM-04`, `REM-05`).
///
/// It is pure: the same records, clock, and time zones always give the same plan, so it is tested with no system and
/// recomputed from scratch whenever anything it reads changes.
nonisolated enum ReminderPlanner {
    nonisolated struct Input: Sendable {
        var now: Date
        var timeZone: TimeZone
        var timeZones: TimeZoneTimeline
        /// The picked time, as minutes after local midnight.
        var reminderMinutes: Int
        var walks: [ProgressEngine.Walk]
        var spends: [ProgressEngine.Spend]
    }

    static func plan(_ input: Input) -> [PlannedReminder] {
        let minutes = ReminderRules.clampedMinutes(input.reminderMinutes)
        let today = LocalDate(input.now, in: input.timeZone)
        let walks = input.walks.map(Self.assumingCompletion)
        var plan: [PlannedReminder] = []
        for offset in 0..<ReminderRules.daysAhead {
            let date = today.adding(days: offset)
            let components = DateComponents(year: date.year, month: date.month, day: date.day, hour: minutes / 60, minute: minutes % 60)
            guard let fireDate = fireDate(components, on: date, in: input.timeZone), fireDate > input.now else { continue }
            // The Plant as it will be at that moment if nothing else happens before then.
            let progress = ProgressEngine.evaluate(
                walks: walks, spends: input.spends, now: fireDate, currentTimeZone: input.timeZone, timeZones: input.timeZones
            )
            // A date that is already a Walked day gets no reminder (`REM-03`, `OQ-23`).
            guard progress.today == date, !progress.walkedDays.contains(date) else { continue }
            plan.append(PlannedReminder(date: date, fireComponents: components, fireDate: fireDate, line: line(for: progress, on: date, in: input.timeZone)))
        }
        return plan
    }

    /// The line for `date`, from the Plant's state when the reminder fires.
    ///
    /// Lines rotate by date, so consecutive dates in the same state always read differently (`REM-04`).
    static func line(for progress: WalkerProgress, on date: LocalDate, in timeZone: TimeZone) -> ReminderLine {
        let day = date.dayNumber
        func rotate(_ count: Int) -> Int { ((day % count) + count) % count }
        if let miss = progress.missToCover {
            // The deadline is the end of a date; the last date to spend the Streak Freeze is the one just before it.
            let lastDate = LocalDate(miss.deadline.addingTimeInterval(-1), in: timeZone)
            return .coverableMiss(date: miss.date, lastDate: lastDate, variant: rotate(ReminderLine.coverableMissCount))
        }
        if progress.isWilting { return .wilting(variant: rotate(ReminderLine.wiltingCount)) }
        if progress.stage == nil { return .seed(variant: rotate(ReminderLine.seedCount)) }
        return .growing(variant: rotate(ReminderLine.growingCount))
    }

    /// The instant `components` names on `date` in `timeZone`. A time that a daylight-saving change skips resolves to
    /// the same wall-clock distance after the change, as the system does for a calendar trigger.
    static func fireDate(_ components: DateComponents, on date: LocalDate, in timeZone: TimeZone) -> Date? {
        let calendar = LocalDate.calendar(in: timeZone)
        guard let instant = calendar.date(from: components) else { return nil }
        // A time-zone rule that skips the whole date (such as Samoa in 2011) leaves no reminder for it.
        return LocalDate(instant, in: timeZone) == date ? instant : nil
    }

    /// A Walk in progress that already met both conditions is a Completed Walk however it ends (`WALK-09`), so its date
    /// is planned as a Walked day from that moment.
    private static func assumingCompletion(_ walk: ProgressEngine.Walk) -> ProgressEngine.Walk {
        guard walk.endTime == nil, let met = walk.barMetAt else { return walk }
        var completed = walk
        completed.endTime = met
        completed.outcome = .completed
        return completed
    }
}
