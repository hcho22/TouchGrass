# M1 field protocol: motion, battery, and camera

This protocol carries out PRD task M1-T8 and the on-device checks of M1-T1, M1-T3, M1-T5, and M1-T6 that the simulator cannot cover.
Record every result in a copy of [m1-field-report-template.md](m1-field-report-template.md), saved as `docs/field/m1-field-report.md`.
Terms follow [GLOSSARY.md](../../GLOSSARY.md).

## 1. Equipment

- **Phone O (oldest):** the oldest iPhone that runs iOS 26, the minimum supported version (`PLAT-02`), such as an iPhone 11 or an iPhone SE (2nd generation), on the oldest iOS 26 release you can install.
- **Phone C (current):** a current iPhone on the latest iOS release (iOS 27 at the time of writing).
- A stopwatch that is not either test phone, such as a watch or a third phone, with lap or pause.
- A Mac with Xcode 26.5 or later and a USB cable or the phones paired for wireless debugging.
- A trouser or jacket pocket that holds the phone the same way for every Walk.

## 2. Install the build

1. Copy `Config/Signing.local.xcconfig.example` to `Config/Signing.local.xcconfig` and set your `DEVELOPMENT_TEAM` (and `TG_BUNDLE_ID_PREFIX` if `app.touchgrass` is not available to your team).
2. Open `TouchGrass.xcodeproj`, choose the `TouchGrass` scheme and the phone, and run it once from Xcode with the **Debug** configuration.
   The Debug build has the Field log (the clipboard button at the top right of Home), which shows walking time to the second, battery levels, the motion authorization state, and an export of each Walk's motion records.
3. Stop the run in Xcode and from then on open Touch Grass from the Home Screen, so the debugger never keeps the app alive in the background.
4. Record the phone model, iOS version, battery health (Settings > Battery > Battery Health), and the commit hash of the build in the report.
5. Check `PLAT-01`/`PLAT-02`: the app installs and opens on both phones; Phone O covers the minimum iOS version and Phone C the latest.

Before each session, turn off Low Power Mode, close other apps, and leave Bluetooth and Wi-Fi as you normally use them.
Keep both phones' settings the same for the whole protocol.

## 3. First run and permissions (M1-T5, M1-T6)

Do this once on each phone, before any other session, on a fresh install.

1. Tap Start.
   Expect the in-app explanation "Touch Grass counts real walking", then, after Continue, the iOS motion prompt (`PERM-01`).
2. Choose **Don't Allow**.
   Tap Start again: expect "Motion access is off", with Open Settings opening Touch Grass's page in the Settings app, and no Walk starting (`PERM-02`, `HON-02`).
3. In Settings, turn Motion & Fitness on for Touch Grass, return, and tap Start: a Walk starts.
   Finish it with "Finish anyway".
4. **OQ-08:** in Settings > Privacy & Security > Motion & Fitness, turn **Fitness Tracking** off.
   Open Touch Grass, open the Field log, and record the "Motion authorization (OQ-08)" value.
   Tap Start and record what happens (expected: the motion screen, no Walk).
   Turn Fitness Tracking back on and confirm the value returns to `authorized`.
5. Also record the Field log value with Touch Grass's own Motion & Fitness switch off, for comparison.
6. Start a Walk and tap the camera button.
   Expect the in-app camera explanation, then the iOS camera prompt (`PERM-03`, `PRIV-01`).
   Choose **Don't Allow**: expect "Camera access is off" with a working Open Settings link, and after Close the Walk screen still counting (`PERM-03`).
7. Allow the camera in Settings, return, and take a Sighting: the full-screen camera shows a shutter and a close button and nothing that opens the photo library (`SIGHT-01`, `SIGHT-02`, `SIGHT-04`).

## 4. Session A: walking-minute accuracy (`WALK-04`, `WALK-05`, `WALK-14`)

At least 6 Walks across the two phones, at least 3 on each, each 12 to 30 minutes of walking.

For each Walk:

1. Open Touch Grass, tap Start, and start the stopwatch at the same moment.
2. Lock the phone and put it in the pocket.
3. Walk normally.
   Include at least one stop of about 1 minute (a crossing, or standing still on purpose) in every Walk.
   Pause the stopwatch whenever you stand still, and resume it the moment you walk again, so the stopwatch shows walking time only.
