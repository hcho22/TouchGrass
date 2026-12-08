import Foundation
import Testing
@testable import TouchGrass

nonisolated private final class BundleToken {}

/// A recorded set of a Walker's records with the measures they must give (`Fixtures/measures-*.json`).
///
/// Completed Walks meet the bar 10 minutes after they start and end 5 minutes later; Unfinished Walks end after 6
/// minutes; Walks in progress have not ended. Each entry of `lookalikes` is one Sighting, true when it has a Lookalike.
struct MeasuresFixture: Decodable {
    nonisolated static let prefix = "measures-"

    struct WalkEntry: Decodable {
        var dates: [String]?
        var from: String?
        var through: String?
        var time: String?
        var outcome: String
        var honour: Bool?
    }

    struct SpendEntry: Decodable {
        var covers: String
        var spentAt: Date
        var takenBackAt: Date?
    }

    struct Expect: Decodable {
        var activation: Measures.DayCheck?
        var day7: Measures.DayCheck?
        var day30: Measures.DayCheck?
        var weeksWithWalkedDay: Int?
        var walkedDaysInThoseWeeks: Int?
        var walksEnded: Int
        var completedWalks: Int
        var completedHonourWalks: Int
        var sightings: Int
        var sightingsWithLookalike: Int
        var savableMisses: Int
        var streakFreezeSaves: Int
    }

    var summary: String
    var timeZone: String
    var now: Date
    var onboardingDate: String?
    var walks: [WalkEntry]
    var lookalikes: [Bool]
    var spends: [SpendEntry]
    var expect: Expect

    static func load(_ url: URL) throws -> MeasuresFixture {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(MeasuresFixture.self, from: Data(contentsOf: url))
    }

    var zone: TimeZone { TimeZone(identifier: timeZone)! }

    func measureWalks() -> [Measures.Walk] {
        walks.flatMap { entry -> [Measures.Walk] in
            let dates = entry.dates ?? LocalDate(entry.from!)!.through(LocalDate(entry.through!)!).map(\.description)
            return dates.map { date in
                let start = ProgressRecords.at(date, entry.time ?? "12:00", in: zone)
                let progress: ProgressEngine.Walk = switch entry.outcome {
                case "completed":
                    .init(id: UUID(), startDate: LocalDate(date)!, endTime: start.addingTimeInterval(15 * 60), outcome: .completed,
                          barMetAt: start.addingTimeInterval(10 * 60))
                case "unfinished":
                    .init(id: UUID(), startDate: LocalDate(date)!, endTime: start.addingTimeInterval(6 * 60), outcome: .unfinished, barMetAt: nil)
                default:
                    .init(id: UUID(), startDate: LocalDate(date)!, endTime: nil, outcome: nil, barMetAt: nil)
                }
                return Measures.Walk(progress: progress, isHonourWalk: entry.honour ?? false)
            }
        }
    }

    func measureSpends() -> [ProgressEngine.Spend] {
        spends.map { .init(id: UUID(), coveredDate: LocalDate($0.covers)!, spentAt: $0.spentAt, withdrawnAt: $0.takenBackAt) }
    }

    func evaluate() -> MeasuresSnapshot {
        Measures.evaluate(
            walks: measureWalks(), sightingsWithLookalike: lookalikes, spends: measureSpends(),
            onboardingDate: onboardingDate.flatMap(LocalDate.init), now: now, currentTimeZone: zone, timeZones: .single(zone)
        )
    }
}

/// The success measures, computed on the device from the Walker's records (M6-T5, `MEAS-01` to `MEAS-08`).
@Suite("Measures")
struct MeasuresTests {
    nonisolated static let fixtureURLs: [URL] = (Bundle(for: BundleToken.self).urls(forResourcesWithExtension: "json", subdirectory: nil) ?? [])
        .filter { $0.lastPathComponent.hasPrefix(MeasuresFixture.prefix) }
        .sorted { $0.lastPathComponent < $1.lastPathComponent }

    nonisolated static var fixtureNames: [String] { fixtureURLs.map { $0.deletingPathExtension().lastPathComponent } }

    @Test func fixturesAreBundled() {
        #expect(Self.fixtureURLs.count >= 5)
    }

    @Test(arguments: fixtureNames)
    func fixture(_ name: String) throws {
        let url = try #require(Self.fixtureURLs.first { $0.deletingPathExtension().lastPathComponent == name })
        let fixture = try MeasuresFixture.load(url)
        let expect = fixture.expect
        let measures = fixture.evaluate()

        if let activation = expect.activation {
            let retention = try #require(measures.retention, "\(fixture.summary)")
            #expect(retention.activation == activation, "MEAS-01: \(fixture.summary)")
            #expect(retention.day7 == expect.day7, "MEAS-02: \(fixture.summary)")
            #expect(retention.day30 == expect.day30, "MEAS-03: \(fixture.summary)")
            #expect(retention.weeksWithWalkedDay == expect.weeksWithWalkedDay, "MEAS-04: \(fixture.summary)")
            #expect(retention.walkedDaysInThoseWeeks == expect.walkedDaysInThoseWeeks, "MEAS-04: \(fixture.summary)")
        } else {
            #expect(measures.retention == nil, "\(fixture.summary)")
        }
        #expect(measures.walksEnded == expect.walksEnded, "MEAS-05: \(fixture.summary)")
        #expect(measures.completedWalks == expect.completedWalks, "MEAS-05: \(fixture.summary)")
        #expect(measures.completedHonourWalks == expect.completedHonourWalks, "MEAS-06: \(fixture.summary)")
        #expect(measures.sightings == expect.sightings, "MEAS-07: \(fixture.summary)")
        #expect(measures.sightingsWithLookalike == expect.sightingsWithLookalike, "MEAS-07: \(fixture.summary)")
        #expect(measures.savableMisses == expect.savableMisses, "MEAS-08: \(fixture.summary)")
        #expect(measures.streakFreezeSaves == expect.streakFreezeSaves, "MEAS-08: \(fixture.summary)")
    }

