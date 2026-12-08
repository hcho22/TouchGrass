import CloudKit
import Foundation

/// Syncs through the Walker's private iCloud database with `CKSyncEngine` (ADR 0005).
///
/// Every record lives in one custom zone of the private database; Touch Grass never uses the public database or
/// shared zones (`DATA-01`). `CKSyncEngine` schedules sends, retries after network loss (`OFF-02`), and fetches on
/// launch and on push. The app adds a fetch whenever it comes to the foreground and runs no background mode
/// (`BATT-01`).
///
/// Only created when the build has an iCloud container (see the README); without the entitlement CloudKit would
/// stop the app.
final class CloudKitTransport: CloudTransport {
    weak var delegate: CloudTransportDelegate?

    private let container: CKContainer
    private let stateURL: URL
    private var engine: CKSyncEngine?

    /// The only database Touch Grass uses (`DATA-01`, `PRIV-02`).
    static let databaseScope = CKDatabase.Scope.private

    static let zoneID = CKRecordZone.ID(zoneName: "TouchGrass", ownerName: CKCurrentUserDefaultName)

    init(containerIdentifier: String, stateURL: URL) {
        container = CKContainer(identifier: containerIdentifier)
        self.stateURL = stateURL
    }

    static var defaultStateURL: URL {
        URL.applicationSupportDirectory.appending(path: "CloudSyncState.json")
    }

    // MARK: CloudTransport

    func start() {
        guard engine == nil else { return }
        let saved = loadState()
        var configuration = CKSyncEngine.Configuration(
            database: container.database(with: Self.databaseScope),
            stateSerialization: saved,
            delegate: self
        )
        configuration.automaticallySync = true
        let engine = CKSyncEngine(configuration)
        self.engine = engine
        if saved == nil {
            engine.state.add(pendingDatabaseChanges: [.saveZone(CKRecordZone(zoneID: Self.zoneID))])
        }
    }

    func accountStatus() async -> CloudAccountStatus {
        switch try? await container.accountStatus() {
        case .available: .available
        case .noAccount: .noAccount
        case .restricted: .restricted
        case .temporarilyUnavailable: .temporarilyUnavailable
        default: .couldNotDetermine
        }
    }

    func accountIdentifier() async -> String? {
        try? await container.userRecordID().recordName
    }

    func addPending(_ changes: [PendingChange]) {
        guard !changes.isEmpty else { return }
        start()
        engine?.state.add(pendingRecordZoneChanges: changes.map(Self.engineChange))
    }

    func removePending(_ changes: [PendingChange]) {
        guard !changes.isEmpty else { return }
        engine?.state.remove(pendingRecordZoneChanges: changes.map(Self.engineChange))
    }

    func fetchChanges() async throws {
        start()
        do {
            try await engine?.fetchChanges()
        } catch {
            throw Self.transportError(error)
        }
    }

    func sendChanges() async throws {
        start()
        do {
            try await engine?.sendChanges()
        } catch {
            throw Self.transportError(error)
        }
    }

    func resetServerState() {
        engine = nil
        try? FileManager.default.removeItem(at: stateURL)
        start()
    }

    // MARK: State

    private func loadState() -> CKSyncEngine.State.Serialization? {
        guard let data = try? Data(contentsOf: stateURL) else { return nil }
        return try? JSONDecoder().decode(CKSyncEngine.State.Serialization.self, from: data)
    }

