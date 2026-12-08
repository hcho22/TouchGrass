import Foundation
import UIKit
@testable import TouchGrass

/// A motion source whose stored records and authorization the test controls.
final class FakeMotionSource: MotionSource {
    var isAvailable = true
    var authorization: MotionAuthorization = .authorized
    var promptAnswer: MotionAuthorization = .authorized
    var storedRecords: [MotionRecord] = []
    var failReads = false
    var refreshInterval: Duration = .zero
    private(set) var queries: [DateInterval] = []

    func requestAuthorization() async -> MotionAuthorization {
        if authorization == .notDetermined { authorization = promptAnswer }
        return authorization
    }

    func records(from start: Date, to end: Date) async throws -> [MotionRecord] {
        queries.append(DateInterval(start: start, end: max(start, end)))
        if failReads { throw NSError(domain: "FakeMotion", code: 105) }
        // Like Core Motion, nothing from after the query's end exists yet.
        return storedRecords.filter { $0.start <= end }
    }

    func startLiveUpdates(_ handler: @escaping @MainActor (MotionRecord) -> Void) {}
    func stopLiveUpdates() {}
    func attach(toWalkStartingAt start: Date) {}
}

/// A clock the test moves by hand.
final class ManualClock {
    var now: Date

    init(_ now: Date) { self.now = now }

    var appClock: AppClock {
        AppClock(now: { [unowned self] in self.now }, tickInterval: .seconds(1))
    }

    func advance(minutes: Double) { now = now.addingTimeInterval(minutes * 60) }
}

/// Everything a lifecycle test needs, backed by a temporary folder so the store can be reopened like after a
/// force-quit.
final class LifecycleHarness {
    let folder: URL
    let clock: ManualClock
    let motion = FakeMotionSource()
    let notifications = FakeNotifications()
    let defaults: UserDefaults
    let timeZone: TimeZone
    private(set) var store: WalkStore
    private(set) var controller: WalkController

    static let start = Date(timeIntervalSince1970: 1_796_126_400) // 2026-12-01T12:00:00Z

    init(timeZone: TimeZone = TimeZone(identifier: "Europe/London")!) throws {
        folder = FileManager.default.temporaryDirectory.appending(path: "TouchGrassTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        clock = ManualClock(Self.start)
        defaults = UserDefaults(suiteName: "TouchGrassTests-\(UUID().uuidString)")!
        self.timeZone = timeZone
        store = try WalkStore.open(at: folder.appending(path: "TouchGrass.store"))
        controller = WalkController(store: store, photos: SightingPhotoStore(directory: folder.appending(path: "Sightings")),
                                    motion: motion, clock: clock.appClock, notifications: notifications, defaults: defaults,
                                    timeZone: { timeZone })
    }

    /// Throws the app away and launches it again on the same files, as after a force-quit or a phone restart.
    func relaunch() throws {
        controller = WalkController(store: try WalkStore.open(at: folder.appending(path: "TouchGrass.store")),
                                    photos: SightingPhotoStore(directory: folder.appending(path: "Sightings")),
                                    motion: motion, clock: clock.appClock, notifications: notifications, defaults: defaults,
                                    timeZone: { [timeZone] in timeZone })
        store = controller.store
        controller.restore()
    }

    /// Stored motion records from a compact script, starting at `offsetMinutes` from the harness start.
    func script(_ segments: [(MotionRecord.Kinds, Double)], from offsetMinutes: Double = 0) {
        var cursor = Self.start.addingTimeInterval(offsetMinutes * 60)
        motion.storedRecords = segments.map { kinds, minutes in
            defer { cursor = cursor.addingTimeInterval(minutes * 60) }
            return MotionRecord(start: cursor, kinds: kinds, confidence: .high)
        }
    }

    func at(minutes: Double) -> Date { Self.start.addingTimeInterval(minutes * 60) }

    deinit { try? FileManager.default.removeItem(at: folder) }
}

/// A tiny real JPEG for Sighting tests.
func samplePhotoData() -> Data {
    let format = UIGraphicsImageRendererFormat()
    format.scale = 1
    return UIGraphicsImageRenderer(size: CGSize(width: 40, height: 30), format: format).image { context in
        UIColor.systemGreen.setFill()
        context.fill(CGRect(x: 0, y: 0, width: 40, height: 30))
    }.jpegData(compressionQuality: 0.8)!
}
