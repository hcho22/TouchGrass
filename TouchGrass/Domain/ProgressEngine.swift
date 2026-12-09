import Foundation

/// The Streak, Streak Freezes, Growth, and Wilting, computed from Walk records, Streak Freeze spend records, the
/// current time, and the time zones the phone has been in (sections 6.5 to 6.7).
///
/// Nothing here is stored (`DATA-03`). The engine replays everything that ever happened in time order (Walks
/// becoming Completed Walks, dates ending, Streak Freezes spent and taken back, deadlines passing) and reads the
/// values off the end of the replay. The replay depends only on the records and the clock, so every device that
/// holds the same records reaches the same values, including right after a merge (`SYNC-06`, `SYNC-07`).
nonisolated enum ProgressEngine {
    /// What the engine needs to know about one Walk.
    nonisolated struct Walk: Sendable, Equatable {
        var id: UUID
        /// The local date the Walk started on, stored with it and never recomputed (`DAY-02`).
        var startDate: LocalDate
        /// `nil` while the Walk is in progress.
        var endTime: Date?
        /// `nil` while the Walk is in progress; settled once when it ends (`WALK-09`).
        var outcome: WalkOutcome?
        /// The moment the Walk met both conditions of `WALK-09`.
        var barMetAt: Date?

        /// The moment a Completed Walk became one, which is when its date became a Walked day.
        var completedAt: Date? {
            guard outcome == .completed else { return nil }
            return barMetAt ?? endTime
        }
    }

    /// One Streak Freeze spend record (`FRZ-11`).
    nonisolated struct Spend: Sendable, Equatable {
        var id: UUID
        var coveredDate: LocalDate
        var spentAt: Date
        /// When an advance spend was taken back (`FRZ-06`).
        var withdrawnAt: Date?
    }

    /// Replays the records up to `now`.
    ///
    /// - Parameters:
    ///   - currentTimeZone: The phone's time zone now, which decides the current date and the end of each date from
    ///     now on (`DAY-05`).
    ///   - timeZones: The zones the phone has been in, which decide when each past date ended and which dates the
    ///     phone never showed (`DAY-08`).
    static func evaluate(
        walks: [Walk],
        spends: [Spend],
        now: Date,
        currentTimeZone: TimeZone,
        timeZones: TimeZoneTimeline = TimeZoneTimeline()
    ) -> WalkerProgress {
        var replay = Replay(timeZones: timeZones, now: now, currentTimeZone: currentTimeZone)
        for event in events(walks: walks, spends: spends, replay: replay) where event.instant <= now {
            replay.apply(event)
        }
        return replay.result(walkedDays: WalkedDays.walkedDays(in: walks.map { .init(startDate: $0.startDate, outcome: $0.outcome) }))
    }

    // MARK: Events

    /// Something that happened at one instant and may change the Streak, Streak Freezes, or Growth.
    nonisolated struct Event: Sendable {
        enum Kind: Sendable {
            /// A Walk became a Completed Walk. `makesWalkedDay` is set for the first one of its date (`DAY-04`).
            case completion(walkID: UUID, date: LocalDate, makesWalkedDay: Bool)
            /// A deadline to cover a missed date passed (`FRZ-05`).
            case deadline(LocalDate)
            /// A date ended, or its last Walk in progress ended after it, so it can be judged (`DAY-06`, `DAY-07`).
            case judge(LocalDate, deadline: Date)
            case spend(Spend)
            case withdrawal(Spend)
        }

        var instant: Date
        var kind: Kind
        /// Orders events at the same instant and of the same kind the same way on every device.
        fileprivate var tiebreak: String

        init(instant: Date, kind: Kind) {
            self.instant = instant
            self.kind = kind
            tiebreak = switch kind {
            case .completion(let id, _, _): id.uuidString
            case .deadline(let date), .judge(let date, _): date.description
            case .spend(let spend), .withdrawal(let spend): spend.id.uuidString
            }
        }

        /// At one instant a deadline passes before anything is spent, so "until the end of the following date" means
        /// strictly before it (`FRZ-05`).
        fileprivate var order: Int {
            switch kind {
            case .completion: 0
            case .deadline: 1
            case .judge: 2
            case .spend: 3
            case .withdrawal: 4
            }
        }
    }

    static func events(walks: [Walk], spends: [Spend], replay: Replay) -> [Event] {
        var events: [Event] = []

        // Each Completed Walk; the earliest of each date makes it a Walked day.
        var firstCompletion: [LocalDate: (at: Date, id: UUID)] = [:]
        for walk in walks {
            guard let at = walk.completedAt else { continue }
            if let first = firstCompletion[walk.startDate], (first.at, first.id.uuidString) <= (at, walk.id.uuidString) { continue }
            firstCompletion[walk.startDate] = (at, walk.id)
        }
        for walk in walks {
            guard let at = walk.completedAt else { continue }
            let makesWalkedDay = firstCompletion[walk.startDate]?.id == walk.id
            events.append(Event(instant: at, kind: .completion(walkID: walk.id, date: walk.startDate, makesWalkedDay: makesWalkedDay)))
        }

        // Every date after the first Walked day that is not one can be missed (`DAY-06`).
        let walked = Set(firstCompletion.keys)
        if let first = walked.min() {
            let today = replay.today
            let shown = { (date: LocalDate) in TimeZoneTimeline.wasShown(date, segments: replay.segments, before: replay.now) }
            let walksByDate = Dictionary(grouping: walks, by: \.startDate)
            for date in first.next.through(today.previous) where !walked.contains(date) && shown(date) {
                let dateWalks = walksByDate[date] ?? []
                // A date with a Walk still in progress is judged only when that Walk ends (`DAY-07`).
                guard !dateWalks.contains(where: { $0.endTime == nil }) else { continue }
                let judged = dateWalks.compactMap(\.endTime).reduce(replay.end(of: date), max)
                // The deadline is the end of the following date the phone shows: a date a time-zone change jumps over
                // does not use up the time to cover a missed date (`DAY-08`, `FRZ-05`).
                var following = date.next
                while following < today, !shown(following) { following = following.next }
                let deadline = max(replay.end(of: following), judged)
                events.append(Event(instant: judged, kind: .judge(date, deadline: deadline)))
                events.append(Event(instant: deadline, kind: .deadline(date)))
            }
        }

        for spend in spends {
            events.append(Event(instant: spend.spentAt, kind: .spend(spend)))
            if let withdrawnAt = spend.withdrawnAt {
                events.append(Event(instant: withdrawnAt, kind: .withdrawal(spend)))
            }
        }

        return events.sorted { lhs, rhs in
            if lhs.instant != rhs.instant { return lhs.instant < rhs.instant }
            if lhs.order != rhs.order { return lhs.order < rhs.order }
            return lhs.tiebreak < rhs.tiebreak
        }
    }

    // MARK: Spending rules

    /// Whether a Streak Freeze can be spent on `date` right now, given the state at that moment.
    ///
    /// The replay and the screens use this same rule, so a spend the Walker is offered is a spend that counts.
    static func checkSpend(
        on date: LocalDate,
        today: LocalDate,
        walkedDays: Set<LocalDate>,
        coveredDates: [LocalDate: UUID],
        coverableMisses: [LocalDate: Date],
        held: Int
    ) -> SpendCheck {
        // A Walked day cannot be covered, and a date can be covered by at most one Streak Freeze (`FRZ-07`).
        if walkedDays.contains(date) { return .refused(.walkedDay) }
        if coveredDates[date] != nil { return .refused(.alreadyCovered) }
        let kind: SpendKind
        if date >= today {
            // The current date or any of the next 6 (`FRZ-06`, `OQ-16`).
            guard date.days(since: today) <= StreakFreezeRules.advanceDays else { return .refused(.tooFarAhead) }
            kind = .advance
        } else if let deadline = coverableMisses[date] {
            // A missed date, until the end of the following date (`FRZ-05`).
            kind = .missedDate(deadline: deadline)
        } else {
            return .refused(.notCoverable)
        }
        // More spends than Streak Freezes held: the later spend is undone (`SYNC-06`, `OQ-38`).
        guard held > 0 else { return .refused(.noneHeld) }
        return .allowed(kind)
    }
}