4. At the end, stop walking, take the phone out, unlock it, and note how long the Walk screen takes to show the rebuilt minutes (`WALK-15`, target 2 seconds).
5. Take a Sighting, then tap Finish (no confirmation should appear once both conditions are met).
6. Open the Field log and record the Walk's walking time in seconds next to the stopwatch time.
7. Use Export motion records on the Walk and keep the JSON file with the report (it is in the engine's fixture format).

Error = (app walking seconds - stopwatch seconds) / stopwatch seconds.
The criterion is met when every Walk is within 10%.

## 5. Session B: phone at rest (`WALK-04`)

On each phone:

1. Tap Start, lock the phone, and leave it face up on a desk, untouched, for 15 minutes.
2. Unlock and record what the app shows.

Expected: the Walk ended itself about 5 minutes after Start (`WALK-06`), with 0 walking minutes; the Field log shows 0 seconds of walking.
Any walking time credited is a failure of `WALK-04`.

## 6. Session C: automatic end (`WALK-06`)

On each phone, two Walks:

1. **3-minute stop:** Start, lock, pocket, walk 3 minutes, stand still 3 minutes, walk 3 more minutes, unlock.
   Expected: the Walk is still in progress, with about 6 walking minutes.
   Finish it.
2. **6-minute stop:** Start, lock, pocket, walk 3 minutes, note the clock time you stop, stand still 6 minutes, then unlock.
   Expected: the finish screen says the Walk ended itself, at a time close to when you stopped walking (`OQ-03`), as an Unfinished Walk with about 3 walking minutes.

## 7. Session D: battery (`BATT-02`, `BATT-01`)

On Phone O (required) and Phone C (optional):

1. Charge to between 60% and 90%, unplug, and wait 5 minutes.
2. Record the battery percentage in Settings > Battery.
3. Start a Walk, lock the phone, pocket it, and walk for 30 minutes without unlocking.
4. Unlock, record the battery percentage, and finish the Walk.
   The Field log also shows the battery level the app read at Start and at the end.
5. The next day, check Settings > Battery > the activity list for Touch Grass's share and its "Background" time for that period.
6. For a baseline, walk another 30 minutes with the phone locked in the same pocket and no Walk in progress, and record the drop.

`BATT-02` is met when the drop with a Walk is at most 2%.
iOS shows whole percentages, so a single reading can be off by 1%; if the result is exactly at the limit, repeat once.
If it is over, the report flags the gap for a decision rather than passing it.

## 8. Session E: survival and foreground updates (`WALK-14`, `WALK-15`, `WALK-16`, `WALK-09`, `REL-02`)

On Phone C:

1. **Force-quit:** Start, walk 4 minutes with the app open, swipe Touch Grass away in the app switcher, keep walking 4 minutes, open Touch Grass.
   Expected: the Walk screen shows about 8 walking minutes, within 2 seconds.
2. **Restart:** Start, walk 3 minutes, restart the phone, unlock it, walk 3 more minutes, open Touch Grass.
   Expected: about 6 walking minutes.
3. **Completed then force-quit:** Start, take a Sighting, walk 11 minutes, force-quit, stand still 6 minutes, open Touch Grass.
   Expected: the finish screen shows a Completed Walk that ended itself.
4. **Live updates:** Start and walk with the screen on and Touch Grass open for 3 minutes.
   Expected: the "Walking - minutes are counting" line appears within a few seconds of walking, the minute count goes up each minute, and "Stopped" appears within a few seconds of standing still.
5. **Ended Walk survives:** after any finished Walk, restart the phone and open the Field log; the Walk is still listed with the same outcome.

## 9. Session F: camera (`SIGHT-03`, `SIGHT-05`, `SIGHT-06`, `BATT-03`)

On each phone:

1. During a Walk, open the camera and take a Sighting; the card shows it immediately as saved.
2. Close the camera and watch the green camera indicator at the top of the screen: it must turn off within 1 second (`BATT-03`).
3. On one phone, take 50 Sightings in one Walk (shutter, then Done, 50 times) and confirm the Walk screen says "50 Sightings" (`SIGHT-06`).
4. Note any lag, failed capture, or wrong orientation.

Location metadata (`PRIV-04`) is covered by unit tests and needs no field step: the app never reads location and strips GPS from every stored photo.

## 10. The M1 demo

On Phone C, once, as the milestone's demo: install the build, start a Walk, lock the phone, walk for 12 minutes with a 1-minute stop, unlock, take a Sighting, finish, and see a Completed Walk with walking minutes; then start another Walk, stand still for 6 minutes, and see it end itself as an Unfinished Walk.

## 11. Conclusion

The report ends with one of:

- **Confirmed:** every criterion met; M2 can start on this approach.
- **Changes needed before M2:** each failed or borderline criterion, what was observed, and the proposed change (for example raising the engine's minimum confidence, changing the idle threshold, or adding a step-count cross-check, see ADR 0004).

Also record whether you missed a live lock-screen display of the Walk, which `OQ-06` asks this report to answer.
