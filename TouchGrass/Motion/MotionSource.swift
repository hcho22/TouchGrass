import Foundation

/// What iOS reports about the app's access to motion data.
nonisolated enum MotionAuthorization: String, Equatable, Sendable {
    case notDetermined
    case authorized
    case denied
    /// Reported when access is limited by device management or Screen Time, and possibly when the Walker turns
    /// off Fitness Tracking; M1-T5 confirms which on a real iPhone (`OQ-08`).
    case restricted
}

/// Where a Walk's motion records come from.
///
/// On an iPhone this is Core Motion (`PLAT-03`).
/// Debug builds can swap in a scripted source so the simulator and UI tests can walk without legs.
protocol MotionSource: AnyObject {
    /// Whether the hardware can record motion at all.
    var isAvailable: Bool { get }
    var authorization: MotionAuthorization { get }

    /// How often a Walk in the foreground re-reads the stored motion records.
    var refreshInterval: Duration { get }

    /// Shows the system prompt when access is not determined, and returns the resulting state.
    func requestAuthorization() async -> MotionAuthorization

    /// The stored motion records between two instants.
    func records(from start: Date, to end: Date) async throws -> [MotionRecord]

    /// Live records while the app is in the foreground; each arrives on the main actor.
    func startLiveUpdates(_ handler: @escaping @MainActor (MotionRecord) -> Void)
    func stopLiveUpdates()

    /// Called when a Walk starts or is restored. Core Motion ignores it; scripted sources anchor their script to it.
    func attach(toWalkStartingAt start: Date)
}

/// Reports which motion source and authorization state the app is working with, for the field log.
extension MotionSource {
    var diagnosticName: String { String(describing: type(of: self)) }
}
