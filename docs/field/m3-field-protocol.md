# M3 field protocol: the Journal and Walked days

This protocol carries out the M3 demo on a real iPhone and the checks of M3-T1 to M3-T7 that the simulator cannot cover: real days and midnights, a real time-zone change, the real Photos library and its permission prompt, and a second phone on the same iCloud.
The unit tests pin every Walked-day rule with an injected clock, and the UI tests drive the same screens with a debug clock and a stand-in Photos library; this protocol confirms the shipped behaviour on the phone's own clock, Photos, and iCloud.
Record every result in a copy of [m3-field-report-template.md](m3-field-report-template.md), saved as `docs/field/m3-field-report.md`.
Terms follow [GLOSSARY.md](../../GLOSSARY.md), and screen names follow [FEATURE_MAP.md](../../FEATURE_MAP.md).

## 1. Equipment

- **Phone A:** an iPhone on iOS 26 or later, used every day for at least four consecutive days.
- **Phone B (section 7 only):** a second iPhone signed in to the same Apple Account, as in the M2 protocol.
- A Mac with Xcode 26.5 or later.
- For section 4: a Mac that can read a photo's metadata, such as Preview's Inspector or `mdls`, and AirDrop or Image Capture to copy a photo from Phone A.

## 2. Install the build

1. In `Config/Signing.local.xcconfig`, set `DEVELOPMENT_TEAM`, and for section 7 add `#include "iCloud.xcconfig"` (README, "Turning on iCloud sync").
2. Run the **Debug** configuration from Xcode on each phone once, then stop the run and from then on open Touch Grass from the Home Screen.
3. Record each phone's model, iOS version, the build commit, and the phone's time zone.
4. Keep Settings > General > Date & Time > Set Automatically on for every section except section 6.

## 3. Daily use over several days (`DAY-01`, `DAY-03`, `DAY-04`, `WALK-13`, `JRNL-01`, `JRNL-05`)

Over at least four consecutive dates:

1. **Day 1, two Completed Walks:** take a Completed Walk with 2 Sightings, give one a Lookalike on the Sighting saved card, then take a second Completed Walk with 1 Sighting.
   Before the first Walk, Home's Today status says "Today's Walk is still out there"; after it, "Today is a Walked day", and Start a Walk is still there (`WALK-13`).
2. **Day 2, an Unfinished Walk only:** start a Walk, take a Sighting, and Finish anyway before 10 walking minutes.
   Home still says "Today's Walk is still out there".
3. **Day 2 or 3, a Walk across midnight:** start a Walk at about 23:55, take a Sighting before midnight and another after it, and keep walking past 00:05 until the bar is met.
   After midnight, minimize the Walk: Home's Today status says "This Walk counts for" the earlier weekday (`DAY-03`).
   Finish, and Home says "Today's Walk is still out there": the new date still needs its own Walk.
4. **Day 4:** open the Journal.
   - The calendar opens on the current month, and the selected-date panel shows the most recent Walked day's Favourite Sighting large with its Lookalike (`JRNL-01`).
   - Day 1 shows the earliest Sighting of its first Completed Walk (`JRNL-06`), Day 2 shows only a small dot and "Not a Walked day" in the panel (`JRNL-05`), and the Walk across midnight's start date shows its Favourite Sighting while the date after it is not a Walked day unless it had its own Completed Walk (`DAY-03`).
   - The previous-month button greys out at the first month with a Walk, and next greys out at the current month (`JRNL-02`).
   - Tapping Day 1 opens its day view with two Walk sections in time order, the Favourite Sighting marked (`JRNL-03`).
   - Calendar and All Sightings switch views in one tap; the grid includes Day 2's Sighting (`JRNL-04`).

## 4. Lookalikes, Favourites, Photos, and deleting (`SIGHT-07`, `SIGHT-11`, `JRNL-06` to `JRNL-10`, `PERM-05`, `PRIV-04`)

1. **Lookalike on an old Sighting:** open a Sighting from Day 1, change its Lookalike, go back, and check the panel shows the new text (`SIGHT-07`).
2. **Change a Favourite:** in Day 1's day view, tap the outlined star on another Sighting, including one from an Unfinished Walk on a date that has one; the panel shows it (`JRNL-06`, `OQ-17`).
3. **Save to Photos, first time:** on a Sighting detail screen tap Save to Photos.
   The Save Sightings to Photos explanation appears, then the iOS prompt; record its exact wording and that it asks only to **add** photos (`PERM-05`, `PERM-06`).
   Allow it; "Saved to Photos" appears; the Photos app has the copy dated at the Sighting's capture time (`JRNL-09`).
   Tap Save to Photos again: a second copy appears.
4. **No location on the copy:** AirDrop the saved copy to the Mac and check its metadata has no GPS section (`PRIV-04`).
5. **Auto-save:** in Settings turn on Auto-save Sightings to Photos.
   Take a Walk with 2 Sightings: the Sighting saved card says "Also saved to Photos" for each, and Photos has them; Sightings taken before turning it on were not added (`JRNL-10`, `OQ-22`).
6. **Access taken away:** in the iOS Settings app, set Touch Grass's Photos access to None.
   Take a Sighting: the card says it was not saved and auto-save is off; Settings shows the switch off; Save to Photos on a detail screen shows Photos access is off with an Open Settings button that opens Touch Grass's page (`PERM-05`).
   Turning auto-save on again shows the same explanation and stays off.
7. **Delete the Favourite:** delete the Favourite Sighting of a Walked day: the next default takes its place (`JRNL-07`).
   Delete every Sighting of another Walked day: its calendar cell shows the leaf placeholder and the panel says it is still a Walked day (`SIGHT-11`).
   The copies already in Photos are still there (`SIGHT-12`).

## 5. A real time-zone change (`DAY-02`, `DAY-05`)

1. Take a Completed Walk, note its date, then in Settings > General > Date & Time turn off Set Automatically and pick a time zone at least 10 hours away, ideally one where it is already the next date.
2. Open Touch Grass: Home's Today status follows the new zone's date, and the Walk you just took stays on its original date in the Journal calendar and on its Sighting's detail screen (`DAY-02`, `DAY-05`).
3. Switch the zone back and turn Set Automatically on again.

## 6. Clock changes are not guarded (`DAY-09`)

1. With Set Automatically off, set the date one day ahead and take a Completed Walk: the Journal shows it on that date.
2. Set the clock back to the real date: the Walk stays on the date it was taken, and nothing in the app objects (`DAY-09`, `OQ-30`).
3. Delete that Walk's Sightings if you want them gone; the Walk itself stays, as designed.
   Turn Set Automatically back on.

## 7. Favourites on two phones (`SYNC-04`)

1. With both phones synced, pick a different Favourite Sighting for the same date on each phone, Phone B a minute after Phone A, with both online.
2. Bring each phone to the foreground: both show Phone B's pick (`SYNC-04`).
3. Turn on auto-save on Phone B only, take a Walk on Phone A, and check that Phone B's Photos library does not receive Phone A's Sightings (`JRNL-10`).

## 8. Verdict

State whether M3 is confirmed on a real iPhone, or list what must change before M4.
