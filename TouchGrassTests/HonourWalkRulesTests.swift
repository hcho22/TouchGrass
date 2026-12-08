import Foundation
import Testing
@testable import TouchGrass

/// The pure rules of Honour Walks and of what tapping Start does (M5-T6, M5-T7).
@Suite("Honour Walk rules")
struct HonourWalkRulesTests {
    private let start = Date(timeIntervalSince1970: 1_796_126_400) // 2026-12-01T12:00:00Z

    private func at(minutes: Double) -> Date { start.addingTimeInterval(minutes * 60) }

    // MARK: HON-03: 10 elapsed minutes and a Sighting

    @Test func elapsedTimeCountsWithNoMotionAtAll() {
        let result = HonourWalkRules.evaluate(start: start, sightingTimes: [], now: at(minutes: 7.5))
        #expect(result.elapsedSeconds == 450)
        #expect(result.barMetAt == nil)
        #expect(result.automaticEnd == nil)
    }

    @Test func aSightingBeforeTenMinutesMeetsTheBarAtTenMinutes() {
        let result = HonourWalkRules.evaluate(start: start, sightingTimes: [at(minutes: 3)], now: at(minutes: 12))
        #expect(result.barMetAt == at(minutes: 10))
        #expect(result.sightingCount == 1)
    }

    @Test func aSightingAfterTenMinutesMeetsTheBarWhenItIsTaken() {
        let result = HonourWalkRules.evaluate(start: start, sightingTimes: [at(minutes: 14)], now: at(minutes: 15))
        #expect(result.barMetAt == at(minutes: 14))
    }

    @Test func theBarIsNotMetBeforeItsMomentComes() {
        #expect(HonourWalkRules.evaluate(start: start, sightingTimes: [at(minutes: 2)], now: at(minutes: 9.9)).barMetAt == nil)
        #expect(HonourWalkRules.evaluate(start: start, sightingTimes: [], now: at(minutes: 60)).barMetAt == nil)
    }

    @Test func exactlyTenMinutesIsEnough() {
        let result = HonourWalkRules.evaluate(start: start, sightingTimes: [at(minutes: 1)], now: at(minutes: 10))
        #expect(result.barMetAt == at(minutes: 10))
        #expect(WalkResult.classify(walkingSeconds: result.elapsedSeconds, sightingCount: 1, barMetEarlier: false) == .completed)
    }

    // MARK: HON-04: ends itself 2 hours after it started

    @Test func itEndsItselfTwoHoursAfterItStarted() {
        let before = HonourWalkRules.evaluate(start: start, sightingTimes: [], now: at(minutes: 119.9))
        #expect(before.automaticEnd == nil)
        let after = HonourWalkRules.evaluate(start: start, sightingTimes: [at(minutes: 5)], now: at(minutes: 300))
        #expect(after.automaticEnd == at(minutes: 120))
        #expect(after.elapsedSeconds == 2 * 60 * 60) // never more than the time limit
        #expect(after.barMetAt == at(minutes: 10))
    }

    @Test func aSightingAfterTheEndDoesNotCount() {
        let result = HonourWalkRules.evaluate(start: start, sightingTimes: [at(minutes: 125)], now: at(minutes: 130))
        #expect(result.sightingCount == 0)
        #expect(result.barMetAt == nil)
    }

    @Test func aClockBeforeTheStartCountsNothing() {
        let result = HonourWalkRules.evaluate(start: start, sightingTimes: [], now: at(minutes: -3))
        #expect(result.elapsedSeconds == 0)
    }

    // MARK: HON-01, HON-02, HON-07, OQ-08: what Start does

    @Test(arguments: [MotionAuthorization.notDetermined, .authorized, .denied, .restricted], [true, false])
    func theDeclarationMakesEveryWalkAnHonourWalk(authorization: MotionAuthorization, available: Bool) {
        #expect(StartRules.decide(declaration: true, motionAvailable: available, authorization: authorization) == .honourWalk(.declaration))
    }

    @Test(arguments: [MotionAuthorization.notDetermined, .authorized, .denied, .restricted])
    func hardwareThatCannotRecordMotionStartsAnHonourWalk(authorization: MotionAuthorization) {
        #expect(StartRules.decide(declaration: false, motionAvailable: false, authorization: authorization)
            == .honourWalk(.deviceCannotRecordMotion))
    }

    @Test func withoutEligibilityStartFollowsMotionAccess() {
        #expect(StartRules.decide(declaration: false, motionAvailable: true, authorization: .authorized) == .motionWalk)
        #expect(StartRules.decide(declaration: false, motionAvailable: true, authorization: .notDetermined) == .explainMotion)
        // HON-02, PERM-02: a denial never offers an Honour Walk.
        #expect(StartRules.decide(declaration: false, motionAvailable: true, authorization: .denied) == .motionDenied)
        // OQ-08: restricted is what iOS reports with Fitness Tracking off, so it is a denial too.
        #expect(StartRules.decide(declaration: false, motionAvailable: true, authorization: .restricted) == .motionRestricted)
    }

    @Test func onlyMissingHardwareMeansTheDeviceCannotRecordMotion() {
        #expect(StartRules.deviceCannotRecordMotion(isAvailable: false))
        #expect(!StartRules.deviceCannotRecordMotion(isAvailable: true))
    }
}

/// The Plant's name (`PLANT-01`, `ONB-02`) and the delete confirmation that types it (`SET-05`).
@Suite("Plant name")
struct PlantNameTests {
    @Test func aNameIsOneToTwentyFourCharactersAfterTrimming() {
        #expect(PlantName.normalized("  Fern  ") == "Fern")
        #expect(PlantName.normalized("") == nil)
        #expect(PlantName.normalized("   ") == nil)
        #expect(PlantName.normalized(String(repeating: "a", count: 24)) == String(repeating: "a", count: 24))
        #expect(PlantName.normalized(String(repeating: "a", count: 25)) == nil)
        #expect(PlantName.normalized("F") == "F")
    }

    @Test func emojiCountAsOneCharacterEach() {
        let name = String(repeating: "🌱", count: 24)
        #expect(PlantName.normalized(name) == name)
        #expect(PlantName.capped(name + "🌿") == name)
        #expect(PlantName.capped("👩‍🌾 Fern") == "👩‍🌾 Fern")
    }

    @Test func typingStopsAtTwentyFourCharacters() {
        #expect(PlantName.capped(String(repeating: "b", count: 30)).count == 24)
        #expect(PlantName.capped("Fern") == "Fern")
    }

    @Test func theConfirmationNeedsTheExactNameAndIgnoresOnlySurroundingSpaces() {
        #expect(PlantName.confirms("Fern", name: "Fern"))
        #expect(PlantName.confirms("  Fern \n", name: "Fern"))
        #expect(!PlantName.confirms("fern", name: "Fern"))
        #expect(!PlantName.confirms("  FERN ", name: "Fern"))
        #expect(!PlantName.confirms("Fer", name: "Fern"))
        #expect(!PlantName.confirms("Ferns", name: "Fern"))
        #expect(!PlantName.confirms("F ern", name: "Fern"))
        #expect(!PlantName.confirms("", name: "Fern"))
        #expect(!PlantName.confirms("", name: ""))
        #expect(PlantName.confirms("Ölbaum 🌳", name: "Ölbaum 🌳"))
        #expect(!PlantName.confirms("ölbaum 🌳", name: "Ölbaum 🌳"))
    }
}
