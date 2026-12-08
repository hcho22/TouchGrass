# Delete all data deletes record by record, through the outbox

`SET-05` removes every Walk, Sighting, Streak Freeze spend, Favourite Sighting pick, the Plant, and the preferences from the device and from the Walker's iCloud, then returns the app to its first launch.
ADR 0005 already treats a deleted iCloud zone as something to recover from by uploading the device's data again, so deleting the zone cannot be how the Walker deletes their data: every other device would put it straight back.

So "Delete all data" deletes the signed-in account's records one by one, the same way deleting a Sighting does.
It first fetches from iCloud for up to 10 seconds, so records other devices sent since the last sync are known and deleted too.
Then, in one save, it removes the records from the store and leaves a tombstone in the outbox for every record iCloud may hold.
The tombstones send the deletions whenever iCloud is reachable, keep a fetch from bringing a deleted record back in the meantime, and reach every other device as ordinary deletions, which win over any edit those devices had not sent yet (`SYNC-03`).

The account rules of ADR 0005 hold throughout:

- A device that never signed in to iCloud sent nothing, so it leaves no tombstones.
- The tombstones belong to the account whose records they delete, so a switch of iCloud account before they are sent keeps them waiting for that account.
- Records of another account that are hidden on the device belong to that account, not to the Walker deleting their data, and stay as they are.

Two records are the same on every device because every device derives their identifiers: the preferences and each date's Favourite Sighting pick.
When the Walker onboards again before the deletion has reached iCloud, the new preferences reuse the deleted record's identifier, so:

- The new copy waits behind the tombstone and goes up once iCloud confirms the deletion.
- A fetched deletion of the old copy never removes a new copy that is still waiting to be sent.
- A device that missed the deletion and then fetches the new copy takes it whole instead of merging, which it can tell because only a replacement ever makes iCloud's copy newer: merges only move its creation time earlier.

Plants have their own identifiers, but a fetch can bring the new Plant in one batch and the old one's deletion in a later batch, so the rule that keeps the first Plant created (`SYNC-05`) runs once a fetch has delivered everything, and each batch applies its deletions before its other records.

## Considered Options

- Deleting the zone: one call removes everything in iCloud at once, but other devices see a zone deletion, which ADR 0005 answers by uploading their data again; telling "the Walker deleted everything" from "iCloud lost the zone" would need a marker record that itself has to survive the deletion; rejected.
- Deleting only on the device and leaving iCloud to the Walker: breaks `SET-05`.
- Also deleting other accounts' hidden records: the device cannot reach those accounts' iCloud, so they would come back when that account signs in, and any unsent changes of theirs would be lost; rejected.

## Consequences

- Deleting years of data sends one deletion per record; `CKSyncEngine` batches them.
- A record another device sends after the fetch and before the deletions land stays in iCloud; that device's own copy of the deleted records is still deleted when it next syncs.
- Copies the Walker saved to the Photos library stay there (`SIGHT-12`).
