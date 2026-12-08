# M5 field protocol: onboarding, reminders, Settings, and Honour Walks

This protocol carries out the M5 demo on a real iPhone and the checks of M5-T1 to M5-T7 that the simulator cannot cover: real notification permission, reminders that arrive on real dates at real times with the app closed, a time-zone change, notification taps, Fitness Tracking and Screen Time states, and Delete all data against real iCloud.
The unit tests pin the reminder plan (time zones, daylight saving, midnight, Walked days, every line family), Honour Walk eligibility and lifecycle, settings sync, and Delete all data on simulated iPhones, and the UI tests drive every new screen in the simulator; this protocol confirms the shipped behaviour on the phone's own clock, notifications, and iCloud.
Record every result in a copy of [m5-field-report-template.md](m5-field-report-template.md), saved as `docs/field/m5-field-report.md`.
Terms follow [GLOSSARY.md](../../GLOSSARY.md), and screen names follow [FEATURE_MAP.md](../../FEATURE_MAP.md).

## 1. Equipment

- **Phone A:** an iPhone on iOS 26 or later, used on at least 3 consecutive dates for section 4.
- **Phone B (sections 6 and 8):** a second iPhone signed in to the same Apple Account, as in the M2 protocol.
- A Mac with Xcode 26.5 or later.
- A test Apple Account with no Touch Grass data you want to keep: section 8 deletes it.

## 2. Install the build

1. In `Config/Signing.local.xcconfig`, set `DEVELOPMENT_TEAM`, and add `#include "iCloud.xcconfig"` (README, "Turning on iCloud sync").
2. Delete Touch Grass from each phone first, so the install is fresh.
3. Run the **Debug** configuration from Xcode on each phone once, then stop the run and from then on open Touch Grass from the Home Screen.
4. Record each phone's model, iOS version, the build commit, and its time zone.
5. Keep Settings > General > Date & Time > Set Automatically on, and Focus modes off.

## 3. Onboarding (M5-T1, `ONB-01` to `ONB-08`)

1. Open Touch Grass on phone A, which has never held Touch Grass data on this account.
   Expect Welcome to Touch Grass with the daily bar: one Walk, at least 10 minutes of walking, at least one Sighting (`ONB-01`).
   Record how long, if at all, "Looking for your Walks in iCloud" shows after Continue (at most 10 seconds, `ONB-06`).
2. Name your Plant: the field holds a suggested name.
   Clear it: Continue greys out.
   Type 25 characters: the field stops at 24.
   Name it something you will recognise in a notification, such as "Fern" (`ONB-02`, `PLANT-01`).
3. When should we nudge you?: the wheel shows 8:00 (`ONB-03`, `OQ-24`).
   Pick a time 5 minutes from now and tap Continue.
   Expect the iOS notification prompt (`PERM-04`); choose **Allow**.
4. You're all set says motion and camera come on the first Walk (`ONB-07`); no motion or camera prompt has appeared yet.
   Tap Let's go: Home shows the Plant as a seed with its name, and Start a Walk (`ONB-05`).
5. Onboarding asked for nothing else: no goal, account, sign-in, or payment appeared (`ONB-04`).
6. Open the Field log (debug builds), and under "Reminders (M5 field protocol)" record the permission and the first three scheduled reminders.
7. **Denial:** on phone B, before section 6, install fresh, onboard, and choose **Don't Allow** at the notification prompt.
   Expect onboarding to continue to You're all set with "Reminders are off for now", then Home (`PERM-04`).
   In Settings, Remind me to walk is off with an Open Settings row that opens Touch Grass's page in the Settings app.
   Allow notifications there, return, and turn Remind me to walk on.

## 4. The daily reminder (M5-T3, M5-T4)

Use phone A over at least 3 dates.

1. **Arrives at the picked time with the app closed (`REM-01`, `REM-07`):** swipe Touch Grass away in the app switcher and turn on Airplane Mode.
   At the time picked in section 3, record whether the reminder arrived, its time to the minute, its title and line, and that it uses the Plant's name.
   Turn Airplane Mode off afterwards.
2. **Tapping it (`REM-06`):** tap the reminder.
   Expect Touch Grass to open on Home with Start a Walk ready, even if it was last left on another screen (open Settings before step 1 to check).
3. **Withheld on a Walked day (`REM-03`):** in Settings, set the time to 30 minutes from now.
   Take a Completed Walk before that time.
   Record that no reminder arrives at that time.
4. **Rotation (`REM-04`):** across 3 dates without a Walked day before the reminder time, record each line; consecutive dates must differ, and no line may shame or guilt-trip (`VOICE-02`).
5. **A missed date (`REM-05`, `PLANT-06`):** after a missed date while holding no Streak Freeze, the next reminder uses a Wilting line.
   If the Walker holds a Streak Freeze (use a seeded history from the M4 protocol: `-TGSeedProgress "w7 m1"` with the reminder time set a few minutes ahead), the reminder names the missed date and says to spend a Streak Freeze before midnight tonight.
6. **Time-zone change (`REM-08`):** in Settings > General > Date & Time, turn off Set Automatically and pick a time zone at least 3 hours away.
   Open Touch Grass once, then close it.
   Record that the next reminder arrives at the picked time on the new local clock, not the old one.
   Restore Set Automatically.
