import Foundation

nonisolated enum MotionRecordingError: Error, Equatable {
    case unknownMotionKind(String)
    case unknownConfidence(String)
}

/// A Walk's motion records written down as JSON.
///
/// The same format serves two purposes: the engine's unit-test fixtures, and the field recordings that a debug
/// build exports from a real Walk on a real iPhone, so a field recording can become a fixture by adding an
/// `expect` block.
/// Times are seconds from the Walk's start, which keeps fixtures readable.
nonisolated struct MotionRecording: Codable, Equatable, Sendable {
    nonisolated struct Entry: Codable, Equatable, Sendable {
        /// Seconds from the Walk's start; negative for records that began before the Start tap.
        var t: TimeInterval
        var kinds: [String]
        var confidence: String
    }

    nonisolated struct Expectation: Codable, Equatable, Sendable {
        var walkingSeconds: TimeInterval
        var endsItself: Bool
        /// Seconds from the Walk's start at which it ended itself.
        var detectedAt: TimeInterval?
        /// Seconds from the Walk's start of the recorded end time.
        var endTime: TimeInterval?
        /// Expected walking intervals as `[start, end]` pairs in seconds from the Walk's start.
        var walkingIntervals: [[TimeInterval]]?
        var isWalkingNow: Bool?
    }

    /// What the recording shows and which requirement it covers.
    var summary: String
    /// `authored` for hand-written fixtures, `device` for field recordings.
    var source: String
    var walkStart: Date
    /// Seconds from the Walk's start at which to evaluate.
    var now: TimeInterval
    var records: [Entry]
    /// Sighting capture times in seconds from the Walk's start.
    var sightings: [TimeInterval]

    // Field recordings also carry what the app recorded, so the report can compare it with a stopwatch.
    var device: String?
    var systemVersion: String?
    var recordedEndTime: TimeInterval?
    var recordedEndReason: String?
    var recordedWalkingSeconds: TimeInterval?

    var expect: Expectation?

    func motionRecords() throws -> [MotionRecord] {
        try records.map { entry in
            MotionRecord(
                start: walkStart.addingTimeInterval(entry.t),
                kinds: try MotionRecord.Kinds(names: entry.kinds),
                confidence: try MotionRecord.Confidence(name: entry.confidence)
            )
        }
    }

    var sightingDates: [Date] { sightings.map { walkStart.addingTimeInterval($0) } }
    var evaluationDate: Date { walkStart.addingTimeInterval(now) }

    static func entries(for records: [MotionRecord], walkStart: Date) -> [Entry] {
        records.sorted { $0.start < $1.start }.map { record in
            Entry(
                t: (record.start.timeIntervalSince(walkStart) * 1000).rounded() / 1000,
                kinds: record.kinds.names,
                confidence: record.confidence.name
            )
        }
    }

    static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return encoder
    }()

    static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }()
}
