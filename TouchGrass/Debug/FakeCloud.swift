#if DEBUG
import Darwin
import Foundation

/// A stand-in for the Walker's private iCloud database, for unit tests, UI tests, and the simulator.
///
/// It keeps CloudKit's rules that sync depends on: each record has a change tag, a save based on an old tag is
/// refused with the server's version (a conflict), a save of a record deleted on the server fails, deletions
/// win, and fetches return each changed record once since a change token. Assets are counted, so tests can
/// check that a photo is uploaded once (`SYNC-03`).
///
/// In memory by default. Given a directory, it keeps its records there under a file lock, so several app
/// processes, such as two simulators, can share it like two phones share one iCloud account.
final class FakeCloudServer {
    private struct Stored: Codable {
        var type: String
        var fields: [String: CloudValue]
        var assetFile: String?
        var tag: Int
    }

    private struct Contents: Codable {
        var records: [String: Stored] = [:]
        /// Every change in order: the record name and whether it was a deletion.
        var log: [LogEntry] = []
        var assetUploads: [String: Int] = [:]
        /// Goes up when the whole zone is deleted, which devices learn about as a reset, not as record deletions.
        var zoneGeneration = 0
    }

    private struct LogEntry: Codable {
        var name: String
        var deleted: Bool
    }

    private struct SystemFields: Codable {
        var tag: Int
    }

    private var contents = Contents()
    private let directory: URL?
    private let assetDirectory: URL
    /// The Walker's iCloud storage is full: every save fails.
    var quotaExceeded = false

    init(directory: URL? = nil) {
        self.directory = directory
        assetDirectory = (directory ?? FileManager.default.temporaryDirectory.appending(path: "FakeCloud-\(UUID().uuidString)"))
            .appending(path: "assets", directoryHint: .isDirectory)
        try? FileManager.default.createDirectory(at: assetDirectory, withIntermediateDirectories: true)
    }

    // MARK: What tests look at

    var recordNames: Set<String> { access { Set($0.records.keys) } }

    func record(_ id: CloudRecordID) -> CloudRecord? {
        access { contents in contents.records[id.recordName].map { self.cloudRecord(id, $0) } }
    }

    func assetUploads(_ id: CloudRecordID) -> Int {
        access { $0.assetUploads[id.recordName] ?? 0 }
    }

    // MARK: Operations

    /// The current state of every record changed since `token`, and the new token.
    func changes(since token: Int) -> (modifications: [CloudRecord], deletions: [CloudRecordID], token: Int) {
        access { contents in
            var seen = Set<String>()
            var modifications: [CloudRecord] = []
            var deletions: [CloudRecordID] = []
            for entry in contents.log.dropFirst(token) where seen.insert(entry.name).inserted {
                guard let id = CloudRecordID(recordName: entry.name) else { continue }
                if let stored = contents.records[entry.name] {
                    modifications.append(cloudRecord(id, stored))
                } else {
                    deletions.append(id)
                }
            }
            return (modifications, deletions, contents.log.count)
        }
    }

    func save(_ record: CloudRecord) -> Result<CloudRecord, CloudSaveFailure> {
        if quotaExceeded { return .failure(.quotaExceeded) }
        return modify { contents in
            let name = record.id.recordName
            let basedOn = record.systemFields.flatMap { try? JSONDecoder().decode(SystemFields.self, from: $0) }?.tag
            var stored: Stored
            if let existing = contents.records[name] {
                guard basedOn == existing.tag else { return .failure(.conflict(cloudRecord(record.id, existing))) }
                stored = existing
                stored.fields.merge(record.fields) { _, new in new }
                stored.tag += 1
            } else {
                // Saving a version of a record that the server no longer has: it was deleted.
                guard basedOn == nil else { return .failure(.deletedOnServer) }
                stored = Stored(type: record.id.type.rawValue, fields: record.fields, assetFile: nil, tag: 1)
            }
            if let asset = record.asset, let data = try? Data(contentsOf: asset) {
                let file = "\(name).\(asset.pathExtension.isEmpty ? "bin" : asset.pathExtension)"
                try? data.write(to: assetDirectory.appending(path: file), options: .atomic)
                stored.assetFile = file
                contents.assetUploads[name, default: 0] += 1
            }
            contents.records[name] = stored
            contents.log.append(LogEntry(name: name, deleted: false))
            return .success(cloudRecord(record.id, stored))
        }
    }