/// The fixed rules of Streak Freezes (section 6.6).
nonisolated enum StreakFreezeRules {
    /// The Walker earns one each time the Streak reaches a multiple of this (`FRZ-01`, `OQ-14`).
    static let earnEvery = 7
    /// The Walker holds at most this many (`FRZ-02`).
    static let maximumHeld = 2
    /// An advance spend covers the current date or one of this many dates after it (`FRZ-06`, `OQ-16`).
    static let advanceDays = 6
}

/// What a Streak Freeze spend would be.
nonisolated enum SpendKind: Equatable, Sendable {
    /// Covering a missed date after it ended, before `deadline` (`FRZ-05`).
    case missedDate(deadline: Date)
    /// Covering the current date or a later one in advance (`FRZ-06`).
    case advance
}

nonisolated enum SpendRefusal: Equatable, Sendable {
    /// The date is a Walked day (`FRZ-07`).
    case walkedDay
    /// Another Streak Freeze already covers the date (`FRZ-07`, `SYNC-06`).
    case alreadyCovered
    /// More than 6 dates ahead (`FRZ-06`).
    case tooFarAhead
    /// A past date that is not a missed date that can still save the Streak: its deadline went by, it was never
    /// missed, or the Streak had already broken (`FRZ-05`, `FRZ-08`).
    case notCoverable
    /// No Streak Freeze is held (`SYNC-06`).
    case noneHeld
}

