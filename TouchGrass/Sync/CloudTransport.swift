import Foundation

/// The seam between Touch Grass's sync rules and iCloud.
///
/// The real transport is `CloudKitTransport`, which drives `CKSyncEngine` against the Walker's private database.
/// Tests and debug builds use `FakeCloudTransport`, which talks to an in-memory or file-backed stand-in for
/// iCloud, so sync, conflicts, and unavailable iCloud can be exercised on the simulator with several devices.
///
/// The shape follows `CKSyncEngine`: the coordinator hands over the names of pending changes, and the transport
/// asks its delegate for each record when it is about to send it, so what goes out is always the latest local
/// value. Results come back through the delegate on the main actor.
protocol CloudTransport: AnyObject {
    var delegate: CloudTransportDelegate? { get set }

    /// Starts syncing in the background as the platform allows.
    func start()

    func accountStatus() async -> CloudAccountStatus
    /// A stable identifier of the signed-in iCloud account, or `nil` when there is none or it cannot be read now.
    func accountIdentifier() async -> String?

    func addPending(_ changes: [PendingChange])
    func removePending(_ changes: [PendingChange])

    /// Fetches changes from the server and applies them through the delegate.
    func fetchChanges() async throws
    /// Sends pending changes and reports each result through the delegate.
    func sendChanges() async throws

    /// Forgets what the transport knows about the server, such as change tokens, so the next fetch starts over.
    func resetServerState()
}

/// Receives the transport's results. Every call arrives on the main actor.
protocol CloudTransportDelegate: AnyObject {
    /// The record to send for a pending save, or `nil` when it no longer exists locally.
    func cloudRecordToSend(_ id: CloudRecordID) -> CloudRecord?

    func cloudTransport(didSave records: [CloudRecord])
    func cloudTransport(didDelete ids: [CloudRecordID])
    func cloudTransport(didFailToSave failures: [(CloudRecordID, CloudSaveFailure)])
    func cloudTransport(didFailToDelete ids: [CloudRecordID])
    func cloudTransport(didFetch modifications: [CloudRecord], deletions: [CloudRecordID])
    /// A fetch has delivered every change it had, in however many batches.
    func cloudTransportDidFinishFetching()
    func cloudTransport(didReset reset: CloudZoneReset)
    func cloudTransportAccountMayHaveChanged()
}