    /// The same records give the same measures however they are ordered, as they arrive in any order from iCloud.
    @Test(arguments: fixtureNames)
    func deterministic(_ name: String) throws {
        let url = try #require(Self.fixtureURLs.first { $0.deletingPathExtension().lastPathComponent == name })
        let fixture = try MeasuresFixture.load(url)
        let walks = fixture.measureWalks()
        let spends = fixture.measureSpends()
        let onboarding = fixture.onboardingDate.flatMap(LocalDate.init)
        let first = Measures.evaluate(
            walks: walks, sightingsWithLookalike: fixture.lookalikes, spends: spends, onboardingDate: onboarding,
            now: fixture.now, currentTimeZone: fixture.zone, timeZones: .single(fixture.zone)
        )
        let shuffled = Measures.evaluate(
            walks: walks.reversed(), sightingsWithLookalike: fixture.lookalikes.reversed(), spends: spends.reversed(),
            onboardingDate: onboarding, now: fixture.now, currentTimeZone: fixture.zone, timeZones: .single(fixture.zone)
        )
        #expect(first == shuffled)
    }

    // MARK: Edges of the dates MEAS-01 to MEAS-03 look at

    @Test func activationWaitsForTheDateAfterOnboardingToEnd() {
        let onboarding = LocalDate("2026-12-01")!
        // On the date after onboarding it can still happen.
        #expect(Measures.retention(onboarding: onboarding, walked: [], today: onboarding.next).activation == .notYet)
        // Once that date has ended, it did not.
        #expect(Measures.retention(onboarding: onboarding, walked: [], today: onboarding.adding(days: 2)).activation == .no)
        #expect(Measures.retention(onboarding: onboarding, walked: [onboarding], today: onboarding).activation == .yes)
    }

    @Test func dayChecksLookAtExactlyOneDate() {
        let onboarding = LocalDate("2026-12-01")!
        let day7 = onboarding.adding(days: 7)
        // Walked days either side of day 7 do not count for MEAS-02.
        let around: Set<LocalDate> = [day7.previous, day7.next]
        #expect(Measures.retention(onboarding: onboarding, walked: around, today: day7).day7 == .notYet)
        #expect(Measures.retention(onboarding: onboarding, walked: around, today: day7.next).day7 == .no)
        #expect(Measures.retention(onboarding: onboarding, walked: [day7], today: day7.next).day7 == .yes)
        let day30 = onboarding.adding(days: 30)
        #expect(Measures.retention(onboarding: onboarding, walked: [day30], today: day30).day30 == .yes)
    }

    @Test func aWeekCountsOnceItHasEnded() {
        let onboarding = LocalDate("2026-12-01")!
        let walked: Set<LocalDate> = [onboarding, onboarding.adding(days: 6), onboarding.adding(days: 7)]
        // On the last date of the first week, it has not ended yet.
        let lastDate = Measures.retention(onboarding: onboarding, walked: walked, today: onboarding.adding(days: 6))
        #expect(lastDate.weeksWithWalkedDay == 0)
        #expect(lastDate.weeklyWalkedDays == nil)
        let nextWeek = Measures.retention(onboarding: onboarding, walked: walked, today: onboarding.adding(days: 7))
        #expect(nextWeek.weeksWithWalkedDay == 1)
        #expect(nextWeek.walkedDaysInThoseWeeks == 2)
        #expect(nextWeek.weeklyWalkedDays == 2)
    }

    @Test func ratiosWaitForADenominator() {
        let empty = MeasuresSnapshot(
            retention: nil, walksEnded: 0, completedWalks: 0, completedHonourWalks: 0, sightings: 0, sightingsWithLookalike: 0,
            savableMisses: 0, streakFreezeSaves: 0
        )
        #expect(empty.completionRate == nil)
        #expect(empty.honourWalkShare == nil)
        #expect(empty.lookalikeRate == nil)
        #expect(empty.streakFreezeSaveRate == nil)
        let some = MeasuresSnapshot(
            retention: nil, walksEnded: 4, completedWalks: 3, completedHonourWalks: 1, sightings: 5, sightingsWithLookalike: 2,
            savableMisses: 2, streakFreezeSaves: 1
        )
        #expect(some.completionRate == 0.75)
        #expect(some.honourWalkShare == 1.0 / 3.0)
        #expect(some.lookalikeRate == 0.4)
        #expect(some.streakFreezeSaveRate == 0.5)
    }

    /// Deleting a Sighting never changes a Walk's outcome (`SIGHT-11`), so MEAS-05 and MEAS-06 stay; only MEAS-07,
    /// which counts the Sightings the Walker has, follows it.
    @Test func deletingSightingsMovesOnlyTheLookalikeRate() throws {
        let fixture = try MeasuresFixture.load(try #require(Self.fixtureURLs.first))
        let before = fixture.evaluate()
        var fewer = fixture
        fewer.lookalikes.removeAll()
        let after = fewer.evaluate()
        #expect(after.completedWalks == before.completedWalks)
        #expect(after.walksEnded == before.walksEnded)
        #expect(after.retention == before.retention)
        #expect(after.sightings == 0)
    }
}