    /// Deletes a record. Like CloudKit, a deletion does not check the record's version, so it wins.
    func delete(_ id: CloudRecordID) {
        modify { contents in
            let name = id.recordName
            guard let stored = contents.records.removeValue(forKey: name) else { return }
            if let file = stored.assetFile { try? FileManager.default.removeItem(at: assetDirectory.appending(path: file)) }
            contents.log.append(LogEntry(name: name, deleted: true))
        }
    }

    /// Deletes everything, as when the Walker removes Touch Grass's data from iCloud settings.
    func deleteZone() {
        modify { contents in
            contents.records = [:]
            contents.log = []
            contents.zoneGeneration += 1
        }
    }

    var zoneGeneration: Int { access { $0.zoneGeneration } }

    private func cloudRecord(_ id: CloudRecordID, _ stored: Stored) -> CloudRecord {
        CloudRecord(
            id: id,
            fields: stored.fields,
            asset: stored.assetFile.map { assetDirectory.appending(path: $0) },
            systemFields: try? JSONEncoder().encode(SystemFields(tag: stored.tag))
        )
    }

    // MARK: Storage

    private func access<T>(_ body: (Contents) -> T) -> T {
        withLock {
            load()
            return body(contents)
        }
    }

    @discardableResult
    private func modify<T>(_ body: (inout Contents) -> T) -> T {
        withLock {
            load()
            let result = body(&contents)
            if let file = contentsFile, let data = try? JSONEncoder().encode(contents) {
                try? data.write(to: file, options: .atomic)
            }
            return result
        }
    }

    private var contentsFile: URL? { directory?.appending(path: "records.json") }

    private func load() {
        guard let file = contentsFile, let data = try? Data(contentsOf: file),
              let stored = try? JSONDecoder().decode(Contents.self, from: data) else { return }
        contents = stored
    }

    private func withLock<T>(_ body: () -> T) -> T {
        guard let directory else { return body() }
        let lockPath = directory.appending(path: "lock").path
        let descriptor = open(lockPath, O_CREAT | O_RDWR, 0o644)
        guard descriptor >= 0 else { return body() }
        defer { close(descriptor) }
        flock(descriptor, LOCK_EX)
        defer { flock(descriptor, LOCK_UN) }
        return body()
    }
}

/// One device's connection to a `FakeCloudServer`, shaped like `CKSyncEngine`.
final class FakeCloudTransport: CloudTransport {
    weak var delegate: CloudTransportDelegate?
    private(set) var server: FakeCloudServer
    /// What iOS reports about this device's iCloud account.
    var account: CloudAccountStatus = .available
    /// The signed-in account's identifier, like a CloudKit user record name.
    private(set) var accountID: String
    /// Airplane mode: nothing reaches the server.
    var isOnline = true
    /// Debug builds can hold each photo back for a moment, to show Sightings arriving before their photos.
    var photoDelay: Duration?
    /// How long a fetch takes to reach the server, for slow-connection checks.
    var fetchDelay: Duration?
    /// Runs after a record is built for sending and before the server answers, as while an upload is under way.
    var whileSending: ((CloudRecordID) -> Void)?
    private(set) var pending: [PendingChange] = []
    private(set) var token: Int {
        get { tokenStore?.integer(forKey: tokenKey) ?? memoryToken }
        set { if let tokenStore { tokenStore.set(newValue, forKey: tokenKey) } else { memoryToken = newValue } }
    }

    private var memoryToken = 0
    private var memoryGeneration: Int?
    private let tokenStore: UserDefaults?
    private let tokenKey = "TGFakeCloudToken"
    private let generationKey = "TGFakeCloudZoneGeneration"

