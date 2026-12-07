import Foundation

/// Whether the Walker's data is syncing through iCloud, and if not, why (`SET-04`).
nonisolated enum SyncStatus: Equatable, Sendable {
    /// This build has no iCloud container set up (a developer build); data stays on this phone.
    case notConfigured
    case checking
    case syncing
    case upToDate(lastSynced: Date?)
    /// Offline or iCloud cannot be reached; changes wait and go out by themselves later (`OFF-02`).
    case waitingForNetwork
    /// iCloud cannot take the Walker's data, so it stays on this phone only (`OFF-03`).
    case unavailable(SyncUnavailableReason)

    var unavailableReason: SyncUnavailableReason? {
        if case .unavailable(let reason) = self { reason } else { nil }
    }
}

nonisolated enum SyncUnavailableReason: String, Equatable, Sendable {
    /// iOS reports no iCloud account, which covers both being signed out of iCloud and iCloud being turned off
    /// for Touch Grass; iOS does not tell the two apart (see the M2 field protocol).
    case noAccount
    /// Screen Time or device management keeps Touch Grass from iCloud.
    case restricted
    /// The account needs attention in the Settings app, such as signing in again.
    case temporarilyUnavailable
    /// The Walker's iCloud storage is full.
    case storageFull
}

/// What the first-launch check found in the Walker's iCloud (`ONB-06`).
nonisolated enum RestoreCheck: Equatable, Sendable {
    /// Touch Grass data exists and is coming back to this phone.
    case found
    case nothingFound
    /// iCloud could not be checked (signed out, turned off, no connection, or not set up), so the app starts fresh;
    /// anything in iCloud merges in once sync works.
    case couldNotCheck
    /// No answer within the time limit; the app starts fresh and merges anything that arrives later.
    case timedOut
}
