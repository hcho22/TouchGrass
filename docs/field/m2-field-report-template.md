# M2 field report

Copy this file to `docs/field/m2-field-report.md` and fill in every slot.
The steps are in [m2-field-protocol.md](m2-field-protocol.md).
Write "not done" with a reason for any slot you could not fill; never leave one blank.

## Build and phones

| | Phone A | Phone B |
| --- | --- | --- |
| Model | | |
| iOS version | | |
| Build commit | | |
| Field log: sync transport, container, iCloud account | | |
| Had M1 data before this build | | |
| Tester | | |
| Dates | | |

## Session A: a Walk reaches the other phone

| Check | Observed | Met |
| --- | --- | --- |
| Walk in progress on A does not appear on B or in the CloudKit Console (`SYNC-02`) | | |
| Ended Walk's Sightings appear on B, newest first, then their photos (`SYNC-01`, `SYNC-08`); time taken | | |
| Capture times match between phones | | |
| Completed Walks on the same date on both phones: both appear on both phones (`SYNC-09`) | | |
| Records only in the private database's `TouchGrass` zone; record types seen (`DATA-01`, `PRIV-02`) | | |

## Session B: offline Walks on both phones (`OFF-01`, `OFF-02`)

| Check | Phone A | Phone B |
| --- | --- | --- |
| Walk, camera, Journal, and Lookalike work in Airplane Mode | | |
| Settings status while offline | | |
| No sync-stopped notice on Home while offline | | |
| Own offline Walk and Lookalike reach the other phone after reconnecting | | |
| Any action needed beyond reconnecting | | |

## Session C: conflicting Lookalike edits (`SYNC-03`)

| Run | First edit (phone, text) | Later edit (phone, text) | Reconnected first | Result on A | Result on B | Any prompt | Met |
| --- | --- | --- | --- | --- | --- | --- | --- |
| C1 | A, "sleepy dragon" | B, "grumpy penguin" | A | | | | |
| C2 | B, "tiny cloud" | A, "giant cloud" | A | | | | |

## Session D: deletion during an edit (`SYNC-03`, `SIGHT-12`)

| Run | Deleted on | Edited on | Reconnected first | Gone from A | Gone from B | Gone from CloudKit Console | Walk outcome kept | Met |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| D1 | A | B | B | | | | | |
| D2 | A | B | A | | | | | |
| D3 (online, detail screen open on B) | A | - | - | | | | | |

## Session E: reinstall and new phone (`SYNC-08`, `ONB-06`, `DATA-04`)

| Check | Observed | Met |
| --- | --- | --- |
| Before: Walks, Sightings, three Lookalikes on A | | |
| Seconds from opening to "Welcome back!" (at most 10) | | |
| Placeholders shown, then photos | | |
| After: Walks, Sightings, and the three Lookalikes match | | |
| Account with no Touch Grass data: Home opens with no "Welcome back!" | | |
| M1 Walks uploaded and restored | | |

## Session F: iCloud signed out and turned off (`OFF-03`, `SET-04`)

| Check | Observed | Met |
| --- | --- | --- |
| Turned off for the app: Field log "iCloud account" value | | |
| Turned off for the app: Settings status title | | |
| One-time Home notice shown | | |
| Walk and Lookalike work while off | | |
| After turning back on: data reaches Phone A, notice does not return | | |
| Signed out: Field log "iCloud account" value | | |
| Signed out: Settings status title | | |
| Signed out: every feature works, Journal intact, no second notice | | |
| After signing back in: data goes up, nothing duplicated or lost | | |

## Session G: iCloud storage full (optional)

| Check | Observed | Met |
| --- | --- | --- |
| Settings says storage is full and data stays on this iPhone | | |
| Everything works | | |
| After freeing space: synced within a minute | | |

## Session H: switching iCloud accounts (`SYNC-01`, `OFF-03`, `REL-02`)

| Check | Observed | Met |
| --- | --- | --- |
| Under account B: none of account A's data shown | | |
| Under account B: none of account A's records in B's iCloud | | |
| Walk under account B reaches B's iCloud only | | |
| Back to account A: A's data and offline changes are back, B's Walk hidden | | |
| Back to account A: the offline Walk and Lookalike reach Phone A | | |
| Fresh phone: Walk from before the first sign-in goes up | | |

## The M2 demo

| Step | Observed |
| --- | --- |
| Walk on A appears in B's Journal grid | |
| Same Lookalike edited offline on both, reconnected: both agree | |
| Reinstall on A: everything comes back | |

## Conclusion

Confirmed / Changes needed before M3: ____

Notes, including whether Settings can tell "signed out" from "turned off for Touch Grass":
