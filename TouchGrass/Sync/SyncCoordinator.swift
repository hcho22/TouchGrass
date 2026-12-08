import Foundation
import Observation

/// Keeps the on-device store and the Walker's private iCloud in step (M2-T2 to M2-T5, M2-T7).
///
/// The store stays the source of truth: every feature works on it with or without iCloud (`OFF-01`, `OFF-03`).
/// Local changes reach iCloud through the store's outbox, and changes from other devices are merged into the store
/// by `MergeRules`, so the Walker never resolves a conflict (`SYNC-01`). Derived values such as Walked days are
/// always computed from the merged records, so every device shows the same ones once synced (`SYNC-07`).
@Observable
final class SyncCoordinator: CloudTransportDelegate {
    @ObservationIgnored let store: WalkStore
    @ObservationIgnored let photos: SightingPhotoStore
    @ObservationIgnored let transport: CloudTransport?
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let now: () -> Date
    /// How soon after a local change it is sent; `nil` leaves sending to explicit calls, as tests do.
    @ObservationIgnored private let sendDelay: Duration?
    /// How often iCloud is checked for other devices' changes while the app is in the foreground.
    @ObservationIgnored private let foregroundFetchInterval: Duration

    private(set) var status: SyncStatus
    /// The one-time Home notice that sync stopped working (`OFF-03`).
    private(set) var isNoticeShown = false
    private(set) var account: CloudAccountStatus?
    private(set) var pendingCount = 0

    @ObservationIgnored private var quotaExceeded = false
    @ObservationIgnored private var networkUnavailable = false
    @ObservationIgnored private var activeOperations = 0
    @ObservationIgnored private var sentChangeCounts: [CloudRecordID: Int] = [:]
    /// The signed-in iCloud account once the store has adopted it; until then nothing is sent or fetched, so no
    /// record can reach an account it does not belong to.
    @ObservationIgnored private(set) var syncingAccount: String?
    @ObservationIgnored private var hasStarted = false
    @ObservationIgnored private var sendTask: Task<Void, Never>?
    @ObservationIgnored private var foregroundTask: Task<Void, Never>?

    static let noticeSeenKey = "TGSyncNoticeSeen"
    static let lastSyncedKey = "TGLastSyncedAt"

    init(
        store: WalkStore,
        photos: SightingPhotoStore,
        transport: CloudTransport?,
        defaults: UserDefaults = .standard,
        now: @escaping () -> Date = { Date() },
        sendDelay: Duration? = .seconds(2),
        foregroundFetchInterval: Duration = .seconds(60)
    ) {
        self.store = store
        self.photos = photos
        self.transport = transport
        self.defaults = defaults
        self.now = now
        self.sendDelay = sendDelay
        self.foregroundFetchInterval = foregroundFetchInterval
        self.status = transport == nil ? .notConfigured : .checking
        transport?.delegate = self
    }

    var lastSyncedAt: Date? { defaults.object(forKey: Self.lastSyncedKey) as? Date }

    // MARK: Lifecycle

    /// Starts following the outbox. The transport starts once the signed-in account is known. Safe to call more
    /// than once.
    func start() {
        guard transport != nil, !hasStarted else { return }
        hasStarted = true
        store.outboxObserver = { [weak self] added, removed in
            self?.outboxChanged(added: added, removed: removed)
        }
        // Walks recorded before sync existed, such as M1's, go up once.
        try? store.queueRecordsNeverSent()
        refreshPendingCount()
    }

