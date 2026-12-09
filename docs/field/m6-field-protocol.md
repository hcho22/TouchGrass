# M6 field protocol: the release candidate on a real iPhone

This protocol carries out the M6 demo and the M6 checks that need a real iPhone: battery use and cold launch time on the oldest supported iPhone (M6-T4), the camera turning off (`BATT-03`), VoiceOver and the largest text size on real hardware (M6-T1), and the TestFlight build itself (M6-T7).
The unit tests, the edge-case UI tests (M6-T6), the accessibility audit UI test (M6-T1), and the build checks in CI cover everything a simulator can; this protocol confirms what only the phone can show.
Record every result in a copy of [m6-field-report-template.md](m6-field-report-template.md), saved as `docs/field/m6-field-report.md`.
Terms follow [GLOSSARY.md](../../GLOSSARY.md), and screen names follow [FEATURE_MAP.md](../../FEATURE_MAP.md).

## 1. Equipment

- **Phone O (oldest):** the oldest iPhone that runs iOS 26, the minimum supported version (`PLAT-02`): an iPhone 11, 11 Pro, 11 Pro Max, or iPhone SE (2nd generation), on the oldest iOS 26 release you can install.
  Battery health (Settings > Battery > Battery Health) at 85% or more, so an aged battery does not decide the result.
- **Phone C (current):** a current iPhone on the latest iOS release, for the M6 demo and VoiceOver.
- A Mac with Xcode 26.5 or later, with Instruments.
- A test Apple Account with TestFlight access to the build (section 7).

## 2. Builds

Battery and launch time are measured on an optimised build, never a Debug build, whose extra tools and unoptimised code would make both worse than what Walkers get.

1. **For sections 3 to 5,** install the Beta build from Xcode: in `Config/Signing.local.xcconfig` set `DEVELOPMENT_TEAM` (and include `iCloud.xcconfig` as the README says), pick the **TouchGrass Beta** scheme, pick Phone O, and choose Product > Run.
   Stop the run in Xcode, then open Touch Grass from the Home Screen for every measurement.
   Once a TestFlight build exists (section 7), the TestFlight install is better still: it is the exact binary Walkers get.
2. Record each phone's model, iOS version, battery health, the build's version and build number (Settings > Privacy and about > Version), and the commit.
3. Onboard once, and take one Completed Walk, so Home has a Plant and the store has data.
4. Keep Low Power Mode off, Wi-Fi and Bluetooth as you normally have them, and Background App Refresh at its default.

## 3. Battery: a 30-minute locked Walk (`BATT-02`, `BATT-01`, M6-T4)

On Phone O:

1. Charge to between 60% and 90%, unplug, and leave the phone locked for 10 minutes so the reading settles.
2. Record the battery percentage (Settings > Battery, with Battery Percentage on in the status bar).
3. Open Touch Grass, tap Start a Walk, lock the phone at once, and pocket it.
4. Walk for 30 minutes without unlocking.
   Do not open the camera: `BATT-02` excludes camera use.
5. Unlock, record the battery percentage, open Touch Grass, and record the walking minutes; then take a Sighting and finish the Walk.
6. **Baseline:** on another 30-minute walk in the same pocket with no Walk in progress and Touch Grass closed, record the drop the same way.
7. The next day, open Settings > Battery and record Touch Grass's share of battery and its screen-on and background time for the Walk's hour.
   Background time should be close to 0: the app runs nothing in the background (`BATT-01`).

`BATT-02` is met when the drop during the Walk is at most 2%.
Report both drops: the difference from the baseline is the part Touch Grass is responsible for.
iOS shows whole percentages, so a single reading can be off by 1%; if the drop is exactly 2% or 3%, repeat the Walk once and report both runs.
If the drop is over 2% on both runs, the report flags the gap for a decision instead of passing it, with the Settings > Battery figures from step 7.

## 4. Cold launch to Home (`REL-01`, M6-T4)

`REL-01` asks for an interactive Home within 2 seconds of a cold launch on Phone O.
Measure it two ways; the first is the reference.

### 4.1 Instruments, App Launch

1. Connect Phone O to the Mac and unlock it.
2. In Xcode, pick the **TouchGrass Beta** scheme and Phone O, and choose Product > Profile; Instruments opens with the Beta build.
3. Pick the **App Launch** template and record.
   Instruments launches the app cold; stop recording once Home is on screen.
4. Repeat 5 times, force-quitting Touch Grass in between and waiting 10 seconds after each force-quit.
5. For each run, record the time from the process start to the end of "Initial Frame Rendering" in the App Life Cycle track, which is when Home is first on screen and can take a tap.
6. Report all 5 and their median.

### 4.2 The launch test

`TouchGrassUITests/LaunchPerformanceUITests` measures the same thing with `XCTApplicationLaunchMetric`, launching an onboarded Debug build with a seeded history 5 times.
Debug code is slower than the Beta build, so this gives an upper bound.
Run it on Phone O (it needs `DEVELOPMENT_TEAM` set):

