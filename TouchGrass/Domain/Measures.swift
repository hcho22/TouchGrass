import Foundation

/// The success measures of section 5 (`MEAS-01` to `MEAS-08`), computed on the device from the Walker's own records.
///
/// v1 has no telemetry backend (ADR 0003), so each measure is this one Walker's share of it: whether they had a Walked
/// day on the dates `MEAS-01` to `MEAS-03` look at, and the counts behind every ratio, so the beta team can add up the
/// summaries Walkers choose to share across the TestFlight cohort (`OQ-31`).
///
/// It is pure: the same records, clock, and time zones always give the same measures. Nothing here is stored, and
/// nothing leaves the device unless the Walker shares the counts-only summary (`PRIV-02`).
nonisolated enum Measures {
    /// What the measures need to know about one Walk.
    nonisolated struct Walk: Sendable, Equatable {
        var progress: ProgressEngine.Walk
        var isHonourWalk: Bool
    }

    /// Computes every measure at `now`.
    ///
    /// - Parameters:
    ///   - walks: Every Walk of the Walker, in progress or ended.
    ///   - sightingsWithLookalike: One entry per Sighting the Walker has, saying whether it has a Lookalike.
    ///   - spends: Every Streak Freeze spend record.
    ///   - onboardingDate: The date onboarding finished on the Walker's first device (`ONB-08`); `nil` when this iPhone
    ///     does not know it.
    static func evaluate(
        walks: [Walk],
        sightingsWithLookalike: [Bool],
        spends: [ProgressEngine.Spend],
        onboardingDate: LocalDate?,
        now: Date,
        currentTimeZone: TimeZone,
        timeZones: TimeZoneTimeline = TimeZoneTimeline()
    ) -> MeasuresSnapshot {
        let progress = ProgressEngine.evaluate(
            walks: walks.map(\.progress), spends: spends, now: now, currentTimeZone: currentTimeZone, timeZones: timeZones
        )
        let walked = progress.walkedDays
        let today = progress.today

        // A Walk in progress has no outcome yet, so it counts once it ends.
        let ended = walks.filter { $0.progress.outcome != nil }
        let completed = ended.filter { $0.progress.outcome == .completed }

        let saves = progress.savableMisses.filter { progress.coveredDates[$0] != nil }.count
        return MeasuresSnapshot(
            retention: onboardingDate.map { retention(onboarding: $0, walked: walked, today: today) },
            walksEnded: ended.count,
            completedWalks: completed.count,
            completedHonourWalks: completed.filter(\.isHonourWalk).count,
            sightings: sightingsWithLookalike.count,
            sightingsWithLookalike: sightingsWithLookalike.filter { $0 }.count,
            savableMisses: progress.savableMisses.count,
            streakFreezeSaves: saves
        )
    }

    /// `MEAS-01` to `MEAS-04`, which count from the onboarding date.
    static func retention(onboarding: LocalDate, walked: Set<LocalDate>, today: LocalDate) -> MeasuresSnapshot.Retention {
        // MEAS-01: a Walked day on the onboarding date or the date after it.
        let activation: DayCheck = if walked.contains(onboarding) || walked.contains(onboarding.next) {
            .yes
        } else {
            onboarding.next < today ? .no : .notYet
        }

        // MEAS-04: weeks of 7 dates from the onboarding date, counted once they have ended, so a week in progress never
        // pulls the mean down.
        var weeksWithWalkedDay = 0
        var walkedDaysInThoseWeeks = 0
        var weekStart = onboarding
        while weekStart.adding(days: 6) < today {
            let count = weekStart.through(weekStart.adding(days: 6)).filter(walked.contains).count
            if count > 0 {
                weeksWithWalkedDay += 1
                walkedDaysInThoseWeeks += count
            }
            weekStart = weekStart.adding(days: 7)
        }

        return MeasuresSnapshot.Retention(
            activation: activation,
            day7: check(onboarding.adding(days: 7), walked: walked, today: today),
            day30: check(onboarding.adding(days: 30), walked: walked, today: today),
            weeksWithWalkedDay: weeksWithWalkedDay,
            walkedDaysInThoseWeeks: walkedDaysInThoseWeeks
        )
    }

    /// Whether `date` is a Walked day, or `notYet` while it can still become one.
    private static func check(_ date: LocalDate, walked: Set<LocalDate>, today: LocalDate) -> DayCheck {
        if walked.contains(date) { return .yes }
        return date < today ? .no : .notYet
    }

    /// Whether a date the measures look at is a Walked day.
    nonisolated enum DayCheck: String, Sendable, Equatable, Codable {
        case yes
        case no
        /// The date has not ended yet, so it can still become a Walked day.
        case notYet
    }
}

/// One Walker's measures at one moment: counts only, with no dates, Sightings, or Lookalikes in it (`OQ-31`).
nonisolated struct MeasuresSnapshot: Sendable, Equatable {
    nonisolated struct Retention: Sendable, Equatable {
        /// `MEAS-01`: a Walked day on the onboarding date or the date after it.
        var activation: Measures.DayCheck
        /// `MEAS-02`: a Walked day exactly 7 days after the onboarding date.
        var day7: Measures.DayCheck
        /// `MEAS-03`: a Walked day exactly 30 days after the onboarding date.
        var day30: Measures.DayCheck
        /// `MEAS-04`: the ended weeks since onboarding that had at least one Walked day, and how many Walked days they
        /// had between them.
        var weeksWithWalkedDay: Int
        var walkedDaysInThoseWeeks: Int

        /// `MEAS-04`: the mean number of Walked days in a week that had any, or `nil` before there is such a week.
        var weeklyWalkedDays: Double? {
            weeksWithWalkedDay > 0 ? Double(walkedDaysInThoseWeeks) / Double(weeksWithWalkedDay) : nil
        }
    }

    /// `nil` when this iPhone does not know the onboarding date.
    var retention: Retention?
    /// `MEAS-05`: Walks that have ended, and how many of them were Completed Walks.
    var walksEnded: Int
    var completedWalks: Int
    /// `MEAS-06`: Completed Walks that were Honour Walks.
    var completedHonourWalks: Int
    /// `MEAS-07`: Sightings, and how many of them have a Lookalike.
    var sightings: Int
    var sightingsWithLookalike: Int
    /// `MEAS-08`: missed dates on which a Streak Freeze could have kept the Streak alive, and how many one covered.
    var savableMisses: Int
    var streakFreezeSaves: Int

    /// `MEAS-05`, `MEAS-06`, `MEAS-07`, and `MEAS-08` as fractions, each `nil` while its denominator is 0.
    var completionRate: Double? { Self.share(completedWalks, of: walksEnded) }
    var honourWalkShare: Double? { Self.share(completedHonourWalks, of: completedWalks) }
    var lookalikeRate: Double? { Self.share(sightingsWithLookalike, of: sightings) }
    var streakFreezeSaveRate: Double? { Self.share(streakFreezeSaves, of: savableMisses) }

    private static func share(_ part: Int, of whole: Int) -> Double? {
        whole > 0 ? Double(part) / Double(whole) : nil
    }
}