nonisolated enum SpendCheck: Equatable, Sendable {
    case allowed(SpendKind)
    case refused(SpendRefusal)

    var isAllowed: Bool { if case .allowed = self { true } else { false } }
}

/// What happened to one spend record in the replay.
nonisolated enum SpendOutcome: Equatable, Sendable {
    /// It covers its date (`FRZ-11`).
    case covering
    /// Its date became a Walked day, so the Streak Freeze came back, or was not kept when 2 were held (`FRZ-06`).
    case returnedOnWalkedDay(kept: Bool)
    /// The Walker took it back before its date began (`FRZ-06`).
    case takenBack(kept: Bool)
    /// Another device covered the same date first, so this one was never spent (`SYNC-06`).
    case alreadyCovered
    /// More Streak Freezes were spent than were held, and this was one of the later spends, so it was undone and its
    /// date is no longer covered (`SYNC-06`, `OQ-38`).
    case undone
    /// It could not have been spent, for example on a date that became a Walked day on another device first.
    case refused(SpendRefusal)
}

/// A Streak Freeze that arrived: earned, returned, or taken back.
nonisolated enum FreezeArrival: Equatable, Sendable {
    case kept
    /// The Walker already held 2, so it was not kept (`FRZ-02`).
    case notKept
}

/// What a new Walked day brought, for the finish screen (section 7.7, M4-T7).
nonisolated struct WalkedDayMoment: Equatable, Sendable {
    /// The Completed Walk that made the date a Walked day.
    var walkID: UUID
    var date: LocalDate
    var growthBefore: Int
    var growth: Int
    var streak: Int
    /// A Streak Freeze earned because the Streak reached a multiple of 7 (`FRZ-01`).
    var earnedFreeze: FreezeArrival?
    /// The Streak Freeze that covered this date in advance came back (`FRZ-06`).
    var returnedFreeze: FreezeArrival?

    var stageBefore: GrowthStage? { GrowthRules.stage(for: growthBefore) }
    var stage: GrowthStage? { GrowthRules.stage(for: growth) }
    /// The Growth Stage this Walked day reached, if it reached a new one.
    var newStage: GrowthStage? { stage != stageBefore ? stage : nil }
}

/// A missed date that a Streak Freeze can still cover (`FRZ-05`, `FRZ-10`).
nonisolated struct CoverableMiss: Equatable, Sendable {
    var date: LocalDate
    /// The end of the following date: a spend must come before it.
    var deadline: Date
}

