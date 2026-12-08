# App Store privacy answers

The answers to App Store Connect's App Privacy questions for Touch Grass v1 (M6-T3, `PRIV-03`), with the reason for each.
Enter them under App Store Connect > the app > App Privacy before the first external TestFlight build is submitted for review, following [the release checklist](../field/m6-release-checklist.md).

## The answers

| Question | Answer |
| --- | --- |
| Do you or your third-party partners collect data from this app? | **No, we do not collect data from this app.** |
| Privacy policy URL | the URL where [privacy-policy.md](privacy-policy.md) is published (the captain fills it in) |

With "No", App Store Connect shows **Data Not Collected** on the product page, which is what `PRIV-03` requires.
There are no data types to declare, so no tracking, linking, or purpose questions follow.

## Why "Data Not Collected" is true

Apple counts data as collected when it leaves the device in a way that lets the developer or a third party access it for longer than it takes to serve the request in real time.
Touch Grass sends nothing that way:

| Data the app handles | Where it goes | Collected? |
| --- | --- | --- |
| Walks: start and end times, time zone, walking minutes, outcome (`DATA-02`) | The device, and the Walker's own private iCloud database through CloudKit (`DATA-01`, ADR 0003) | No: the private database belongs to the Walker's Apple Account and the developer cannot read it |
| Sightings: photos and Lookalikes | The device and the Walker's private iCloud database; copies the Walker saves go to their own photo library (`PRIV-02`) | No |
| The Plant's name, the reminder time, the declaration, the onboarding date | The device and the Walker's private iCloud database | No |
| Motion data | Read from the iPhone's step counter during a Walk and turned into walking minutes on the device; the raw records are never stored or sent (ADR 0004) | No |
| Location | Never read: the app links no location framework and has no location purpose string (`PLAT-04`, ADR 0001) | No |
| The beta measures summary | Shown on the device; sent only when the Walker shares it themselves, by a channel they pick, in TestFlight builds only (`OQ-31`) | No: the developer receives it only as a message the Walker chose to send, which App Store Connect does not count as collection by the app |
| Crash reports and usage | No analytics or crash-reporting SDK (`PLAT-05`); Apple's own TestFlight and App Analytics data, which Walkers opt into at the system level, is Apple's and not declared by apps | No |

## How the build backs it up

- `TouchGrass/Resources/PrivacyInfo.xcprivacy`, the privacy manifest, declares no tracking, no tracking domains, and no collected data types.
  Its one required-reason API is `UserDefaults` (reason `CA92.1`, the app's own settings); a scan of the shipping code for the other required-reason APIs (file timestamps, system boot time, disk space, active keyboards) found none.
- `scripts/check-guardrails.sh`, run in CI on the Debug, Beta, and Release builds, fails if the manifest changes those declarations, if a purpose string other than the camera, motion, and adding to Photos appears (`PRIV-01`, `PERM-06`), if anything outside the OS is linked (`PLAT-05`), if an image, text, speech, or machine-learning framework is linked (`PRIV-05`), or if the binary loads URLs, opens sockets, or holds a web address (`PRIV-02`).
- `GuardrailTests` checks the same manifest, purpose strings, and linked frameworks inside the test host.

## Code review for PRIV-05

The M6 review read every source file under `TouchGrass/` for any analysis of a Sighting's photo or a Lookalike's text.

- The app imports only AVFoundation, CloudKit, CoreMotion, Foundation, ImageIO, Observation, Photos, SwiftData, SwiftUI, Synchronization, UIKit, UniformTypeIdentifiers, and UserNotifications, plus Darwin in a debug-only file.
  None of them analyses image content or text; Vision, VisionKit, Core ML, Natural Language, Speech, Sound Analysis, Create ML, Foundation Models, and Translation are not imported or linked.
- ImageIO is used only to rewrite a captured photo's metadata without location (`PRIV-04`) and to make thumbnails; Core Image's face and text detectors (`CIDetector`) are not used.
- A Lookalike is stored as the Walker typed it, trimmed and capped at 80 characters (`SIGHT-08`); no code reads it except to show it, save it, sync it, and use it as the Sighting's VoiceOver description (`A11Y-01`).
- The beta measures count whether each Sighting has a Lookalike, never what it says (`MEAS-07`).
