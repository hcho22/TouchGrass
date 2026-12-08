# M6 release checklist: the external TestFlight build

The captain's steps to put Touch Grass v1 in the hands of external beta Walkers through TestFlight (M6-T7), and later on the App Store.
Everything a repository can hold is already in it: the build configuration, the version, the minimum iOS version, the App Store Connect text ([metadata.md](../appstore/metadata.md)), and the privacy answers ([app-privacy.md](../appstore/app-privacy.md)).
What is left needs the captain's Apple Developer account, signing identity, and App Store Connect access, which no change to this repository touches.
Do the steps in order, and tick each one.

## What the build already has

- Three build configurations:
  - **Debug** for development and the simulator, with the debug tools (Field log, launch arguments) and the beta measures screen.
  - **Beta** for TestFlight: optimised like Release, with the beta measures screen (`OQ-31`) and no debug tools.
    The **TouchGrass Beta** scheme runs, profiles, and archives it.
  - **Release** for the App Store: no beta measures screen and no debug tools.
    The **TouchGrass** scheme archives it.
- `scripts/check-build-flavour.sh` proves which is which on a built app, and `scripts/check-guardrails.sh` checks the platform and privacy guardrails; CI runs both on every pull request.
- Version 1.0, build 1, in `Config/Version.xcconfig`, shared by every target.
- Minimum iOS 26.0 (`PLAT-02`), iPhone only, portrait.
- `ITSAppUsesNonExemptEncryption` NO, so TestFlight asks no export compliance question.
- A privacy manifest that declares no tracking and no collected data (`PRIV-03`).
- No in-app purchase, no subscription, and no StoreKit (`PLAT-06`).

## 1. Before the first upload, once

1. [ ] **Apple Developer Program:** the captain's team is enrolled, and Xcode > Settings > Accounts is signed in to it.
2. [ ] **Signing:** copy `Config/Signing.local.xcconfig.example` to `Config/Signing.local.xcconfig` (ignored by git) and set `DEVELOPMENT_TEAM`, and `TG_BUNDLE_ID_PREFIX` if `app.touchgrass` is not available to the team.
   Never commit this file: the repository is public.
3. [ ] **iCloud:** create the iCloud container `iCloud.<TG_BUNDLE_ID_PREFIX>.TouchGrass` and add `#include "iCloud.xcconfig"` to `Signing.local.xcconfig`, as the README's "Turning on iCloud sync" says.
   Build once to a phone so Xcode registers the App ID with the iCloud and Push Notifications capabilities.
4. [ ] **CloudKit schema to production:** TestFlight and App Store builds use CloudKit's production environment, which has no record types until they are deployed.
   Run a Debug build on a phone and sync at least one of each record (a Walk with a Sighting and its photo, a Lookalike, a Favourite Sighting pick, a Streak Freeze spend, a Plant, and the settings), so the development schema has every record type and field.
   Then, in the [CloudKit Console](https://icloud.developer.apple.com), open the container, choose Deploy Schema Changes, review the record types, and deploy to production.
   Until then, a TestFlight build cannot save its records to iCloud.
5. [ ] **App Store Connect app record:** in App Store Connect > Apps, add a new iOS app with the name, primary language, bundle ID, and SKU from [metadata.md](../appstore/metadata.md).
6. [ ] **App information:** enter the subtitle, categories, content rights, and age rating answers from [metadata.md](../appstore/metadata.md).
7. [ ] **App Privacy:** answer "No, we do not collect data from this app" ([app-privacy.md](../appstore/app-privacy.md)) and enter the privacy policy URL.
   Publish [privacy-policy.md](../appstore/privacy-policy.md) at that URL first, with the contact line filled in.
8. [ ] **TestFlight test information:** enter the Beta App Description, feedback email, privacy policy URL, and Beta App Review notes from [metadata.md](../appstore/metadata.md).

## 2. Each TestFlight build

1. [ ] Start from a clean checkout of `main` with CI green.
2. [ ] Raise `CURRENT_PROJECT_VERSION` in `Config/Version.xcconfig` by one if this version and build number were uploaded before, and commit it through a pull request.
   Change `MARKETING_VERSION` only for a new version, such as 1.0.1.
3. [ ] Check the Beta configuration locally, unsigned, exactly as CI does:

   ```sh
   xcodebuild -project TouchGrass.xcodeproj -scheme TouchGrass -configuration Beta \
     -destination 'generic/platform=iOS Simulator' -derivedDataPath DerivedData CODE_SIGNING_ALLOWED=NO build
   scripts/check-guardrails.sh DerivedData/Build/Products/Beta-iphonesimulator/TouchGrass.app
   scripts/check-build-flavour.sh DerivedData/Build/Products/Beta-iphonesimulator/TouchGrass.app beta
   ```

4. [ ] In Xcode, pick the **TouchGrass Beta** scheme and Any iOS Device (arm64), then Product > Archive.
5. [ ] In the Organizer, select the archive, and before distributing it, check it with the guardrail and flavour scripts: right-click the archive > Show in Finder, open the `.xcarchive` package, and run both scripts on `Products/Applications/TouchGrass.app` (flavour `beta`).
6. [ ] Distribute App > TestFlight & App Store (App Store Connect) > Upload, with automatic signing.
   Xcode signs with the distribution profile and sets the push and iCloud environments to production.
7. [ ] Wait for the build to finish processing in App Store Connect > TestFlight.
8. [ ] Fill in What to Test for the build from [metadata.md](../appstore/metadata.md).
9. [ ] Add the build to an **internal** testing group first and install it on Phone C: complete [the M6 field protocol](m6-field-protocol.md) section 7, including the M6 demo.
10. [ ] Add the build to an **external** testing group and submit it for Beta App Review.
    Once approved, invite testers by email or share the public link.
11. [ ] Record the version and build number, the date, and the commit in `docs/field/m6-field-report.md`.

## 3. Reading the beta

1. [ ] Ask beta Walkers to share their beta measures summary every week or so (What to Test says how).
2. [ ] Add up the latest summary of each Walker as [metadata.md](../appstore/metadata.md) "The beta measures" describes, and compare with the goals of `OQ-31`: Activation at least 60%, Day-7 at least 30%, Day-30 at least 15%.
3. [ ] Read install and launch retention in App Store Connect > Analytics, which covers Walkers who share analytics with developers at the system level.

## 4. The App Store release, after the beta

The App Store gets a **Release** build, never the Beta build that went to TestFlight, so the beta measures screen is not in it.

1. [ ] Raise `CURRENT_PROJECT_VERSION` by one.
2. [ ] Pick the **TouchGrass** scheme, Any iOS Device (arm64), and Product > Archive (Release).
3. [ ] Run `scripts/check-guardrails.sh` and `scripts/check-build-flavour.sh <app> appstore` on the archive's app, as in section 2 step 5.
   The flavour check must pass: it proves the beta measures screen and every debug tool are compiled out.
4. [ ] Upload it, then in App Store Connect create version 1.0 with the description, keywords, promotional text, screenshots, support URL, and App Review notes from [metadata.md](../appstore/metadata.md), select this build, and submit for review.
5. [ ] Check that the product page preview shows "Data Not Collected" under App Privacy (`PRIV-03`).