/// The Walker's progress at one moment: everything Home, the Plant screen, the finish screen, and the Journal show
/// about the Streak, Streak Freezes, and the Plant.
nonisolated struct WalkerProgress: Equatable, Sendable {
    /// The current date in the phone's current time zone (`DAY-05`).
    var today: LocalDate
    var walkedDays: Set<LocalDate>
    /// The Walked days in the current unbroken sequence (`STRK-01`, `STRK-02`).
    var streak: Int
    /// The highest Streak ever reached (`STRK-06`, `OQ-33`).
    var longestStreak: Int
    /// 0, 1, or 2 (`FRZ-02`).
    var heldStreakFreezes: Int
    /// The dates a Streak Freeze covers, with the spend that covers each (`FRZ-11`).
    var coveredDates: [LocalDate: UUID]
    /// Missed dates that can still be covered, oldest first (`FRZ-05`).
    var coverableMisses: [CoverableMiss]
    var spendOutcomes: [UUID: SpendOutcome]
    /// The spends undone because more were spent than were held, with the date each would have covered (`SYNC-06`).
    var undoneSpends: [UUID: LocalDate]
    var growth: Int
    var isWilting: Bool
    /// The Walked days, each with what it brought.
    var walkedDayMoments: [LocalDate: WalkedDayMoment]
    /// How many times the Streak broke.
    var breaks: Int
    /// The dates that ended without being a Walked day while a Streak Freeze could keep the Streak alive: covered in
    /// advance, or missed while the Streak was above zero and at least one Streak Freeze was held. Misses after the
    /// Streak has already broken are not counted, because no Streak Freeze can save them. The share of them a Streak
    /// Freeze covers is `MEAS-08`.
    var savableMisses: Set<LocalDate>

    static let empty = WalkerProgress(
        today: LocalDate(year: 1970, month: 1, day: 1), walkedDays: [], streak: 0, longestStreak: 0, heldStreakFreezes: 0,
        coveredDates: [:], coverableMisses: [], spendOutcomes: [:], undoneSpends: [:], growth: 0, isWilting: false, walkedDayMoments: [:], breaks: 0,
        savableMisses: []
    )

    /// `nil` while the Plant is a seed (`PLANT-04`).
    var stage: GrowthStage? { GrowthRules.stage(for: growth) }

    /// The missed date the Home banner offers to cover: the one with the nearest deadline, while a Streak Freeze is
    /// held to cover it (`FRZ-10`).
    var missToCover: CoverableMiss? {
        heldStreakFreezes > 0 ? coverableMisses.min { $0.deadline < $1.deadline } : nil
    }

    /// Whether a Streak Freeze can be spent on `date` now (`FRZ-04` to `FRZ-07`).
    func checkSpend(on date: LocalDate) -> SpendCheck {
        ProgressEngine.checkSpend(
            on: date,
            today: today,
            walkedDays: walkedDays,
            coveredDates: coveredDates,
            coverableMisses: Dictionary(coverableMisses.map { ($0.date, $0.deadline) }, uniquingKeysWith: min),
            held: heldStreakFreezes
        )
    }

    /// The spend that covers `date` in advance and can still be taken back: its date has not begun (`FRZ-06`).
    func spendToTakeBack(on date: LocalDate) -> UUID? {
        guard date > today, let id = coveredDates[date], spendOutcomes[id] == .covering else { return nil }
        return id
    }

    /// The moment a Completed Walk brought, when it made its date a Walked day; `nil` for a bonus Walk (`WALK-13`).
    func moment(forWalk walkID: UUID) -> WalkedDayMoment? {
        walkedDayMoments.values.first { $0.walkID == walkID }
    }

}

// MARK: Replay

