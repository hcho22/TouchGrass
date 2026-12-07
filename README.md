# Touch Grass

An iPhone app that gets people who sit all day to take one real Walk of at least 10 minutes every day, proven with a Sighting taken along the way.
The product is defined in [docs/prd/v1.md](docs/prd/v1.md), its language in [GLOSSARY.md](GLOSSARY.md), and its lasting decisions in [docs/adr](docs/adr).
Every screen and on-screen feature has one name in [FEATURE_MAP.md](FEATURE_MAP.md).

This is milestone M1, "A real Walk on a real iPhone": start a Walk, count walking minutes from the phone's motion records while it is locked, end itself after about 5 minutes without walking, take Sightings with the in-app camera, and finish with an outcome, all stored on the device only.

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
- `TouchGrassUITests`: end-to-end Walk flows in the simulator (completed, ended itself, no Sighting, Finish confirmation, motion and camera permissions, survival across termination).

`scripts/check-guardrails.sh path/to/TouchGrass.app` checks any build, including Release, for location, Health, Watch, background modes, and anything linked from outside the OS (`PLAT-03`, `PLAT-04`, `PLAT-05`, `BATT-01`).

CI (`.github/workflows/ci.yml`) runs on every pull request and every push to `main`: it runs both test bundles unsigned on a new iPhone 17 Pro simulator with Xcode 26.5, then runs the guardrail check on the Debug build it tested and on a Release build.

## Installing on an iPhone

No signing identity is committed.
Copy `Config/Signing.local.xcconfig.example` to `Config/Signing.local.xcconfig` (ignored by git), set `DEVELOPMENT_TEAM`, and set `TG_BUNDLE_ID_PREFIX` if `app.touchgrass` is not available to your team.
Then pick the phone in Xcode and run.

## Debug builds

Debug builds add tools that Release builds compile out entirely:

- **Field log:** the clipboard button on Home lists every Walk with walking time to the second, battery readings, the motion authorization state, and an export of the Walk's motion records in the engine's fixture format.
  The M1 field protocol in [docs/field](docs/field) uses it.
- **Launch arguments** for the simulator and UI tests, which have no motion coprocessor and no camera:
  - `-TGMotionScript w360,s60,w360` replaces Core Motion with a scripted source anchored to the Walk's start (`w` walking, `r` running, `s` stationary, `a` automotive, `c` cycling, `u` unknown, each followed by seconds; stationary after the script ends).
    In the simulator a script of continuous walking is the default.
  - `-TGMotionAuthorization notDetermined|authorized|denied|restricted|unavailable` and `-TGMotionPromptAnswer authorized|denied|restricted` set the scripted source's permission state.
  - `-TGTimeScale 60` runs the app clock 60 times faster, so a 10-minute Walk takes 10 seconds.
  - `-TGSimulatedCamera YES|NO` uses generated images instead of the camera (on by default in the simulator).
  - `-TGResetState YES` wipes the store, Sighting photos, and debug state at launch.

## Layout

- `TouchGrass/Domain`: pure rules: the walking-minute engine, outcomes, local dates.
- `TouchGrass/Storage`: the versioned SwiftData store and Sighting photo files.
- `TouchGrass/Motion`, `TouchGrass/Camera`: Core Motion and AVFoundation behind small protocols.
- `TouchGrass/Walk`: `WalkController`, the Walk lifecycle.
- `TouchGrass/UI`: SwiftUI screens; all copy comes from `TouchGrass/Resources/Localizable.xcstrings` through `L10n` (`VOICE-04`).
- `TouchGrass/Debug`: debug-only tools.
