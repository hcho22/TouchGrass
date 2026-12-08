#if DEBUG
import Foundation

/// Fills an empty store with a history of dates that ends yesterday, so the Streak, Streak Freezes, Growth, and
/// Wilting can be seen and tested in the simulator without waiting real days (`-TGSeedProgress`, the M4 demo).
///
/// The script is a list of runs, oldest first, each a letter and a count of dates, such as `w7 m1`:
/// - `w`: a Walked day, with one Completed Walk at noon.
/// - `u`: a date with only an Unfinished Walk.
/// - `m`: a date with no Walk.
/// - `f`: a date covered by a Streak Freeze, spent the evening before (it needs one held then).
///
/// The last run ends on the date before the current one. `-TGPlantName Fern` also names the Plant.
enum ProgressSeed {
    /// The first date a script covers, which `-TGOnboarded` uses as the onboarding date, as for a Walker who started
    /// then (`ONB-08`).
    static func firstDate(script: String, now: Date, timeZone: TimeZone = .current) -> LocalDate? {
        let total = script.split(separator: " ").compactMap { Int($0.dropFirst()) }.filter { $0 > 0 }.reduce(0, +)
        return total > 0 ? LocalDate(now, in: timeZone).adding(days: -total) : nil
    }

    static func fill(store: WalkStore, script: String, plantName: String?, now: Date, timeZone: TimeZone = .current) {
        guard (try? store.isEmpty()) == true else { return }
        let runs = script.split(separator: " ").compactMap { token -> (Character, Int)? in
            guard let kind = token.first, let count = Int(token.dropFirst()), count > 0 else { return nil }
            return (kind, count)
        }
        let total = runs.reduce(0) { $0 + $1.1 }
        let today = LocalDate(now, in: timeZone)
        var date = today.adding(days: -total)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        func instant(_ date: LocalDate, hour: Int) -> Date {
            calendar.date(from: DateComponents(year: date.year, month: date.month, day: date.day, hour: hour)) ?? now
        }
        var spends: [(LocalDate, Date)] = []
        for (kind, count) in runs {
            for _ in 0..<count {
                let start = instant(date, hour: 12)
                switch kind {
                case "w", "u":
                    let walk = Walk(startTime: start, timeZone: timeZone)
                    let completed = kind == "w"
                    walk.walkingSeconds = completed ? 12 * 60 : 6 * 60
                    walk.endTime = start.addingTimeInterval(walk.walkingSeconds + 60)
                    walk.endReasonRawValue = WalkEndReason.finished.rawValue
                    walk.outcomeRawValue = (completed ? WalkOutcome.completed : .unfinished).rawValue
                    if completed { walk.barMetAt = start.addingTimeInterval(10 * 60) }
                    store.insert(walk)
                case "f":
                    spends.append((date, instant(date.previous, hour: 20)))
                default:
                    break
                }
                date = date.next
            }
        }
        try? store.commit()
        for (covered, spentAt) in spends {
            _ = try? store.recordStreakFreezeSpend(covering: covered, at: spentAt)
        }
        if let plantName, !plantName.isEmpty, (try? store.plants().isEmpty) == true {
            _ = try? store.createPlant(named: plantName, at: now)
        }
    }
}
#endif
