import Foundation

/// The Journal arranged by date: each date's Walks and Sightings, whether it is a Walked day, and its Favourite
/// Sighting (section 6.8).
///
/// It is built from plain copies of the records, so it is pure and computed afresh after every change.
nonisolated struct JournalIndex: Equatable, Sendable {
    nonisolated struct Sighting: Equatable, Sendable, Identifiable {
        var id: UUID
        var walkID: UUID
        var capturedAt: Date
        var lookalike: String
        /// Empty while the photo is still on its way from iCloud (`SYNC-08`).
        var photoFileName: String
    }

    nonisolated struct Walk: Equatable, Sendable, Identifiable {
        var id: UUID
        var startTime: Date
        var startDate: LocalDate
        /// `nil` while the Walk is in progress.
        var outcome: WalkOutcome?
        var isHonourWalk: Bool
        var walkingSeconds: TimeInterval
        /// In capture order.
        var sightings: [Sighting] = []

        var isInProgress: Bool { outcome == nil }
    }

    nonisolated struct Day: Equatable, Sendable, Identifiable {
        var date: LocalDate
        /// In time order (`JRNL-03`).
        var walks: [Walk]
        var isWalkedDay: Bool
        /// Only for a Walked day with any Sightings (`JRNL-06`).
        var favouriteSightingID: UUID?

        var id: LocalDate { date }
        var sightings: [Sighting] { walks.flatMap(\.sightings) }
        var hasSightings: Bool { walks.contains { !$0.sightings.isEmpty } }
        var hasHonourWalk: Bool { walks.contains { $0.isHonourWalk } }
        var favouriteSighting: Sighting? { favouriteSightingID.flatMap { id in sightings.first { $0.id == id } } }

        /// Every Walk of the date has ended as an Unfinished Walk: the calendar shows a dot and no Walked day
        /// (`JRNL-05`, `OQ-18`).
        var hasOnlyUnfinishedWalks: Bool {
            !isWalkedDay && !walks.isEmpty && walks.allSatisfy { $0.outcome == .unfinished }
        }

        /// A Walked day whose Sightings were all deleted: the calendar shows a leaf placeholder (`JRNL-07`, `OQ-18`).
        var isWalkedDayWithoutSightings: Bool { isWalkedDay && !hasSightings }
    }

    /// Every date with at least one Walk.
    private(set) var days: [LocalDate: Day]
    /// The date each Sighting belongs to: the date its Walk started (`SIGHT-03`).
    private(set) var dateOfSighting: [UUID: LocalDate]

    /// Builds the index.
    ///
    /// - Parameters:
    ///   - picks: The Walker's Favourite Sighting pick for each date that has one.
    ///   Sightings whose Walk has not arrived from iCloud yet belong to no date until it does.
    init(walks: [Walk], sightings: [Sighting], picks: [LocalDate: UUID]) {
        var walksByID = Dictionary(walks.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        var dateOfSighting: [UUID: LocalDate] = [:]
        for sighting in sightings.sorted(by: Self.captureOrder) {
            guard walksByID[sighting.walkID] != nil else { continue }
            walksByID[sighting.walkID]?.sightings.append(sighting)
            dateOfSighting[sighting.id] = walksByID[sighting.walkID]?.startDate
        }
        var days: [LocalDate: Day] = [:]
        for walk in walksByID.values.sorted(by: { ($0.startTime, $0.id.uuidString) < ($1.startTime, $1.id.uuidString) }) {
            days[walk.startDate, default: Day(date: walk.startDate, walks: [], isWalkedDay: false)].walks.append(walk)
        }
        let walked = WalkedDays.walkedDays(in: walks.map { WalkedDays.Entry(startDate: $0.startDate, outcome: $0.outcome) })
        for date in days.keys {
            guard walked.contains(date), var day = days[date] else { continue }
            day.isWalkedDay = true
            let candidates = day.walks.flatMap { walk in
                walk.sightings.map {
                    FavouriteSightingRule.Candidate(id: $0.id, capturedAt: $0.capturedAt, isFromCompletedWalk: walk.outcome == .completed)
                }
            }
            day.favouriteSightingID = FavouriteSightingRule.favourite(among: candidates, picked: picks[date])
            days[date] = day
        }
        self.days = days
        self.dateOfSighting = dateOfSighting
    }

    static let empty = JournalIndex(walks: [], sightings: [], picks: [:])

    private static func captureOrder(_ lhs: Sighting, _ rhs: Sighting) -> Bool {
        lhs.capturedAt != rhs.capturedAt ? lhs.capturedAt < rhs.capturedAt : lhs.id.uuidString < rhs.id.uuidString
    }

    var isEmpty: Bool { days.isEmpty }

    func day(_ date: LocalDate) -> Day? { days[date] }

    var walkedDays: [LocalDate] { days.values.filter(\.isWalkedDay).map(\.date).sorted() }
    var mostRecentWalkedDay: LocalDate? { walkedDays.last }
    /// The date of the Walker's first Walk of any outcome.
    var firstWalkDate: LocalDate? { days.keys.min() }

    /// Whether a Sighting is its date's Favourite Sighting.
    func isFavourite(_ sightingID: UUID) -> Bool {
        dateOfSighting[sightingID].flatMap { days[$0]?.favouriteSightingID } == sightingID
    }
}

/// The months the Journal calendar can show and how each one is laid out (`JRNL-01`, `JRNL-02`).
nonisolated enum JournalCalendar {
    /// The first dates of the months the calendar can show: from the first month that has a Walk to the current
    /// month, never into future months (`JRNL-02`).
    static func months(firstWalkDate: LocalDate?, today: LocalDate) -> ClosedRange<LocalDate> {
        let last = today.firstOfMonth
        let first = min(firstWalkDate?.firstOfMonth ?? last, last)
        return first...last
    }

    /// The month's dates in weeks of seven, each week starting on `firstWeekday` (1 is Sunday), with `nil` for the
    /// cells before the first date and after the last.
    static func weeks(of month: LocalDate, firstWeekday: Int) -> [[LocalDate?]] {
        let first = month.firstOfMonth
        let leading = (first.weekday - firstWeekday + 7) % 7
        var cells: [LocalDate?] = Array(repeating: nil, count: leading)
        cells += (0..<first.daysInMonth).map { first.adding(days: $0) }
        cells += Array(repeating: nil, count: (7 - cells.count % 7) % 7)
        return stride(from: 0, to: cells.count, by: 7).map { Array(cells[$0..<$0 + 7]) }
    }
}
