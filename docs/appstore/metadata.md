# App Store Connect metadata

The text to enter in App Store Connect for Touch Grass v1, for the external TestFlight beta first and the App Store after it (M6-T7).
Copy each field as it stands; the character counts are App Store Connect's limits.
Every field follows the voice rules (`VOICE-01` to `VOICE-03`) and the glossary, like the app's own copy.
The privacy answers are in [app-privacy.md](app-privacy.md), and the steps that use this file are in [the release checklist](../field/m6-release-checklist.md).

Fields marked "the captain fills in" hold personal or account details, which this public repository never records.

## App information

| Field | Value |
| --- | --- |
| Name (30) | Touch Grass |
| Subtitle (30) | One real Walk, every day |
| Bundle ID | `app.touchgrass.TouchGrass`, or `<TG_BUNDLE_ID_PREFIX>.TouchGrass` when the prefix is changed in `Config/Signing.local.xcconfig` |
| SKU | the captain fills in, for example `touchgrass-ios` |
| Primary language | English (U.K.), matching the app's spelling ("Honour Walk", "Favourite Sighting") |
| Primary category | Health & Fitness, matching `LSApplicationCategoryType` in the build |
| Secondary category | Lifestyle |
| Content rights | The app contains no third-party content. |
| Age rating | 4+: answer "None" or "No" to every question; there is no user-generated content shared with others, no web access, and no purchases |
| Price | Free, with no in-app purchases (`PLAT-06`) |
| Availability | the captain decides; the app needs no region-specific content |

## Version 1.0

### Promotional text (170)

Sit all day? Take one real Walk of at least 10 minutes, prove it with a photo of something odd along the way, and watch your Plant grow.

### Description (4000)

Touch Grass asks for exactly one thing a day: one real Walk of at least 10 minutes.

Your iPhone's motion sensors count the minutes you actually spend walking, so standing at a crossing doesn't count and a short stop doesn't reset anything.
Along the way, take a Sighting: a photo of anything that catches your eye, taken right there in the app.
A stick that looks like a grumpy penguin? Give it that Lookalike if you like. Nobody judges it, not even us.

Ten walking minutes and a Sighting make a Completed Walk, and a Completed Walk makes today a Walked day.

Every Walked day grows your Plant, from a seed to a sprout, a sapling, and one day an ancient tree.
Keep a Streak going, earn Streak Freezes for the days life gets in the way, and spend one before a missed date costs you.
Miss a day and your Plant wilts a little; one Completed Walk perks it right back up.

Your Journal keeps every Sighting on a calendar, with your Favourite Sighting for each Walked day.

If you get around without walking, for example in a wheelchair, turn on "I don't walk on foot" in Settings: your Walks then count 10 minutes of time out instead of walking motion, and count just the same.

Private by design:
- No accounts, no ads, no tracking, and no server of ours.
- Your Walks, Sightings, and Plant live on your iPhone and in your own private iCloud.
- Touch Grass never uses your location and never looks at what's in your photos.

One daily reminder, at a time you pick, skipped once the day's Walk is done.
Works offline.

### Keywords (100)

walk,walking,habit,daily,outside,fresh air,desk,break,streak,plant,photo,move,steps,routine

### What's New in This Version (4000)

The first version of Touch Grass.

### Support URL, marketing URL, and privacy policy URL

The captain fills these in.
App Store Connect requires a support URL and a privacy policy URL even for an app that collects no data.
[privacy-policy.md](privacy-policy.md) holds the privacy policy text to publish at that URL.

### Copyright

The captain fills in, for example "2026 <the project owner's name>".

### Screenshots

App Store Connect needs at least one set at 6.9 inches (1320 by 2868 pixels, an iPhone 17 Pro Max simulator).
Take them from a Release build, or a Beta build without opening the beta measures screen, on a seeded history, in the light appearance, in this order:

1. Home with a sapling, a Streak, and today a Walked day (`-TGSeedProgress "w20"` in a Debug build gives the history; take the screenshot itself from the same screen in any build).
2. The Walk in progress screen with the ring part full and "Walking - minutes are counting".
3. The Sighting saved card with a Lookalike typed in.
4. The Journal calendar with Favourite Sightings on Walked days (`-TGSeedJournal YES`).
5. The Plant screen.

Debug builds show the Field log button on Home; never use a Debug build's Home for a screenshot.

### App Review information

- Sign-in required: no.
- Contact: the captain fills in name, phone, and email.
- Notes:

  Touch Grass counts walking minutes from the iPhone's motion data, so a Walk needs real walking to complete.
  To complete a Walk without walking, open Settings in the app (gear icon on Home), turn on "I don't walk on foot", then tap Start a Walk on Home: the Walk counts elapsed time instead, and with one photo taken with the in-app camera it completes after 10 minutes.
  The app has no accounts, no purchases, and no server; data stays on the device and in the person's private iCloud database.
  Location is never used.

## TestFlight

| Field | Value |
| --- | --- |
| Beta App Description (4000) | Touch Grass gets people who sit all day to take one real Walk of at least 10 minutes every day, proven by a Sighting: a photo of anything that catches your eye, taken in the app. Each Walked day grows your Plant and your Streak. |
| Feedback email | the captain fills in |
| Marketing URL, privacy policy URL | the same as the App Store fields |
| Sign-in required | No |
| Beta App Review notes | the App Review notes above |
| Export compliance | Answered by the build: `ITSAppUsesNonExemptEncryption` is NO, since the app uses no encryption beyond Apple's own |

### What to Test (4000), for each build

Thanks for walking with the beta!
Please use Touch Grass every day for at least two weeks, the way you would if nobody were watching.

- Take a Walk most days, with your phone locked in a pocket, and tell us when the walking minutes look wrong.
- Try a day with a stop of 6 minutes or more: the Walk should end itself.
- Give Sightings Lookalikes, or don't. Both are fine.
- Tell us whether the daily reminder arrives, and whether it ever annoys you.
- In Settings, under TestFlight beta, Beta measures shows a few counts about how Touch Grass is going for you.
  If you are happy to, tap "Share these counts" every week or so and send them to the feedback address.
  The summary has counts only: no Sightings, no Lookalikes, and no dates.

## The beta measures

The success goals of `OQ-31` are read from the summaries beta Walkers choose to share, plus App Store Connect's App Analytics:

| Measure | Goal for the TestFlight cohort | Read from |
| --- | --- | --- |
| `MEAS-01` Activation | at least 60% | "First two dates: Yes" |
| `MEAS-02` Day-7 Walked-day retention | at least 30% | "Day 7: Yes" |
| `MEAS-03` Day-30 Walked-day retention | at least 15% | "Day 30: Yes" |
| `MEAS-04` Weekly Walked days | no goal | the sum of "Walked days in those weeks" over the sum of "Full weeks with a Walked day" |
| `MEAS-05` to `MEAS-08` | no goal; watched | each "N of M" line, summed across summaries |

Count a Walker in `MEAS-01` to `MEAS-03` only once their line no longer says "Not yet", and use each Walker's latest summary.
