import Foundation
import Testing
@testable import TouchGrass

nonisolated private final class BundleToken {}

/// Runs every recorded fixture in `Fixtures/` through the walking-minute engine (M1-T2).
@Suite("Walking-minute engine fixtures")
struct WalkingEngineFixtureTests {
    nonisolated static let fixtureURLs: [URL] = (Bundle(for: BundleToken.self).urls(forResourcesWithExtension: "json", subdirectory: nil) ?? [])
        .filter { !$0.lastPathComponent.hasPrefix(MeasuresFixture.prefix) }
        .sorted { $0.lastPathComponent < $1.lastPathComponent }

    nonisolated static var fixtureNames: [String] { fixtureURLs.map { $0.deletingPathExtension().lastPathComponent } }

    @Test func fixturesAreBundled() {
        #expect(Self.fixtureURLs.count >= 16)
    }

    @Test(arguments: fixtureNames)
    func fixture(_ name: String) throws {
        let url = try #require(Self.fixtureURLs.first { $0.deletingPathExtension().lastPathComponent == name })
        let recording = try MotionRecording.decoder.decode(MotionRecording.self, from: Data(contentsOf: url))
        let expect = try #require(recording.expect, "fixture \(name) has no expect block")
        let start = recording.walkStart

        let result = WalkingEngine.evaluate(
            records: try recording.motionRecords(),
            walkStart: start,
            sightingTimes: recording.sightingDates,
            now: recording.evaluationDate
        )

        #expect(abs(result.walkingSeconds - expect.walkingSeconds) < 0.001, "\(recording.summary)")
        #expect((result.automaticEnd != nil) == expect.endsItself, "\(recording.summary)")
        if let detectedAt = expect.detectedAt {
            #expect(result.automaticEnd?.detectedAt == start.addingTimeInterval(detectedAt))
        }
        if let endTime = expect.endTime {
            #expect(result.automaticEnd?.endTime == start.addingTimeInterval(endTime))
        }
        if let intervals = expect.walkingIntervals {
            let actual = result.walkingIntervals.map { [$0.start.timeIntervalSince(start), $0.end.timeIntervalSince(start)] }
            #expect(actual == intervals)
        }
        if let walkingNow = expect.isWalkingNow {
            #expect(result.isWalkingNow == walkingNow)
        }
    }

    /// A device field recording has the same shape, so it decodes and evaluates without an expect block.
    @Test func fieldRecordingRoundTrips() throws {
        let start = Date(timeIntervalSince1970: 1_796_126_400)
        let records = [
            MotionRecord(start: start.addingTimeInterval(-30), kinds: .stationary, confidence: .high),
            MotionRecord(start: start.addingTimeInterval(5), kinds: [.walking], confidence: .medium),
            MotionRecord(start: start.addingTimeInterval(65), kinds: [.stationary, .automotive], confidence: .low),
        ]
        let recording = MotionRecording(
            summary: "round trip", source: "device", walkStart: start, now: 100,
            records: MotionRecording.entries(for: records, walkStart: start), sightings: [42],
            device: "iPhone", systemVersion: "26.0", recordedEndTime: 100, recordedEndReason: "finished",
            recordedWalkingSeconds: 60, expect: nil
        )
        let decoded = try MotionRecording.decoder.decode(MotionRecording.self, from: MotionRecording.encoder.encode(recording))
        #expect(decoded == recording)
        #expect(try decoded.motionRecords() == records)
    }
}