    private var knownZoneGeneration: Int? {
        get { tokenStore.map { $0.object(forKey: generationKey) as? Int } ?? memoryGeneration }
        set { if let tokenStore { tokenStore.set(newValue, forKey: generationKey) } else { memoryGeneration = newValue } }
    }

    init(server: FakeCloudServer, accountID: String = "_fakeWalker", tokenStore: UserDefaults? = nil) {
        self.server = server
        self.accountID = accountID
        self.tokenStore = tokenStore
    }

    func start() {}

    func accountStatus() async -> CloudAccountStatus { account }

    func accountIdentifier() async -> String? { account == .available ? accountID : nil }

    /// Signs this device in to another iCloud account, whose private database is `server`. Like `CKSyncEngine`, it
    /// forgets its pending changes and change token, then reports the new account.
    func signIn(to server: FakeCloudServer, as accountID: String) {
        self.server = server
        self.accountID = accountID
        account = .available
        pending = []
        resetServerState()
        delegate?.cloudTransport(didReset: .signedIn(account: accountID))
    }

    /// Signs this device out of iCloud. Like `CKSyncEngine`, it forgets its pending changes, then reports it.
    func signOut() {
        account = .noAccount
        pending = []
        resetServerState()
        delegate?.cloudTransport(didReset: .signedOut)
    }

    func addPending(_ changes: [PendingChange]) {
        for change in changes where !pending.contains(change) {
            pending.removeAll { $0.id == change.id }
            pending.append(change)
        }
    }

    func removePending(_ changes: [PendingChange]) {
        pending.removeAll { changes.contains($0) }
    }

    func fetchChanges() async throws {
        try checkReachable()
        if let fetchDelay { try? await Task.sleep(for: fetchDelay) }
        let generation = server.zoneGeneration
        if let known = knownZoneGeneration, known != generation {
            knownZoneGeneration = generation
            token = 0
            delegate?.cloudTransport(didReset: .zoneDeleted)
        }
        knownZoneGeneration = generation
        let changes = server.changes(since: token)
        if let photoDelay {
            let photos = changes.modifications.filter { $0.id.type == .sightingPhoto }
            delegate?.cloudTransport(didFetch: changes.modifications.filter { $0.id.type != .sightingPhoto }, deletions: changes.deletions)
            token = changes.token
            for photo in photos {
                try? await Task.sleep(for: photoDelay)
                delegate?.cloudTransport(didFetch: [photo], deletions: [])
            }
        } else {
            delegate?.cloudTransport(didFetch: changes.modifications, deletions: changes.deletions)
            token = changes.token
        }
        delegate?.cloudTransportDidFinishFetching()
    }

    func sendChanges() async throws {
        try checkReachable()
        let batch = pending
        var saved: [CloudRecord] = []
        var deleted: [CloudRecordID] = []
        var failed: [(CloudRecordID, CloudSaveFailure)] = []
        for change in batch {
            switch change {
            case .delete(let id):
                server.delete(id)
                deleted.append(id)
                removePending([change])
            case .save(let id):
                guard let record = delegate?.cloudRecordToSend(id) else {
                    removePending([change])
                    continue
                }
                whileSending?(id)
                switch server.save(record) {
                case .success(let stored):
                    saved.append(stored)
                    removePending([change])
                case .failure(.quotaExceeded):
                    failed.append((id, .quotaExceeded))
                case .failure(let failure):
                    failed.append((id, failure))
                    removePending([change])
                }
            }
        }
        if !deleted.isEmpty { delegate?.cloudTransport(didDelete: deleted) }
        if !saved.isEmpty { delegate?.cloudTransport(didSave: saved) }
        if !failed.isEmpty { delegate?.cloudTransport(didFailToSave: failed) }
    }

    func resetServerState() {
        token = 0
        knownZoneGeneration = nil
    }

    private func checkReachable() throws {
        guard isOnline else { throw CloudTransportError.networkUnavailable }
        guard account == .available else { throw CloudTransportError.notAuthenticated }
    }
}
#endif
