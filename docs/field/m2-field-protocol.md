# M2 field protocol: two-device sync

This protocol carries out PRD task M2-T8 and the real-iCloud checks of M2-T2, M2-T3, M2-T5, and M2-T7 that the simulator cannot cover.
The simulator tests sync against a fake iCloud that follows CloudKit's rules; this protocol confirms the same behaviour against the real private database and the real `CKSyncEngine` (ADR 0005).
Record every result in a copy of [m2-field-report-template.md](m2-field-report-template.md), saved as `docs/field/m2-field-report.md`.
Terms follow [GLOSSARY.md](../../GLOSSARY.md).

## 1. Equipment

- **Phone A** and **Phone B:** two iPhones on iOS 26 or later, signed in to the **same** Apple Account with iCloud on.
  Phone A can be the M1 field phone with M1 Walks on it, which also checks that M1 data migrates and uploads.
- A Mac with Xcode 26.5 or later, and the iCloud container set up once as the README's "Turning on iCloud sync" describes.
- Wi-Fi you can turn off, or Airplane Mode with Wi-Fi off.
- Optional for section 9: an Apple Account with a full iCloud storage, or a spare one you can fill.
- For section 10: a second Apple Account that you can sign Phone B in to, ideally one that has never used Touch Grass.

## 2. Install the build

1. In `Config/Signing.local.xcconfig`, set `DEVELOPMENT_TEAM` and add `#include "iCloud.xcconfig"` (README, "Turning on iCloud sync").
2. Run the **Debug** configuration from Xcode on each phone once, then stop the run and from then on open Touch Grass from the Home Screen.
3. On each phone, open the Field log (the clipboard button on Home) and check the iCloud section: "Sync transport" is `CloudKitTransport`, "Container" is your container, and "iCloud account" is `available`.
4. Record both phones' models, iOS versions, and the build commit.

Debug builds use CloudKit's development environment, and the CloudKit Console (icloud.developer.apple.com, your container, Development) shows the records in the `TouchGrass` zone of the private database.
Use it to confirm what reached iCloud whenever a step asks.

Allow up to a minute for a change to travel: Phone A sends a few seconds after the change, and Phone B fetches when it comes to the foreground and once a minute while open.
If Phone B is already open, switching to another app and back fetches at once.

## 3. Session A: a Walk reaches the other phone (`SYNC-01`, `SYNC-02`, `SYNC-09`, `DATA-01`, `PRIV-02`)

1. **Walk in progress stays put:** on Phone A, start a Walk and take 2 Sightings.
   Bring Phone B to the foreground and open its Journal: nothing from the Walk appears (`SYNC-02`).
   In the CloudKit Console, the Walk and its Sightings are not there yet.
2. **Ended Walk arrives:** walk until the bar is met, Finish, and wait a minute.
   On Phone B, open the Journal: both Sightings appear, newest first, then their photos (`SYNC-01`, `SYNC-08`).
   Open one and check its capture time matches Phone A.
3. **Two Walks, one date:** on each phone, take a Completed Walk on the same date.
   On both phones, the Journal grid shows all four or more Sightings from both Walks, and the Field log on each lists both Walks with the same outcome (`SYNC-09`).
4. **Private database only:** in the CloudKit Console, the records are in the private database's `TouchGrass` zone; the public database has no Touch Grass records and there are no shared zones (`DATA-01`, `PRIV-02`).
   Record the record types you see: `Walk`, `Sighting`, `SightingPhoto`.

## 4. Session B: offline Walks on both phones (`OFF-01`, `OFF-02`)

1. Put both phones in Airplane Mode with Wi-Fi off.
2. On each phone, take a Completed Walk with a Sighting, give the Sighting a Lookalike in the Journal, and open Settings: the iCloud status says "Waiting for a connection" (`OFF-01`).
   Everything else, Walks, the camera, the Journal, Lookalikes, works as usual, and no notice about sync stopping appears on Home.
3. Turn Airplane Mode off on Phone A only, open Touch Grass, and wait a minute: Settings says "Synced with iCloud".
4. Turn Airplane Mode off on Phone B, open Touch Grass: Phone A's offline Walk and Lookalike arrive on Phone B, and Phone B's go up.
5. Bring Phone A to the foreground: Phone B's offline Walk and Lookalike arrive.
   No step asked for any action beyond reconnecting (`OFF-02`).

## 5. Session C: conflicting Lookalike edits (`SYNC-03`)

Use a Sighting that both phones already show.

1. Put both phones in Airplane Mode.
2. On Phone A, set the Sighting's Lookalike to "sleepy dragon".
3. Wait at least 10 seconds, then on Phone B set the same Sighting's Lookalike to "grumpy penguin" (the more recent edit).
4. Reconnect Phone A first, open Touch Grass, and wait a minute; then reconnect Phone B, open Touch Grass, and wait a minute; then bring Phone A to the foreground again.
5. Expected: both phones show "grumpy penguin", and no prompt asked which one to keep.
6. Repeat with the order reversed: edit on Phone B first ("tiny cloud"), then Phone A ("giant cloud"), and reconnect Phone A first.
   Expected: both show "giant cloud".

## 6. Session D: deletion during an edit (`SYNC-03`, `SIGHT-12`)

Use another Sighting that both phones show.