extension ProgressEngine {
    /// The state of the replay as it moves through time.
    nonisolated struct Replay: Sendable {
        let timeZones: TimeZoneTimeline
        let now: Date
        let currentTimeZone: TimeZone
        let today: LocalDate
        let segments: [TimeZoneTimeline.Segment]

        private var walked: Set<LocalDate> = []
        /// The same Walked days in date order, to count the ones after a date quickly.
        private var walkedInOrder: [LocalDate] = []
        /// The latest date whose miss became final and broke, or would have broken, the Streak (`STRK-03`).
        private var lastFinalMiss: LocalDate?
        private var streak = 0
        private var longest = 0
        private var held = 0
        private var growth = 0
        private var breaks = 0
        private var covered: [LocalDate: UUID] = [:]
        /// Missed dates that a Streak Freeze can still cover, with their deadlines.
        private var coverable: [LocalDate: Date] = [:]
        /// Missed dates that no Streak Freeze covers, with the moment each ended: each makes the Plant wilt (`PLANT-06`).
        private var uncoveredMisses: [LocalDate: Date] = [:]
        private var lastCompletion: Date?
        private var outcomes: [UUID: SpendOutcome] = [:]
        private var undone: [UUID: LocalDate] = [:]
        private var moments: [LocalDate: WalkedDayMoment] = [:]
        private var savable: Set<LocalDate> = []

        init(timeZones: TimeZoneTimeline, now: Date, currentTimeZone: TimeZone) {
            self.timeZones = timeZones
            self.now = now
            self.currentTimeZone = currentTimeZone
            today = LocalDate(now, in: currentTimeZone)
            segments = timeZones.segments(now: now, current: currentTimeZone)
        }

        func end(of date: LocalDate) -> Date {
            TimeZoneTimeline.end(of: date, segments: segments)
        }

        private func localDate(at instant: Date) -> LocalDate {
            LocalDate(instant, in: TimeZoneTimeline.zone(at: instant, segments: segments) ?? currentTimeZone)
        }

        /// How many Walked days so far come after `date`.
        private func walkedDays(after date: LocalDate) -> Int {
            var low = 0, high = walkedInOrder.count
            while low < high {
                let middle = (low + high) / 2
                if walkedInOrder[middle] <= date { low = middle + 1 } else { high = middle }
            }
            return walkedInOrder.count - low
        }

        mutating func apply(_ event: Event) {
            switch event.kind {
            case .completion(let walkID, let date, let makesWalkedDay):
                lastCompletion = max(lastCompletion ?? event.instant, event.instant)
                if makesWalkedDay { walkedDay(date, by: walkID) }
            case .judge(let date, let deadline):
                judge(date, endedAt: event.instant, deadline: deadline)
            case .deadline(let date):
                // Still uncovered at its deadline: the miss is final and the Streak breaks (`STRK-03`, `FRZ-08`).
                if coverable[date] != nil { finalize(date) }
            case .spend(let spend):
                self.spend(spend, at: event.instant)
            case .withdrawal(let spend):
                takeBack(spend, at: event.instant)
            }
        }

        /// A date became a Walked day (`DAY-01`): 1 Growth, 1 more on the Streak, and maybe a Streak Freeze.
        private mutating func walkedDay(_ date: LocalDate, by walkID: UUID) {
            let growthBefore = growth
            var returned: FreezeArrival?
            // An advance Streak Freeze on a date that becomes a Walked day comes back (`FRZ-06`).
            if let spendID = covered.removeValue(forKey: date) {
                returned = arrive()
                outcomes[spendID] = .returnedOnWalkedDay(kept: returned == .kept)
            }
            walked.insert(date)
            let position = walkedInOrder.lastIndex { $0 < date }.map { $0 + 1 } ?? 0
            walkedInOrder.insert(date, at: position)
            growth += 1 // only Walked days add Growth (`PLANT-02`)
            var earned: FreezeArrival?
            if lastFinalMiss.map({ date > $0 }) ?? true {
                streak += 1
                longest = max(longest, streak)
                // One each time the Streak reaches a multiple of 7; covered dates neither count nor reset (`FRZ-01`).
                if streak % StreakFreezeRules.earnEvery == 0 { earned = arrive() }
            }
            moments[date] = WalkedDayMoment(
                walkID: walkID, date: date, growthBefore: growthBefore, growth: growth, streak: streak,
                earnedFreeze: earned, returnedFreeze: returned
            )
        }

        /// A Streak Freeze arrives, and is kept unless 2 are already held (`FRZ-02`).
        private mutating func arrive() -> FreezeArrival {
            guard held < StreakFreezeRules.maximumHeld else { return .notKept }
            held += 1
            return .kept
        }

        /// A date ended without being a Walked day.
        private mutating func judge(_ date: LocalDate, endedAt instant: Date, deadline: Date) {
            // Covered, in advance or not: it keeps the Streak alive and makes nothing wilt (`STRK-01`, `PLANT-06`).
            guard covered[date] == nil else {
                savable.insert(date)
                return
            }
            uncoveredMisses[date] = instant
            if streak > 0, held > 0 {
                // It becomes final at the end of the following date, unless a Streak Freeze covers it (`STRK-03`).
                coverable[date] = deadline
                savable.insert(date)
            } else {
                // No Streak Freeze held when it ended: final at once (`STRK-03`).
                finalize(date)
            }
        }

        /// A missed date became final. While the Streak is alive, this breaks it (`STRK-03`, `STRK-04`).
        private mutating func finalize(_ date: LocalDate) {
            let wasAlive = streak > 0
            // Every other missed date waiting for a Streak Freeze is final with it: there is no Streak left to save
            // (`FRZ-08`).
            for other in coverable.keys { lastFinalMiss = max(lastFinalMiss ?? other, other) }
            coverable = [:]
            lastFinalMiss = max(lastFinalMiss ?? date, date)
            if let last = lastFinalMiss {
                streak = walkedDays(after: last)
            }
            guard wasAlive else { return }
            breaks += 1
            // Once per break, back to the start of the current Growth Stage (`PLANT-07`, `PLANT-08`).
            growth = GrowthRules.growthAfterBreak(growth)
        }

        private mutating func spend(_ spend: Spend, at instant: Date) {
            let check = ProgressEngine.checkSpend(
                on: spend.coveredDate,
                today: localDate(at: instant),
                walkedDays: walked,
                coveredDates: covered,
                coverableMisses: coverable,
                held: held
            )
            switch check {
            case .allowed:
                held -= 1
                covered[spend.coveredDate] = spend.id
                coverable[spend.coveredDate] = nil
                // A missed date covered after it ended stops the Wilting it caused (`PLANT-06`, `OQ-10`).
                uncoveredMisses[spend.coveredDate] = nil
                outcomes[spend.id] = .covering
            case .refused(.alreadyCovered):
                outcomes[spend.id] = .alreadyCovered
            case .refused(.noneHeld):
                outcomes[spend.id] = .undone
                undone[spend.id] = spend.coveredDate
            case .refused(let reason):
                outcomes[spend.id] = .refused(reason)
            }
        }

        /// Taking back an advance spend before its date begins returns it (`FRZ-06`).
        private mutating func takeBack(_ spend: Spend, at instant: Date) {
            let date = spend.coveredDate
            guard outcomes[spend.id] == .covering, covered[date] == spend.id, localDate(at: instant) < date else { return }
            covered[date] = nil
            outcomes[spend.id] = .takenBack(kept: arrive() == .kept)
        }

        func result(walkedDays: Set<LocalDate>) -> WalkerProgress {
            // The Plant wilts from the end of a missed date no Streak Freeze covers until a Completed Walk revives it
            // (`PLANT-06`, `OQ-09`). Before the first Walked day it is a seed, which never wilts (`PLANT-04`).
            let latestMiss = uncoveredMisses.values.max()
            let isWilting = latestMiss.map { $0 > (lastCompletion ?? .distantPast) } ?? false
            return WalkerProgress(
                today: today,
                walkedDays: walkedDays,
                streak: streak,
                longestStreak: longest,
                heldStreakFreezes: held,
                coveredDates: covered,
                coverableMisses: coverable.map { CoverableMiss(date: $0.key, deadline: $0.value) }.sorted { $0.date < $1.date },
                spendOutcomes: outcomes,
                undoneSpends: undone,
                growth: growth,
                isWilting: isWilting,
                walkedDayMoments: moments,
                breaks: breaks,
                savableMisses: savable
            )
        }
    }
}
