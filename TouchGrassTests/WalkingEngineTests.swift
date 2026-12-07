import Foundation
import Testing
@testable import TouchGrass

@Suite("Walking-minute engine rules")
struct WalkingEngineTests {
    let start = Date(timeIntervalSince1970: 1_796_126_400)

    func record(_ seconds: TimeInterval, _ kinds: MotionRecord.Kinds, _ confidence: MotionRecord.Confidence = .high) -> MotionRecord {
        MotionRecord(start: start.addingTimeInterval(seconds), kinds: kinds, confidence: confidence)
    }

    @Test func noRecordsMeansNoWalkingAndAnEventualEnd() {
        let early = WalkingEngine.evaluate(records: [], walkStart: start, now: start.addingTimeInterval(299))
        #expect(early.walkingSeconds == 0)
        #expect(early.automaticEnd == nil)
        let late = WalkingEngine.evaluate(records: [], walkStart: start, now: start.addingTimeInterval(300))
        #expect(late.automaticEnd?.endTime == start)
    }

    @Test func evaluationBeforeTheStartIsEmpty() {
        let result = WalkingEngine.evaluate(records: [record(-60, .walking)], walkStart: start, now: start.addingTimeInterval(-1))
        #expect(result == .empty)
    }

    @Test func recordOrderDoesNotMatter() {
        let ordered = [record(0, .walking), record(120, .stationary), record(180, .walking)]
        let a = WalkingEngine.evaluate(records: ordered, walkStart: start, now: start.addingTimeInterval(240))
        let b = WalkingEngine.evaluate(records: ordered.reversed(), walkStart: start, now: start.addingTimeInterval(240))
        #expect(a == b)
        #expect(a.walkingSeconds == 180)
    }

    @Test func walkingMinutesNeverDecreaseAsTimePasses() {
        let records = [record(0, .walking), record(200, .stationary), record(260, .walking), record(500, .unknown), record(530, .running)]
        var previous: TimeInterval = 0
        for second in stride(from: 0.0, through: 900, by: 7) {
            let result = WalkingEngine.evaluate(records: records, walkStart: start, now: start.addingTimeInterval(second))
            #expect(result.walkingSeconds >= previous)
            previous = result.walkingSeconds
        }
    }

    @Test func minimumConfidenceIsTunable() {
        let records = [record(0, .walking, .low), record(60, .walking, .high), record(120, .stationary)]
        var configuration = WalkingEngine.Configuration.standard
        #expect(WalkingEngine.evaluate(records: records, walkStart: start, now: start.addingTimeInterval(150), configuration: configuration).walkingSeconds == 120)
        configuration.minimumConfidence = .medium
        #expect(WalkingEngine.evaluate(records: records, walkStart: start, now: start.addingTimeInterval(150), configuration: configuration).walkingSeconds == 60)
    }

    @Test func idleThresholdIsTunable() {
        let records = [record(0, .walking), record(60, .stationary)]
        var configuration = WalkingEngine.Configuration.standard
        configuration.idleEndSeconds = 120
        let result = WalkingEngine.evaluate(records: records, walkStart: start, now: start.addingTimeInterval(200), configuration: configuration)
        #expect(result.automaticEnd?.detectedAt == start.addingTimeInterval(180))
    }

    @Test func nonFootMotionNeverCounts() {
        for kinds: MotionRecord.Kinds in [.stationary, .automotive, .cycling, .unknown, [.stationary, .automotive]] {
            let result = WalkingEngine.evaluate(records: [record(0, kinds)], walkStart: start, now: start.addingTimeInterval(120))
            #expect(result.walkingSeconds == 0)
        }
    }

    @Test func sightingsBeforeTheStartAreIgnoredForTheEndTime() {
        let result = WalkingEngine.evaluate(
            records: [record(0, .stationary)],
            walkStart: start,
            sightingTimes: [start.addingTimeInterval(-30)],
            now: start.addingTimeInterval(400)
        )
        #expect(result.automaticEnd?.endTime == start)
    }
}