1. Put both phones in Airplane Mode.
2. On Phone A, open the Sighting and delete it.
3. On Phone B, open the same Sighting and change its Lookalike.
4. Reconnect Phone B first and wait a minute, then reconnect Phone A and wait a minute, then bring Phone B to the foreground again.
5. Expected: the Sighting is gone from both phones' Journals, its photo is gone, and the CloudKit Console has neither its `Sighting` nor its `SightingPhoto` record.
   The Walk it belonged to keeps its outcome (Field log).
6. Repeat with the deleting phone reconnecting first.
7. **Online deletion:** with both phones online and Phone B showing a Sighting's detail screen, delete that Sighting on Phone A; bring Phone B to the foreground: its detail screen closes and the Sighting is gone (`SIGHT-12`).

## 7. Session E: reinstall and new phone (`SYNC-08`, `ONB-06`, `DATA-04`)

1. On Phone A, note the Field log's count of Walks and "Sightings on this iPhone", and three Lookalikes.
2. Delete Touch Grass from Phone A, then install the same build again from Xcode and open it from the Home Screen with a stopwatch running.
3. Expected: "Looking for your Walks in iCloud" shows, then "Welcome back!" with the counts climbing; record the time from opening to "Welcome back!" (`ONB-06`, at most 10 seconds).
4. Tap "Let's go" and open the Journal: Sightings appear with download placeholders, then their photos (`SYNC-08`).
   When it settles, the Field log's counts and the three Lookalikes match step 1.
5. **No iCloud data:** sign a phone in to an Apple Account that has never used Touch Grass (or use a fresh test account), install, and open: the check ends quickly and Home opens with no "Welcome back!".
6. **M1 data:** if Phone A had M1 Walks before installing this build, confirm in the CloudKit Console that they were uploaded, and that they came back in step 4 (`DATA-04`).

## 8. Session F: iCloud signed out and turned off (`OFF-03`, `SET-04`)

On Phone B:

1. **Turned off for the app:** in Settings > [your name] > iCloud, turn iCloud off for Touch Grass (under "Saved to iCloud" > See All, or Apps Using iCloud).
   Open Touch Grass and record the Field log's "iCloud account" value and the Settings status title.
   Expected: Home shows the one-time "iCloud sync is off" notice, and Settings says the data stays on this iPhone only.
   Tap "Got it".
2. Take a Completed Walk and edit a Lookalike: everything works (`OFF-03`).
3. Turn iCloud back on for Touch Grass, open the app, and wait a minute: the Walk reaches Phone A, and the notice does not come back.
4. **Signed out:** sign out of iCloud on Phone B (keep a copy of the data on the iPhone when asked), open Touch Grass, record the Field log's "iCloud account" value and the Settings status, and check every feature still works and the Journal is intact.
   Expected: no notice on Home this time (it is one-time only), and Settings says the data stays on this iPhone only.
5. Sign back in to the same account and open Touch Grass: data made while signed out goes up, and nothing is duplicated or lost.

## 9. Session G: iCloud storage full (`OFF-03`, `SET-04`) (optional)

With an account whose iCloud storage is full:

1. Take a Completed Walk with a Sighting.
2. Expected: Settings says "Your iCloud storage is full" and that the data stays on this iPhone only; everything works.
3. Free up space and open Touch Grass: within a minute the status is "Synced with iCloud" and the Walk is in the CloudKit Console.

If no full account is available, write "not done" with the reason; the simulator tests cover the app's handling.

## 10. Session H: switching iCloud accounts (`SYNC-01`, `OFF-03`, `REL-02`)

Every record on a phone belongs to one iCloud account.
The first account a phone signs in to claims the data recorded before it, and only that account's data is shown and synced.
When the phone switches to another account, the previous account's data stays on the phone, hidden and never uploaded, and comes back with its unsent changes when that account signs in again.
Nothing is deleted.

On Phone B, signed in to the shared account (account A) with its Walks on it:

1. Put Phone B in Airplane Mode, change a Lookalike, and take a Completed Walk with a Sighting, so account A has unsent changes.
   Turn Airplane Mode off without opening Touch Grass.
2. Sign Phone B out of iCloud, keeping a copy of the data on the iPhone when asked, and sign in to the second account (account B).
3. Open Touch Grass and wait a minute.
   Expected: the Journal and Field log show none of account A's Walks or Sightings, and anything account B already has in iCloud appears.
   In the CloudKit Console, signed in as account B, the private database has none of account A's records.
4. Take a Completed Walk on Phone B under account B: it reaches account B's iCloud only.
5. Sign Phone B out, sign back in to account A, open Touch Grass, and wait a minute.
   Expected: account A's Walks, Sightings, and the Lookalike from step 1 are back, account B's Walk from step 4 is not shown, and Phone A receives the Walk and the Lookalike from step 1.
   Account A's Field log counts match those before step 1, plus the offline Walk.
6. Fresh phone: on a phone that has never signed in to iCloud, take a Walk, then sign in to account A and open Touch Grass.
   Expected: the Walk goes up to account A and reaches Phone A.

## 11. The M2 demo

Once, as the milestone's demo: walk with Phone A and see the Walk and its Sightings appear in the Journal grid on Phone B; put both in Airplane Mode, edit the same Lookalike on each, reconnect, and see both phones agree; delete and reinstall the app on Phone A and see everything come back.

## 12. Conclusion

The report ends with one of:

- **Confirmed:** every criterion met; M3 can start on this approach.
- **Changes needed before M3:** each failed or borderline criterion, what was observed, and the proposed change.

Also record the "iCloud account" values seen in Session F, which decide whether Settings can tell "signed out" from "turned off for Touch Grass" (ADR 0005).