7. **The in-Walk nudge (`REM-09`):** start a Walk, lock the phone, and walk without taking a Sighting.
   Record that one "No Sighting yet" notification arrives about 11 minutes after the start.
   Tap it: Touch Grass opens on the Walk in progress screen.
   Start another Walk and take a Sighting within 11 minutes: no nudge arrives.
8. **Known limit:** a Walk that becomes a Completed Walk while the phone is locked cannot withdraw a reminder that falls inside that Walk, since the app does not run in the background (`BATT-01`); record whether that happened.

## 5. Settings (M5-T5, `SET-01` to `SET-04`)

1. Settings shows, in order: Remind me to walk, Name, Auto-save Sightings to Photos, I don't walk on foot, Permissions, iCloud sync status, Privacy and about, and Delete all data at the bottom (`SET-01`, section 7.11).
2. Permissions: each of Motion & Fitness, Camera, Notifications, and Adding to Photos shows its state; turn one off in the Settings app, return, and check it says "Off: turn it on in Settings" with an Open Settings button that opens Touch Grass's page (`SET-02`).
3. Rename the Plant to a new name: Home and the Plant screen show it, and the next reminders use it (`PLANT-01`).
4. Turn Remind me to walk off: no reminder arrives at its time the next date (`REM-02`).
   Turn it back on.

## 6. Settings that sync (`SET-06`, `OQ-37`)

With phones A and B onboarded on the same Apple Account:

1. On phone A, change the reminder time, rename the Plant, and turn I don't walk on foot on.
2. Open Touch Grass on phone B and wait for "Synced with iCloud".
   Record that B shows the new time, the new name, and the declaration on (`SET-06`).
3. Turn Auto-save Sightings to Photos on on phone A only: phone B's stays off.
4. Put both phones in Airplane Mode, change the reminder time on A, then a minute later a different time on B, reconnect both, and record that both settle on B's time (`SYNC-04`).
5. Turn I don't walk on foot off again on one phone.

## 7. Honour Walks (M5-T6, M5-T7, `HON-01` to `HON-08`)

1. **The declaration (`SET-03`, `HON-07`):** on phone A, turn I don't walk on foot on.
   Read its explanation and record that it is plain and says Walks then count elapsed time.
   Tap Start a Walk: the Walk starts at once, the ring says "of 10 minutes", and the status says "Honour Walk: minutes are counting" (`HON-08`).
2. **Completing it (`HON-03`):** sit still with the phone on a desk for 10 minutes and take a Sighting; the Walk shows Today's bar is met.
   Lock the phone for a minute, return, and Finish: a Completed Walk with a Minutes tile and Growth +1 if the date was not yet a Walked day (`HON-05`).
3. **The mark (`HON-06`):** in the Journal calendar, the date carries the Honour mark in its corner and the panel shows "Honour Walk"; the Sighting's detail screen shows the Honour Walk badge.
   Record whether any copy suggests the Walk counts for less.
4. **Ends itself after 2 hours (`HON-04`):** start an Honour Walk, take a Sighting, close the app, and open it more than 2 hours later.
   Expect the finish screen with a line that the Walk ended itself 2 hours after it started.
5. **Turning it off applies from the next Walk (`HON-07`):** turn the declaration off; the Journal still marks the earlier Honour Walks, and the next Start is a motion Walk.
6. **Denial is not eligibility (`HON-02`, `PERM-02`):** with the declaration off, turn Touch Grass's Motion & Fitness off in the Settings app and tap Start: expect Motion access is off with Open Settings, and no Walk.
7. **Fitness Tracking off (`OQ-08`):** turn Settings > Privacy & Security > Motion & Fitness > Fitness Tracking off.
   Record the Field log's "Motion authorization (OQ-08)" value, and that Start shows Motion access is off and starts no Walk.
   Touch Grass handles iOS's restricted state as a denial because this is the state the field reports for Fitness Tracking off; confirm it.
8. **Screen Time (`OQ-08`):** if a phone with Screen Time > Content & Privacy Restrictions is available, set Motion & Fitness to Don't Allow Changes with access off, and record the Field log value and what Start does.
   Note any case where a Walker who cannot change the setting themselves is left without a way to walk, for a product decision.

## 8. Delete all data (`SET-05`, `OQ-28`, ADR 0007)

Use the test Apple Account, with phones A and B both synced.

1. On phone A, open Settings > Delete all data.
   The confirmation asks for the Plant's name: type a wrong name, then the right name with different capital letters, and check Delete everything stays greyed out each time; then type the name exactly.
2. Tap Delete everything.
   Expect Onboarding's welcome on phone A at once.
   In Photos, copies saved earlier are still there.
3. Open phone B and wait for it to sync: its Walks, Sightings, and Plant are gone.
4. In iOS Settings > [your name] > iCloud > Manage Account Storage, record Touch Grass's storage before and after (it may take a while to update).
5. Delete and reinstall Touch Grass on phone A: onboarding finds nothing to restore and asks to name a new Plant.
6. **Offline:** repeat with phone A in Airplane Mode: Delete everything works at once, and after reconnecting, phone B loses the data on its next sync.

## 9. Largest text and appearance

On phone A, set the largest accessibility text size and Dark appearance, and step through every onboarding screen (delete and reinstall), Settings, Delete everything?, and an Honour Walk.
Record anything hidden, truncated, or overlapping (`A11Y-02`), and any text that is hard to read (`A11Y-03`).

## 10. Verdict

State whether M5 is confirmed or list what must change before M6, including the OQ-08 finding of section 7.
