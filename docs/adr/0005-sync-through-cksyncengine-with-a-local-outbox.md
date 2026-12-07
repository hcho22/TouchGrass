# Sync runs through CKSyncEngine, with the on-device store as the source of truth and its own outbox

ADR 0003 puts Walker data on the device and in the Walker's private iCloud, with no server of ours.
Touch Grass keeps every record in its own SwiftData store and syncs it with `CKSyncEngine` to one custom zone of the private database (`DATA-01`).
The store is always the source of truth: every feature works on it whether or not iCloud is reachable (`OFF-01`, `OFF-03`), and sync only moves records between stores.

A change that must reach other devices is marked in an outbox (`CloudRecordState`) in the same save as the change itself, so nothing the app has saved can be lost between the store and iCloud, even if the app is terminated before sending (`REL-02`, `OFF-02`).
The outbox entry names a record, not a copy of it: the record is built from the latest local value when `CKSyncEngine` is ready to send it.
A deletion leaves a tombstone in the outbox until iCloud confirms it, so a fetch can never bring a deleted Sighting back.

Concurrent changes merge by fixed rules in `MergeRules`, the same on every device whatever order they reconnect in, and the Walker is never asked (`SYNC-01`):

- An ended Walk never changes, and a Walk in progress never leaves its device (`SYNC-02`).
- A Sighting's photo is a separate record, written once and never again, so Lookalike edits never re-upload it (`SYNC-03`) and Sightings can appear before their photos (`SYNC-08`).
- Fields two devices can change carry the time of their last change, and the most recent wins, field by field (`SYNC-03`, `SYNC-04`); ties go to the larger value so every device picks the same one.
- A deletion wins over any concurrent edit (`SYNC-03`).
- Records that must be one across devices, the Preferences and each date's Favourite Sighting pick, use identifiers every device derives the same way, so they meet as one record and merge.
- When a merge leaves two Plants, the one created first stays (`SYNC-05`).
- Derived values are never stored, so they are always recomputed from the merged records (`DATA-03`, `SYNC-07`).

If the Walker's zone is deleted, the device keeps all its data and uploads it again; nothing a sync event does deletes local data except a record deletion made by the Walker on another device.

Every record belongs to one iCloud account, and a device shows and syncs only the records of the account it is signed in to.
The first account a device signs in to claims every record made before it, so a phone used without iCloud uploads its data on the first sign-in.
When the device switches to another account, the previous account's records stay on the device, hidden and never uploaded, and come back with their unsent changes if that account signs in again; this includes a Walk in progress, which resumes when its account returns.
Everything recorded for a Walk, its Sightings and their outbox entries, belongs to the Walk's account, never to whichever account is signed in when it is written, so a Sighting saved or a Walk ended just after a switch stays with its Walk and waits for that account.
Nothing is sent or fetched until the signed-in account is identified, so no record can reach an account it does not belong to.

`CKSyncEngine` sits behind the `CloudTransport` protocol.
`FakeCloudTransport` implements it against an in-memory or file-backed stand-in for the private database that keeps CloudKit's rules about change tags, conflicts, and deletions, so sync, conflicts, and unavailable iCloud are tested with several simulated devices, and debug builds can sync two simulators without an Apple developer account.

## Considered Options

- SwiftData's built-in CloudKit mirroring: least code, but it syncs everything, including a Walk in progress, offers no control over conflict rules or deletions racing edits, cannot tell the app when restore has found data, and cannot be tested without iCloud; rejected.
- Hand-written `CKModifyRecordsOperation` and `CKFetchRecordZoneChangesOperation` calls: full control, but reimplements the scheduling, batching, retry, rate limiting, and account handling that `CKSyncEngine` provides; rejected.
- Relying on `CKSyncEngine`'s own pending list as the only outbox: its state is saved asynchronously, after the store, so a termination between the two could drop a change; the app keeps its own outbox and hands it to the engine on every launch.

## Consequences

- The app has no background mode (`BATT-01`): `CKSyncEngine` sends and fetches while the app runs, push notifications tell it about other devices' changes while it is open, and the app also fetches whenever it comes to the foreground and once a minute while it stays there.
  Changes from other devices therefore appear when the app is next opened, not while it is suspended.
- iCloud is only used when the build carries the iCloud entitlement (`Config/iCloud.xcconfig`); without it the app is fully functional on the device and Settings says sync is not set up.
- iOS reports both "signed out of iCloud" and "iCloud turned off for this app" as no account, so Settings names both; the M2 field protocol records what iOS reports in each case.
- The CloudKit schema is created in the development environment on first use, and must be deployed to production in the CloudKit Console before a TestFlight build (M6).