    private func saveState(_ state: CKSyncEngine.State.Serialization) {
        guard let data = try? JSONEncoder().encode(state) else { return }
        try? data.write(to: stateURL, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }

    // MARK: Mapping

    private static func recordID(_ id: CloudRecordID) -> CKRecord.ID {
        CKRecord.ID(recordName: id.recordName, zoneID: zoneID)
    }

    private static func engineChange(_ change: PendingChange) -> CKSyncEngine.PendingRecordZoneChange {
        switch change {
        case .save(let id): .saveRecord(recordID(id))
        case .delete(let id): .deleteRecord(recordID(id))
        }
    }

    private static func transportError(_ error: Error) -> CloudTransportError {
        switch (error as? CKError)?.code {
        case .networkUnavailable, .networkFailure, .serviceUnavailable, .requestRateLimited, .zoneBusy:
            .networkUnavailable
        case .notAuthenticated:
            .notAuthenticated
        case .quotaExceeded:
            .quotaExceeded
        default:
            .other(String(describing: error))
        }
    }

    // MARK: Events

    private func handle(_ event: CKSyncEngine.Event) {
        switch event {
        case .stateUpdate(let update):
            saveState(update.stateSerialization)

        case .accountChange(let change):
            switch change.changeType {
            case .signIn(let currentUser), .switchAccounts(_, let currentUser):
                delegate?.cloudTransport(didReset: .signedIn(account: currentUser.recordName))
            case .signOut:
                delegate?.cloudTransport(didReset: .signedOut)
            @unknown default:
                delegate?.cloudTransportAccountMayHaveChanged()
            }

        case .fetchedDatabaseChanges(let changes):
            for deletion in changes.deletions where deletion.zoneID == Self.zoneID {
                engine?.state.add(pendingDatabaseChanges: [.saveZone(CKRecordZone(zoneID: Self.zoneID))])
                delegate?.cloudTransport(didReset: .zoneDeleted)
            }

        case .fetchedRecordZoneChanges(let changes):
            let modifications = changes.modifications.compactMap { CloudKitRecordCoding.cloudRecord(from: $0.record) }
            let deletions = changes.deletions.compactMap { CloudRecordID(recordName: $0.recordID.recordName) }
            delegate?.cloudTransport(didFetch: modifications, deletions: deletions)

        case .sentRecordZoneChanges(let sent):
            handleSent(sent)

        case .didFetchChanges:
            delegate?.cloudTransportDidFinishFetching()

        case .sentDatabaseChanges, .willFetchChanges, .willFetchRecordZoneChanges, .didFetchRecordZoneChanges,
             .willSendChanges, .didSendChanges:
            break

        @unknown default:
            break
        }
    }

    private func handleSent(_ sent: CKSyncEngine.Event.SentRecordZoneChanges) {
        let saved = sent.savedRecords.compactMap { CloudKitRecordCoding.cloudRecord(from: $0, includingAsset: false) }
        if !saved.isEmpty { delegate?.cloudTransport(didSave: saved) }

        var deleted = sent.deletedRecordIDs.compactMap { CloudRecordID(recordName: $0.recordName) }
        var undeleted: [CloudRecordID] = []
        for (recordID, error) in sent.failedRecordDeletes {
            guard let id = CloudRecordID(recordName: recordID.recordName) else { continue }
            // Deleting a record that is already gone is a deletion done.
            if error.code == .unknownItem { deleted.append(id) } else { undeleted.append(id) }
        }
        if !deleted.isEmpty { delegate?.cloudTransport(didDelete: deleted) }
        if !undeleted.isEmpty { delegate?.cloudTransport(didFailToDelete: undeleted) }

        var failures: [(CloudRecordID, CloudSaveFailure)] = []
        for failed in sent.failedRecordSaves {
            guard let id = CloudRecordID(recordName: failed.record.recordID.recordName) else { continue }
            switch failed.error.code {
            case .serverRecordChanged:
                if let server = failed.error.serverRecord.flatMap({ CloudKitRecordCoding.cloudRecord(from: $0) }) {
                    failures.append((id, .conflict(server)))
                } else {
                    failures.append((id, .temporary))
                    engine?.state.add(pendingRecordZoneChanges: [.saveRecord(failed.record.recordID)])
                }
            case .unknownItem:
                failures.append((id, .deletedOnServer))
            case .zoneNotFound, .userDeletedZone:
                engine?.state.add(pendingDatabaseChanges: [.saveZone(CKRecordZone(zoneID: Self.zoneID))])
                engine?.state.add(pendingRecordZoneChanges: [.saveRecord(failed.record.recordID)])
                failures.append((id, .temporary))
            case .quotaExceeded:
                engine?.state.add(pendingRecordZoneChanges: [.saveRecord(failed.record.recordID)])
                failures.append((id, .quotaExceeded))
            case .notAuthenticated:
                engine?.state.add(pendingRecordZoneChanges: [.saveRecord(failed.record.recordID)])
                failures.append((id, .notAuthenticated))
            default:
                // Network loss, a busy server, or a rate limit: the change goes out on a later send.
                engine?.state.add(pendingRecordZoneChanges: [.saveRecord(failed.record.recordID)])
                failures.append((id, .temporary))
            }
        }
        if !failures.isEmpty { delegate?.cloudTransport(didFailToSave: failures) }
    }

    private func nextBatch(_ context: CKSyncEngine.SendChangesContext, engine: CKSyncEngine) async -> CKSyncEngine.RecordZoneChangeBatch? {
        let pending = engine.state.pendingRecordZoneChanges.filter { context.options.scope.contains($0) }
        guard !pending.isEmpty else { return nil }
        return await CKSyncEngine.RecordZoneChangeBatch(pendingChanges: pending) { [weak self] recordID in
            await self?.record(for: recordID, engine: engine)
        }
    }

    private func record(for recordID: CKRecord.ID, engine: CKSyncEngine) -> CKRecord? {
        guard let id = CloudRecordID(recordName: recordID.recordName),
              let record = delegate?.cloudRecordToSend(id) else {
            engine.state.remove(pendingRecordZoneChanges: [.saveRecord(recordID)])
            return nil
        }
        return CloudKitRecordCoding.ckRecord(from: record, zoneID: Self.zoneID)
    }
}

extension CloudKitTransport: CKSyncEngineDelegate {
    func handleEvent(_ event: CKSyncEngine.Event, syncEngine: CKSyncEngine) async {
        handle(event)
    }

