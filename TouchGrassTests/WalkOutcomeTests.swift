import Foundation
import Testing
@testable import TouchGrass

/// Outcome classification for every combination of walking minutes and Sightings (M1-T4).
@Suite("Walk outcomes")
struct WalkOutcomeTests {
    @Test(arguments: [
        (0.0, 0, WalkResult.unfinishedShortOfWalking),
        (599.0, 0, .unfinishedShortOfWalking),
        (599.0, 1, .unfinishedShortOfWalking),
        (599.0, 7, .unfinishedShortOfWalking),
        (600.0, 0, .unfinishedWithoutSighting),
        (1800.0, 0, .unfinishedWithoutSighting),
        (600.0, 1, .completed),
        (1800.0, 50, .completed),
    ])
    func classification(walkingSeconds: Double, sightings: Int, expected: WalkResult) {
        #expect(WalkResult.classify(walkingSeconds: walkingSeconds, sightingCount: sightings, barMetEarlier: false) == expected)
    }

    @Test func unfinishedOutcomesShareOneStoredOutcome() {
        #expect(WalkResult.completed.outcome == .completed)
        #expect(WalkResult.unfinishedShortOfWalking.outcome == .unfinished)
        #expect(WalkResult.unfinishedWithoutSighting.outcome == .unfinished) // WALK-11, OQ-04
    }

    @Test func aWalkThatMetTheBarStaysCompleted() {
        #expect(WalkResult.classify(walkingSeconds: 650, sightingCount: 0, barMetEarlier: true) == .completed)
    }

    @Test func storedOutcomeRebuildsTheFinishScreen() {
        #expect(WalkResult.from(outcome: .completed, walkingSeconds: 700) == .completed)
        #expect(WalkResult.from(outcome: .unfinished, walkingSeconds: 400) == .unfinishedShortOfWalking)
        #expect(WalkResult.from(outcome: .unfinished, walkingSeconds: 600) == .unfinishedWithoutSighting)
    }

    @Test func missingItemsForTheFinishConfirmation() {
        #expect(WalkProgress(walkingSeconds: 0, sightingCount: 0).missing == .walkingMinutesAndSighting(10))
        #expect(WalkProgress(walkingSeconds: 245, sightingCount: 2).missing == .walkingMinutes(6))
        #expect(WalkProgress(walkingSeconds: 599.9, sightingCount: 1).missing == .walkingMinutes(1))
        #expect(WalkProgress(walkingSeconds: 600, sightingCount: 0).missing == .sighting)
        #expect(WalkProgress(walkingSeconds: 600, sightingCount: 1).missing == nil)
    }

    @Test func walkingMinutesRoundDown() {
        #expect(WalkProgress(walkingSeconds: 599.9, sightingCount: 0).walkingMinutes == 9)
        #expect(WalkProgress(walkingSeconds: 600, sightingCount: 0).walkingMinutes == 10)
    }

    @Test func theBarIsFixed() {
        // WALK-18: a constant, not a setting.
        #expect(WalkRules.barMinutes == 10)
        #expect(WalkRules.barSeconds == 600)
        #expect(WalkRules.idleEndSeconds == 300)
    }

    @Test func localDates() {
        let instant = Date(timeIntervalSince1970: 1_796_126_400) // 2026-12-01T12:00:00Z
        #expect(LocalDate(instant, in: TimeZone(identifier: "Pacific/Auckland")!).description == "2026-12-02")
        #expect(LocalDate(instant, in: TimeZone(identifier: "America/Los_Angeles")!).description == "2026-12-01")
        #expect(LocalDate("2026-12-02") == LocalDate(year: 2026, month: 12, day: 2))
        #expect(LocalDate("garbage") == nil)
    }
}
