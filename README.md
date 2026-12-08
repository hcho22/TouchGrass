# Touch Grass

An iPhone app that gets people who sit all day to take one real Walk of at least 10 minutes every day, proven with a Sighting taken along the way.
The product is defined in [docs/prd/v1.md](docs/prd/v1.md), its language in [GLOSSARY.md](GLOSSARY.md), and its lasting decisions in [docs/adr](docs/adr).
Every screen and on-screen feature has one name in [FEATURE_MAP.md](FEATURE_MAP.md).

The app covers all six milestones of the PRD, M1 to M6:

- **M1, "A real Walk on a real iPhone":** start a Walk, count walking minutes from the phone's motion records while it is locked, end itself after about 5 minutes without walking, take Sightings with the in-app camera, and finish with an outcome.
- **M2, "Sync that survives a new phone":** every Walk, Sighting, and Lookalike syncs through the Walker's private iCloud, works offline, merges concurrent changes without asking, and comes back after a reinstall or on a new phone.
  The Journal's grid shows every Sighting, with a detail screen for its Lookalike, and Settings shows the iCloud sync status.
  How sync works is recorded in [ADR 0005](docs/adr/0005-sync-through-cksyncengine-with-a-local-outbox.md).
- **M3, "The Journal and Walked days":** the Walked-day engine (dates in the phone's time zone, Walks across midnight, time-zone changes), a Journal calendar where each Walked day shows its Favourite Sighting, a day view grouped by Walk, the Lookalike on the post-capture card and every Sighting, the complete Sighting detail screen, "Save to Photos" and per-iPhone auto-save with add-only Photos access, and Home saying whether today is a Walked day yet.
- **M4, "Streak, Streak Freezes, and the Plant":** the Streak and Longest Streak, Streak Freezes earned every 7 days of Streak and spent on a missed date or a date ahead, Growth and the Plant's Growth Stages with Wilting, the Plant on Home and its own Plant screen, progress on the finish screen, the frost mark on covered dates in the Journal, and the sync rules for Streak Freezes spent on two iPhones.
  All of it is replayed from Walk and Streak Freeze records, never stored, as [ADR 0006](docs/adr/0006-progress-is-replayed-from-records.md) records.
  The Plant's art is placeholder art in its final image slots until the final art arrives; [docs/plant-art.md](docs/plant-art.md) lists the slots and sizes.
- **M5, "Onboarding, reminders, settings, and Honour Walks":** a first launch that explains the daily bar, restores from iCloud or names a new Plant, and picks a reminder time; one local reminder per date at that time, withheld on a Walked day, following the phone's clock across time zones, with rotating lines about the Plant and the deadline of a missed date, plus the in-Walk Sighting nudge; the complete Settings screen with permissions, the "I don't walk on foot" declaration, renaming the Plant, and Delete all data from the phone and iCloud; and Honour Walks that count elapsed time and carry their mark in the Journal.
  How Delete all data reaches iCloud is recorded in [ADR 0007](docs/adr/0007-delete-all-data-deletes-record-by-record.md).
- **M6, "Release candidate":** an accessibility audit of every screen ([docs/accessibility](docs/accessibility/m6-accessibility-audit.md)) and a voice review of every string ([docs/voice](docs/voice/m6-voice-review.md)), with their fixes; the privacy manifest and App Store privacy answers ([docs/appstore](docs/appstore)); the success measures of section 5 computed on the iPhone, with a Beta measures screen in TestFlight builds whose counts-only summary the Walker may share; end-to-end tests of the settled edge cases on an injected clock and time zone; and the TestFlight build configuration with its [release checklist](docs/field/m6-release-checklist.md) and [field protocol](docs/field/m6-field-protocol.md) for battery and launch time on the oldest supported iPhone.

## Requirements

- Xcode 26.5 or later.
- iOS 26 or later on iPhone (the deployment target is iOS 26.0, `PLAT-02`).
- No third-party dependencies (`PLAT-05`).

## Build, run, and test

Open `TouchGrass.xcodeproj` and run the `TouchGrass` scheme, or from the command line:

```sh
xcodebuild -project TouchGrass.xcodeproj -scheme TouchGrass \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' test
```

The scheme runs two test bundles:

- `TouchGrassTests`: the walking-minute engine against the JSON fixtures in `TouchGrassTests/Fixtures`, outcome classification, the Walk lifecycle with on-device storage, photo metadata, the platform guardrails, and the string catalog.
  For M2 it adds the data model and its migration from the M1 store, and sync with two or three simulated devices on a fake iCloud: offline changes, conflicting Lookalike edits, deletions racing edits, two Plants, unavailable iCloud, switching iCloud accounts, and restore after a reinstall.
  For M3 it adds the Walked-day engine (midnight, time-zone changes, dates jumped over or shown twice, Walks in progress at midnight), Favourite Sightings with their default and fallback, the calendar's months, deleting Sightings, and saving to a stand-in Photos library.
  For M4 it adds the Streak, Streak Freeze, and Growth engines against every rule of sections 6.5 to 6.7 (deadlines, two missed dates in a row, advance spends taken back or returned, Growth loss on a break, Wilting, time zones), the Plant's looks and image slots, and Streak Freezes spent on two simulated iPhones offline.
  For M5 it adds the reminder plan (one per date, Walked days, midnight, daylight saving, time-zone changes, every line family and its rotation), scheduling against a stand-in for the system's notifications, the in-Walk nudge, Honour Walk eligibility and lifecycle checked against the Walked-day and Progress engines, onboarding and restore, settings syncing between two simulated iPhones and staying with their iCloud account, and Delete all data on the phone, in iCloud, offline, and across an account switch.
  For M6 it adds the success measures against the JSON fixtures in `TouchGrassTests/Fixtures/measures-*.json`, the privacy manifest, and a check that no Honour Walk copy mentions walking.
- `TouchGrassUITests`: end-to-end flows in the simulator: Walks (completed, ended itself, no Sighting, Finish confirmation, motion and camera permissions, survival across termination), the Journal grid and Lookalike editing, restore after a reinstall, the iCloud status and one-time notice, for M3 the Journal calendar and day view, picking a Favourite Sighting, Save to Photos and auto-save with Photos access granted or denied, the Lookalike on the post-capture card, and a Walk across midnight; and for M4 earning a Streak Freeze at a 7-day Streak, a bonus Walk, a missed date's Wilting and banner, spending a Streak Freeze after confirming, the frost mark, Growth going back after a break, and covering a date ahead and taking it back.
  For M5 they add onboarding (naming, the reminder time, notifications allowed or denied), Settings in order with renaming and the reminder switch, Delete all data against a fake iCloud followed by a reinstall, and Honour Walks with their Journal mark.
  For M6 they add `EdgeCaseUITests`, the settled edge cases on an injected clock and time zone (a Walk across midnight in Tokyo, a time-zone change that jumps over a date, two missed dates in a row with their Streak Freeze deadlines, an Unfinished Walk's Sightings, deleting every Sighting of a Walked day, Honour Walk eligibility with motion denied, and termination during a Walk), and `AccessibilityAuditUITests`, Xcode's accessibility audit on every screen in the light and dark appearances.
  `PlantTourUITests` screenshots Home and the Plant screen at every Growth Stage and while Wilting; it runs only with `TEST_RUNNER_TG_PLANT_TOUR=1`.
  `BetaMeasuresUITests` opens the Beta measures screen on a seeded history, checks every count, and opens the share sheet.
  `LaunchPerformanceUITests` measures cold launch to Home; it runs only with `TEST_RUNNER_TG_MEASURE_LAUNCH=1`.

`scripts/check-guardrails.sh path/to/TouchGrass.app` checks any build, including Release, for location, Health, Watch, background modes, entitlements beyond CloudKit, and anything linked from outside the OS (`PLAT-03`, `PLAT-04`, `PLAT-05`, `BATT-01`, `DATA-01`).

`scripts/check-guardrails.sh` also checks the privacy manifest and purpose strings, and that nothing could analyse a Sighting or reach a network destination of its own (`PRIV-01`, `PRIV-02`, `PRIV-03`, `PRIV-05`, `PLAT-06`).
`scripts/check-build-flavour.sh path/to/TouchGrass.app appstore|beta|debug` proves what a build contains: an App Store (Release) build has neither the Beta measures screen nor any debug tool, a Beta build has the screen and no debug tool, and a Debug build has both.

CI (`.github/workflows/ci.yml`) runs on every pull request and every push to `main`: it runs both test bundles unsigned on a new iPhone 17 Pro simulator with Xcode 26.5, then runs both checks on the Debug build it tested, a Beta build, and a Release build.

## Build configurations and releases

- **Debug:** development and the simulator, with the debug tools below and the Beta measures screen.
- **Beta:** TestFlight, optimised like Release, with the Beta measures screen (`OQ-31`) and no debug tools; the **TouchGrass Beta** scheme runs, profiles, and archives it.
- **Release:** the App Store, with neither; the **TouchGrass** scheme archives it.

The version and build number for every target live in `Config/Version.xcconfig`.
Uploading builds is the project owner's step, never a change to this repository: [docs/field/m6-release-checklist.md](docs/field/m6-release-checklist.md) lists it, with the App Store Connect text in [docs/appstore](docs/appstore).

## Installing on an iPhone

No signing identity is committed.
Copy `Config/Signing.local.xcconfig.example` to `Config/Signing.local.xcconfig` (ignored by git), set `DEVELOPMENT_TEAM`, and set `TG_BUNDLE_ID_PREFIX` if `app.touchgrass` is not available to your team.
Then pick the phone in Xcode and run.

## Turning on iCloud sync

The default build has no iCloud entitlement: it builds, runs, and tests anywhere, keeps all data on the device, and Settings says sync is not set up.
Sync needs an iCloud container on your Apple developer team, set up once:

1. In [Certificates, Identifiers & Profiles](https://developer.apple.com/account/resources/identifiers/list/cloudContainer), add an iCloud container named `iCloud.<TG_BUNDLE_ID_PREFIX>.TouchGrass`, for example `iCloud.app.touchgrass.TouchGrass`.
2. In `Config/Signing.local.xcconfig`, add `#include "iCloud.xcconfig"` after `DEVELOPMENT_TEAM`.
   If your container has another name, set `TG_CLOUDKIT_CONTAINER` to it after the include.
3. Build to the phone once with automatic signing.
   Xcode adds the iCloud (CloudKit) and Push Notifications capabilities to the App ID; if it reports that the container is not assigned, open the target's Signing & Capabilities tab, tick the container under iCloud, and build again.
4. Sign the phone in to iCloud, and keep iCloud on for Touch Grass in Settings > [your name] > iCloud.

Debug builds sync with CloudKit's development environment, which creates the record types on first use.
Before any TestFlight build, deploy the schema to production in the [CloudKit Console](https://icloud.developer.apple.com), as the [release checklist](docs/field/m6-release-checklist.md) says.
Nothing about your team or container is committed: both live in the ignored `Signing.local.xcconfig`.

## Debug builds

Debug builds add tools that Release builds compile out entirely:

- **Field log:** the clipboard button on Home lists the scheduled reminders, every Walk with walking time to the second, battery readings, the motion authorization state, and an export of the Walk's motion records in the engine's fixture format.
  The field protocols in [docs/field](docs/field) use it.
- **Launch arguments** for the simulator and UI tests, which have no motion coprocessor and no camera:
  - `-TGMotionScript w360,s60,w360` replaces Core Motion with a scripted source anchored to the Walk's start (`w` walking, `r` running, `s` stationary, `a` automotive, `c` cycling, `u` unknown, each followed by seconds; stationary after the script ends).
    In the simulator a script of continuous walking is the default.
  - `-TGMotionAuthorization notDetermined|authorized|denied|restricted|unavailable` and `-TGMotionPromptAnswer authorized|denied|restricted` set the scripted source's permission state.
  - `-TGTimeScale 60` runs the app clock 60 times faster, so a 10-minute Walk takes 10 seconds.
  - `-TGSimulatedCamera YES|NO` uses generated images instead of the camera (on by default in the simulator).
  - `-TGResetState YES` wipes the store, Sighting photos, and debug state at launch, like deleting and reinstalling the app.
  - `-TGFakeCloud /path/to/folder` syncs with a stand-in for iCloud kept in that folder instead of CloudKit, so restore after a reinstall works with `-TGResetState`, and two simulators given the same folder sync like two iPhones on one account.
    With it, `-TGFakeCloudAccount noAccount|restricted|temporarilyUnavailable` sets the account state, `-TGFakeCloudQuotaFull YES` fills the storage, `-TGFakeCloudOffline YES` cuts the connection, and `-TGFakeCloudPhotoDelay 3` holds each downloaded photo back 3 seconds to show the placeholders.
  - `-TGFakePhotoLibrary notDetermined|granted|denied` replaces the Photos library with an in-memory stand-in in that access state, and `-TGFakePhotoLibraryAnswer granted|denied` sets what its permission prompt answers.
  - `-TGClockStart 2026-12-06T23:50:00Z` starts the app clock at that instant; with `-TGTimeScale` it runs faster from there, for example to take a Walk across midnight.
    Set the `TZ` environment variable, such as `TZ=Europe/London`, to choose the time zone.
  - `-TGTimeZoneChange Pacific/Kiritimati@2026-12-07T11:30:00Z` moves the app to another time zone at that instant of the app clock, as iOS does when the iPhone travels, for the time-zone edge cases.
  - `-TGSeedProgress "w7 m1"` fills an empty store with a history of dates ending yesterday, oldest first: `w` a Walked day, `u` only an Unfinished Walk, `m` no Walk, `f` a date covered by a Streak Freeze, each followed by a count of dates.
    For example `w6` is one Walk short of a Streak Freeze, `w7 m1` shows a Wilting Plant and the Streak Freeze banner, and `w400` an ancient tree.
    `-TGPlantName Fern` names the Plant, and with `-TGOnboarded YES` the history's first date is the onboarding date.
  - `-TGOnboarded YES` finishes onboarding without showing it: it names the Plant (`-TGPlantName`, or Fern) and picks the 8:00 reminder.
  - `-TGFakeNotifications notDetermined|granted|denied` replaces the system's notifications with an in-memory stand-in in that permission state, and `-TGFakeNotificationsAnswer granted|denied` sets what its prompt answers; the Field log lists what it has scheduled.
  - `-TGDoesNotWalkOnFoot YES|NO` turns the "I don't walk on foot" declaration on or off at launch.
  - `-TGMotionAuthorization unavailable` makes the iPhone one that cannot record motion, which starts Honour Walks.
  - `-TGSeedJournal YES` fills an empty Journal with a few weeks of Walks and Sightings: Walked days with and without Lookalikes, a date with only an Unfinished Walk, a Walked day whose Sightings were deleted, a picked Favourite Sighting, and a Walk across midnight.

## Layout

- `TouchGrass/Domain`: pure rules: the success measures, the walking-minute engine, Honour Walks and what Start does, the reminder plan, Plant names, outcomes, local dates, the Walked-day engine, Favourite Sightings, the Journal by date, the Progress engine (Streak, Streak Freezes, Growth, and Wilting), Growth Stages, and the Plant's looks.
- `TouchGrass/Storage`: the versioned SwiftData store (with its migration from M1's version) and Sighting photo files.
- `TouchGrass/Sync`: the sync coordinator, merge rules, record mapping, and the `CKSyncEngine` transport behind the `CloudTransport` protocol.
- `TouchGrass/Motion`, `TouchGrass/Camera`, `TouchGrass/Photos`: Core Motion, AVFoundation, and add-only Photos behind small protocols.
- `TouchGrass/Walk`: `WalkController`, the Walk lifecycle, including Honour Walks and the in-Walk nudge.
- `TouchGrass/Notifications`: local notifications behind a protocol, and the scheduler that keeps the daily reminders in step.
- `TouchGrass/UI`: SwiftUI screens; all copy comes from `TouchGrass/Resources/Localizable.xcstrings` through `L10n` (`VOICE-04`).
- `TouchGrass/Debug`: debug-only tools, including the fake iCloud.
- `TouchGrass/Beta`: the Beta measures screen, compiled only into Debug and Beta builds.