```sh
TEST_RUNNER_TG_MEASURE_LAUNCH=1 xcodebuild -project TouchGrass.xcodeproj -scheme TouchGrass \
  -destination 'platform=iOS,name=<Phone O name>' -only-testing:TouchGrassUITests/LaunchPerformanceUITests test
```

Record the average and the standard deviation it prints for "Duration (AppLaunch)".

`REL-01` is met when the Instruments median is under 2 seconds.
If it is not, the report flags the gap with the Instruments trace attached, for a decision.

### 4.3 What the simulator showed

Before this protocol, the launch test ran in an iPhone 17 Pro simulator on a Mac on 2026-12-08, with the same seeded store: the Beta build averaged 3.41 seconds to a responsive Home over 5 launches (3.25 to 3.63), and the Debug build 6.6 seconds.
A sample of the Beta app's main thread right after launch found it idle in all but a handful of samples, with the app's own start-up work (Home's today card, store reads, scheduling reminders) taking a few milliseconds, so most of that time is the simulator starting the process rather than Touch Grass's code.
A simulator's launch time does not predict a phone's in either direction, which is why this section's measurement on Phone O decides `REL-01`; the simulator figure is reason enough to run it before the first external build.

## 5. The camera turns off when its screen closes (`BATT-03`, M6-T4)

On Phone O and Phone C:

1. During a Walk, tap Take a Sighting; the green camera indicator appears at the top of the screen.
2. Take a Sighting, tap Done, then Close camera.
3. Watch the green indicator: it must turn off within 1 second of the camera screen closing.
4. Open the camera again and, instead of closing it, swipe up to go to the Home Screen: the indicator must turn off at once.
5. Open the camera and lock the phone; unlock: Touch Grass shows the camera again with the indicator, and closing it turns the indicator off.

## 6. VoiceOver and the largest text on a real iPhone (M6-T1, `A11Y-01`, `A11Y-02`, `A11Y-06`, `A11Y-07`)

The accessibility audit UI test covers every screen in the simulator ([the audit](../accessibility/m6-accessibility-audit.md)).
On Phone C, confirm the parts that need real hardware:

1. Settings > Accessibility > Display & Text Size > Larger Text: turn on Larger Accessibility Sizes and drag to the largest.
   Turn on VoiceOver (Settings > Accessibility > VoiceOver).
2. Delete Touch Grass, install the TestFlight build (section 7), and complete onboarding with VoiceOver only: every control speaks its name, and nothing on any onboarding screen is cut off.
3. Start a Walk with VoiceOver.
   The progress ring speaks its minutes, for example "3 of 10 walking minutes".
4. Take a Sighting with VoiceOver: double-tap Take a Sighting, then double-tap the shutter.
   VoiceOver must announce "Sighting saved" as the card appears (`A11Y-06`).
   Type a Lookalike in the field, double-tap Done, and close the camera.
5. Finish the Walk when the bar is met; the finish screen's lines are read in order.
6. Open the Journal: each Sighting speaks its Lookalike, or its capture time when it has none (`A11Y-01`).
7. **Haptics (`A11Y-07`):** with VoiceOver off and the sound muted, note each vibration and what changed on screen at the same moment.
   Every one must come with a visible change; the table in [the audit](../accessibility/m6-accessibility-audit.md) lists the ones expected.
8. **Reduce Motion (`A11Y-04`):** turn on Settings > Accessibility > Motion > Reduce Motion, complete a Walk, and watch the finish screen: the celebration and the Plant appear without movement.
   Turn Reduce Motion off again.
9. Open Settings > TestFlight beta > Beta measures: every count is readable at this size, and VoiceOver reads each measure's title, explanation, and value as one item.

## 7. The TestFlight build (M6-T7)

Follow [the release checklist](m6-release-checklist.md) to upload the build and invite testers; then, on Phone C:

1. Install Touch Grass from TestFlight.
2. Record the version and build number shown in TestFlight and in Settings > Privacy and about > Version.
3. Carry out the M6 demo: with VoiceOver on and the largest text size (section 6), complete onboarding and a Walk, then open Settings > TestFlight beta > Beta measures.
4. Tap Share these counts, pick Mail or Notes, and record the summary text: counts only, with no Sightings, no Lookalikes, and no dates (`OQ-31`, `PRIV-02`).
5. Confirm the build offers no purchase anywhere (`PLAT-06`), and that the App Store page draft says "Data Not Collected" (`PRIV-03`).

## 8. Conclusion

The report states, for each of `BATT-02`, `REL-01`, `BATT-03`, `A11Y-04`, `A11Y-06`, `A11Y-07`, and the M6 demo, whether it is met, and lists anything that must change before the App Store release.