    /// Checks the account and syncs, then keeps checking for other devices' changes while in the foreground.
    func sceneDidBecomeActive() async {
        guard transport != nil else { return }
        start()
        foregroundTask?.cancel()
        let interval = foregroundFetchInterval
        foregroundTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: interval)
                guard !Task.isCancelled else { return }
                await self?.syncNow()
            }
        }
        await syncNow()
    }

    func sceneDidLeaveForeground() {
        foregroundTask?.cancel()
        foregroundTask = nil
    }

    /// Fetches other devices' changes, then sends this device's (`SYNC-01`, `OFF-02`).
    func syncNow() async {
        guard let transport else { return }
        start()
        await refreshAccountStatus()
        guard account == .available, syncingAccount != nil else { return }
        await perform {
            try await transport.fetchChanges()
            try await transport.sendChanges()
        }
    }

    func sendNow() async {
        guard let transport, account == .available, syncingAccount != nil else { return }
        await perform { try await transport.sendChanges() }
    }

    func refreshAccountStatus() async {
        guard let transport else { return }
        let status = await transport.accountStatus()
        if status == .available {
            if let identifier = await transport.accountIdentifier() { sync(account: identifier) }
        } else {
            stopSyncingAccount()
        }
        if account != status, status == .available { quotaExceeded = false }
        account = status
        updateStatus()
    }

    /// Syncs the records of `identifier`, the signed-in account, and only those.
    ///
    /// The store adopts the account first: on the first sign-in it claims the records made before, and on a
    /// switch it hides the previous account's records, which stay on the device out of sync until that account
    /// signs in again. Then the account's own pending changes go to the transport.
    private func sync(account identifier: String) {
        guard let transport, syncingAccount != identifier else { return }
        start()
        syncingAccount = nil
        sentChangeCounts = [:]
        // Whatever the transport holds belongs to the store's current account, which may not be this one.
        transport.removePending((try? store.pendingChanges()) ?? [])
        guard (try? store.adopt(account: identifier)) != nil else { return }
        syncingAccount = identifier
        transport.start()
        transport.addPending((try? store.pendingChanges()) ?? [])
        refreshPendingCount()
    }

    /// Stops handing the current account's changes to the transport, after a sign-out or before a switch.
    private func stopSyncingAccount() {
        guard syncingAccount != nil else { return }
        syncingAccount = nil
        sentChangeCounts = [:]
        transport?.removePending((try? store.pendingChanges()) ?? [])
        updateStatus()
    }

    private func perform(_ operation: () async throws -> Void) async {
        activeOperations += 1
        updateStatus()
        defer {
            activeOperations -= 1
            updateStatus()
        }
        do {
            try await operation()
            networkUnavailable = false
            defaults.set(now(), forKey: Self.lastSyncedKey)
        } catch CloudTransportError.networkUnavailable {
            networkUnavailable = true
        } catch CloudTransportError.quotaExceeded {
            quotaExceeded = true
        } catch CloudTransportError.notAuthenticated {
            await refreshAccountStatus()
        } catch {
            // Anything else is temporary: the changes stay in the outbox and go out on the next try.
            networkUnavailable = true
        }
    }

    // MARK: First launch

    /// Looks for the Walker's existing Touch Grass data in iCloud for at most `timeout` (`ONB-06`).
    ///
    /// The fetch keeps going after the answer, so a restore that takes longer still completes.
    func checkForExistingData(timeout: Duration = .seconds(10)) async -> RestoreCheck {
        guard let transport else { return .couldNotCheck }
        start()
        let clock = ContinuousClock()
        let deadline = clock.now + timeout
        let checked: Bool? = await withDeadline(deadline) { [weak self] in
            await self?.refreshAccountStatus()
            return true
        }
        guard checked != nil else { return .timedOut }
        guard account == .available, syncingAccount != nil else { return .couldNotCheck }

        // The fetch runs on after the answer, so a large Journal keeps arriving in the background.
        let progress = FetchProgress()
        Task { [weak self] in
            await self?.perform { try await transport.fetchChanges() }
            progress.succeeded = self?.networkUnavailable != true
            progress.isFinished = true
        }
        // Answer as soon as the Plant arrives, since onboarding then leaves out naming it (`ONB-06`). Records arrive in
        // no particular order, so other data alone waits for the fetch to finish, or for the deadline.
        while clock.now < deadline {
            if (try? store.plants().isEmpty) == false { return .found }
            if progress.isFinished {
                if (try? store.isEmpty()) == false { return .found }
                return progress.succeeded ? .nothingFound : .couldNotCheck
            }
            try? await Task.sleep(for: .milliseconds(100))
        }
        return (try? store.isEmpty()) == false ? .found : .timedOut
    }

    private final class FetchProgress {
        var isFinished = false
        var succeeded = false
    }

    private func withDeadline<T: Sendable>(_ deadline: ContinuousClock.Instant, _ work: @escaping @MainActor () async -> T) async -> T? {
        await withTaskGroup(of: T?.self) { group in
            group.addTask { await work() }
            group.addTask {
                try? await Task.sleep(until: deadline, clock: .continuous)
                return nil
            }
            let first = await group.next() ?? nil
            group.cancelAll()
            return first
        }
    }

    // MARK: Deleting all data

    /// Fetches what other devices sent since the last sync, for at most `timeout`, so that deleting all data also
    /// deletes it (`SET-05`). Without iCloud there is nothing to fetch.
    func fetchBeforeDeletingEverything(timeout: Duration = .seconds(10)) async {
        guard let transport else { return }
        await refreshAccountStatus()
        guard account == .available, syncingAccount != nil else { return }
        _ = await withDeadline(ContinuousClock.now + timeout) { [weak self] in
            await self?.perform { try await transport.fetchChanges() }
            return true
        }
    }

    /// Forgets that the Walker has seen the notice that sync stopped working, as on a first launch.
    func forgetNotice() {
        defaults.removeObject(forKey: Self.noticeSeenKey)
        isNoticeShown = false
        updateStatus()
    }

    // MARK: Notice

    func dismissNotice() {
        isNoticeShown = false
        defaults.set(true, forKey: Self.noticeSeenKey)
    }

    // MARK: Status

    private func updateStatus() {
        status = computeStatus()
        if status.unavailableReason != nil, !defaults.bool(forKey: Self.noticeSeenKey) {
            isNoticeShown = true
        }
    }

    private func computeStatus() -> SyncStatus {
        guard transport != nil else { return .notConfigured }
        switch account {
        case nil: return .checking
        case .noAccount: return .unavailable(.noAccount)
        case .restricted: return .unavailable(.restricted)
        case .temporarilyUnavailable: return .unavailable(.temporarilyUnavailable)
        case .couldNotDetermine: return .waitingForNetwork
        case .available: break
        }
        // The account is there, but which one it is cannot be read until the device is online.
        if syncingAccount == nil { return .waitingForNetwork }
        if quotaExceeded { return .unavailable(.storageFull) }
        if activeOperations > 0 { return .syncing }
        if networkUnavailable { return .waitingForNetwork }
        if pendingCount > 0 { return .syncing }
        return .upToDate(lastSynced: lastSyncedAt)
    }

    private func refreshPendingCount() {
        pendingCount = (try? store.pendingChanges().count) ?? 0
        updateStatus()
    }

    // MARK: Outbox

    private func outboxChanged(added: [PendingChange], removed: [PendingChange]) {
        refreshPendingCount()
        guard syncingAccount != nil else { return }
        let addedSet = Set(added)
        transport?.removePending(removed.filter { !addedSet.contains($0) })
        transport?.addPending(added)
        guard !added.isEmpty, let sendDelay else { return }
        sendTask?.cancel()
        sendTask = Task { [weak self] in
            try? await Task.sleep(for: sendDelay)
            guard !Task.isCancelled else { return }
            await self?.sendNow()
        }
    }

    // MARK: CloudTransportDelegate

    func cloudRecordToSend(_ id: CloudRecordID) -> CloudRecord? {
        guard let state = store.recordState(id), state.needsSave,
              let record = try? store.cloudRecord(for: id, photos: photos) else {
            dropPendingSave(id)
            return nil
        }
        sentChangeCounts[id] = state.changeCount
        return record
    }

    private func dropPendingSave(_ id: CloudRecordID) {
        guard let state = store.recordState(id), state.needsSave else { return }
        state.needsSave = false
        store.noteOutboxRemoval(.save(id))
        try? store.commit()
    }

    func cloudTransport(didSave records: [CloudRecord]) {
        try? store.didSave(records, sentChangeCounts: sentChangeCounts)
        for record in records { sentChangeCounts[record.id] = nil }
        quotaExceeded = false
        refreshPendingCount()
    }

    func cloudTransport(didDelete ids: [CloudRecordID]) {
        try? store.didDelete(ids)
        refreshPendingCount()
    }

    func cloudTransport(didFailToSave failures: [(CloudRecordID, CloudSaveFailure)]) {
        for (id, failure) in failures {
            sentChangeCounts[id] = nil
            switch failure {
            case .conflict(let server):
                try? store.resolveConflict(with: server, photos: photos)
            case .deletedOnServer:
                // Another device deleted it: the deletion wins over this device's edit (`SYNC-03`).
                try? store.applyDeletions([id], photos: photos)
            case .quotaExceeded:
                quotaExceeded = true
            case .notAuthenticated:
                Task { await refreshAccountStatus() }
            case .temporary:
                break
            }
        }
        refreshPendingCount()
    }

    func cloudTransport(didFailToDelete ids: [CloudRecordID]) {
        refreshPendingCount()
    }

    func cloudTransport(didFetch modifications: [CloudRecord], deletions: [CloudRecordID]) {
        // A batch holds each record's latest state once, so deletions go first: what iCloud no longer has is gone before
        // the merge rules look at what remains.
        if !deletions.isEmpty { try? store.applyDeletions(deletions, photos: photos) }
        _ = try? store.applyFetched(modifications, photos: photos)
        refreshPendingCount()
    }

    func cloudTransportDidFinishFetching() {
        try? store.settlePlants()
        refreshPendingCount()
    }

    func cloudTransport(didReset reset: CloudZoneReset) {
        switch reset {
        case .zoneDeleted:
            // The device's data is never deleted by a reset: it is uploaded again (`REL-02`).
            sentChangeCounts = [:]
            try? store.requeueEverything()
        case .signedIn(let identifier):
            if syncingAccount == identifier {
                // The transport forgot its pending changes with the reset, even though the account is the same.
                sentChangeCounts = [:]
                transport?.addPending((try? store.pendingChanges()) ?? [])
            } else {
                sync(account: identifier)
            }
            Task { await refreshAccountStatus() }
        case .signedOut:
            stopSyncingAccount()
            Task { await refreshAccountStatus() }
        }
        refreshPendingCount()
    }

    func cloudTransportAccountMayHaveChanged() {
        Task { await refreshAccountStatus() }
    }
}