    func nextRecordZoneChangeBatch(_ context: CKSyncEngine.SendChangesContext, syncEngine: CKSyncEngine) async -> CKSyncEngine.RecordZoneChangeBatch? {
        await nextBatch(context, engine: syncEngine)
    }
}

/// Converts between `CloudRecord` and `CKRecord`.
nonisolated enum CloudKitRecordCoding {
    static func ckRecord(from record: CloudRecord, zoneID: CKRecordZone.ID) -> CKRecord {
        let ckRecord = record.systemFields.flatMap(Self.record(fromSystemFields:))
            ?? CKRecord(recordType: record.id.type.rawValue, recordID: CKRecord.ID(recordName: record.id.recordName, zoneID: zoneID))
        for (key, value) in record.fields {
            ckRecord[key] = switch value {
            case .string(let string): string as CKRecordValue
            case .int(let int): Int64(int) as CKRecordValue
            case .double(let double): double as CKRecordValue
            case .date(let date): date as CKRecordValue
            case .bool(let bool): Int64(bool ? 1 : 0) as CKRecordValue
            }
        }
        if let asset = record.asset {
            ckRecord[CloudField.photo] = CKAsset(fileURL: asset)
        }
        return ckRecord
    }

    /// The record as a `CloudRecord`, or `nil` when it is not one of Touch Grass's records.
    static func cloudRecord(from ckRecord: CKRecord, includingAsset: Bool = true) -> CloudRecord? {
        guard let id = CloudRecordID(recordName: ckRecord.recordID.recordName),
              id.type.rawValue == ckRecord.recordType else { return nil }
        var record = CloudRecord(id: id, systemFields: systemFields(of: ckRecord))
        for key in ckRecord.allKeys() where key != CloudField.photo {
            switch ckRecord[key] {
            case let string as String: record[key] = .string(string)
            case let date as Date: record[key] = .date(date)
            case let number as NSNumber:
                record[key] = CFNumberIsFloatType(number) ? .double(number.doubleValue) : .int(number.intValue)
            default: break
            }
        }
        if includingAsset {
            record.asset = (ckRecord[CloudField.photo] as? CKAsset)?.fileURL
        }
        return record
    }

    static func systemFields(of record: CKRecord) -> Data {
        let archiver = NSKeyedArchiver(requiringSecureCoding: true)
        record.encodeSystemFields(with: archiver)
        archiver.finishEncoding()
        return archiver.encodedData
    }

    static func record(fromSystemFields data: Data) -> CKRecord? {
        guard let unarchiver = try? NSKeyedUnarchiver(forReadingFrom: data) else { return nil }
        unarchiver.requiresSecureCoding = true
        defer { unarchiver.finishDecoding() }
        return CKRecord(coder: unarchiver)
    }
}
