import Foundation

/// The kinds of record Touch Grass keeps in the Walker's private iCloud database (`DATA-01`).
nonisolated enum CloudRecordType: String, CaseIterable, Sendable {
    case walk = "Walk"
    /// A Sighting's metadata: its Walk, capture time, and Lookalike.
    case sighting = "Sighting"
    /// A Sighting's photo, kept apart from its metadata so it is uploaded once and never rewritten when the
    /// Lookalike changes (`SYNC-03`), and so Sightings can show before their photos arrive (`SYNC-08`).
    case sightingPhoto = "SightingPhoto"
    case plant = "Plant"
    case preferences = "Preferences"
    case streakFreezeSpend = "StreakFreezeSpend"
    case favouriteSighting = "FavouriteSighting"
}

/// A record's identity in iCloud: its type and the stable identifier of the local record it mirrors.
///
/// The record name is `<type>.<uuid>`, so a pending change, which iCloud identifies by name alone, still says
/// which kind of record to build.
nonisolated struct CloudRecordID: Hashable, Sendable, CustomStringConvertible {
    var type: CloudRecordType
    var id: UUID

    init(_ type: CloudRecordType, _ id: UUID) {
        self.type = type
        self.id = id
    }

    init?(recordName: String) {
        let parts = recordName.split(separator: ".", maxSplits: 1)
        guard parts.count == 2,
              let type = CloudRecordType(rawValue: String(parts[0])),
              let id = UUID(uuidString: String(parts[1])) else { return nil }
        self.init(type, id)
    }

    var recordName: String { "\(type.rawValue).\(id.uuidString)" }
    var description: String { recordName }
}

/// A field value in a cloud record.
nonisolated enum CloudValue: Equatable, Codable, Sendable {
    case string(String)
    case int(Int)
    case double(Double)
    case date(Date)
    case bool(Bool)

    var string: String? { if case .string(let value) = self { value } else { nil } }
    var date: Date? { if case .date(let value) = self { value } else { nil } }

    /// CloudKit keeps numbers and booleans as numbers, so these read whichever form arrives.
    var int: Int? {
        switch self {
        case .int(let value): value
        case .double(let value): Int(exactly: value)
        case .bool(let value): value ? 1 : 0
        default: nil
        }
    }

    var double: Double? {
        switch self {
        case .double(let value): value
        case .int(let value): Double(value)
        default: nil
        }
    }

    var bool: Bool? {
        switch self {
        case .bool(let value): value
        case .int(let value): value != 0
        default: nil
        }
    }

    /// Whether two values are the same once they have been through iCloud, which keeps times to the
    /// millisecond and numbers and booleans as numbers.
    func matches(_ other: CloudValue?) -> Bool {
        guard let other else { return false }
        switch (self, other) {
        case (.date(let lhs), .date(let rhs)): return MergeRules.isSameTime(lhs, rhs)
        case (.string(let lhs), .string(let rhs)): return lhs == rhs
        case (.double, _), (_, .double): return abs((double ?? .nan) - (other.double ?? .nan)) <= 1e-9 * max(1, abs(double ?? 0))
        default: return int != nil && int == other.int
        }
    }
}

/// One record as it travels between this device and iCloud, independent of CloudKit's types.
///
/// Fields absent from `fields` are not sent and are left as they are on the server.
nonisolated struct CloudRecord: Equatable, Sendable {
    var id: CloudRecordID
    var fields: [String: CloudValue]
    /// A file to upload with the record, or the downloaded file of a fetched record. Only Sighting photos have one.
    var asset: URL?
    /// The transport's opaque bookkeeping for the server version this record is based on.
    var systemFields: Data?

    init(id: CloudRecordID, fields: [String: CloudValue] = [:], asset: URL? = nil, systemFields: Data? = nil) {
        self.id = id
        self.fields = fields
        self.asset = asset
        self.systemFields = systemFields
    }

    subscript(key: String) -> CloudValue? {
        get { fields[key] }
        set { fields[key] = newValue }
    }
}

/// A change waiting to be sent.
nonisolated enum PendingChange: Hashable, Sendable {
    case save(CloudRecordID)
    case delete(CloudRecordID)

    var id: CloudRecordID {
        switch self {
        case .save(let id), .delete(let id): id
        }
    }
}

/// What iCloud reports about the Walker's account, as far as Touch Grass needs to know.
nonisolated enum CloudAccountStatus: String, Equatable, Sendable {
    case available
    /// No iCloud account, which iOS also reports when iCloud is turned off for Touch Grass.
    case noAccount
    /// Screen Time or device management keeps the app from iCloud.
    case restricted
    /// The account needs the Walker's attention, for example signing in again.
    case temporarilyUnavailable
    case couldNotDetermine
}

/// Why iCloud refused to save one record.
nonisolated enum CloudSaveFailure: Error, Equatable, Sendable {
    /// Another device changed the record first; this is the server's version, to merge with (`SYNC-01`).
    case conflict(CloudRecord)
    /// The record was deleted on the server; a deletion wins over any concurrent edit (`SYNC-03`).
    case deletedOnServer
    /// The Walker's iCloud storage is full (`OFF-03`).
    case quotaExceeded
    /// The account cannot be used right now.
    case notAuthenticated
    /// No connection, or iCloud is busy; the change stays pending and goes out later (`OFF-02`).
    case temporary
}

nonisolated enum CloudTransportError: Error, Equatable {
    case networkUnavailable
    case notAuthenticated
    case quotaExceeded
    case other(String)
}

/// How the private database changed for a reason other than a record change.
nonisolated enum CloudZoneReset: Equatable, Sendable {
    /// The zone that holds the Walker's records was deleted or purged, for example from iCloud settings.
    case zoneDeleted
    /// The Walker signed in to iCloud, or switched to another account, identified by its user record name.
    case signedIn(account: String)
    /// The Walker signed out of iCloud.
    case signedOut
}
