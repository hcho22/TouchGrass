# M4 field protocol: Streak, Streak Freezes, and the Plant

This protocol carries out the M4 demo on a real iPhone and the checks of M4-T1 to M4-T8 that the simulator cannot cover: real days ending at real midnights, a Streak Freeze earned and spent over real dates, the Plant art on a real screen, and two phones spending Streak Freezes while offline.
The unit tests pin every Streak, Streak Freeze, and Growth rule with an injected clock, and the UI tests drive the same screens from a seeded history of past dates; this protocol confirms the shipped behaviour on the phone's own clock and iCloud.
Record every result in a copy of [m4-field-report-template.md](m4-field-report-template.md), saved as `docs/field/m4-field-report.md`.
Terms follow [GLOSSARY.md](../../GLOSSARY.md), and screen names follow [FEATURE_MAP.md](../../FEATURE_MAP.md).

## 1. Equipment

- **Phone A:** an iPhone on iOS 26 or later, used on at least 10 consecutive dates for section 4, or a few minutes on one date for section 3.
- **Phone B (section 6 only):** a second iPhone signed in to the same Apple Account, as in the M2 protocol.
- A Mac with Xcode 26.5 or later.

## 2. Install the build

1. In `Config/Signing.local.xcconfig`, set `DEVELOPMENT_TEAM`, and for section 6 add `#include "iCloud.xcconfig"` (README, "Turning on iCloud sync").
2. Run the **Debug** configuration from Xcode on each phone once, then stop the run and from then on open Touch Grass from the Home Screen.
3. Record each phone's model, iOS version, the build commit, the phone's time zone, and its region setting (Settings > General > Language & Region), which decides the ancient tree's seasons.
4. Keep Settings > General > Date & Time > Set Automatically on.

## 3. The demo with a seeded history (section 9, M4)

This runs the whole M4 demo in minutes, with Xcode launch arguments standing in for past dates.
In Xcode, edit the TouchGrass scheme's Run arguments and run from Xcode for each step; the arguments wipe the app's data first.

1. **Reach a 7-day Streak:** run with `-TGResetState YES -TGSeedProgress "w6" -TGPlantName Fern`.
   Home shows Fern as a grass tuft, Streak 6, and two empty snowflakes.
   Take a Completed Walk: the finish screen shows Fern growing in, "Fern is a seedling now!", "You earned a Streak Freeze: your Streak reached 7.", and the tiles +1 Growth and Streak 7 (`FRZ-01`, section 7.7).
   Back on Home, one snowflake is filled.
   Take a second Completed Walk: the finish screen says it is a bonus and shows no progress tiles (`WALK-13`).
2. **Miss a date:** run with `-TGResetState YES -TGSeedProgress "w7 m1" -TGPlantName Fern`.
   Fern is Wilting, with the drooping seedling and the "Wilting" badge (`PLANT-06`, `A11Y-03`), and the banner names yesterday and says to cover it before the end of today (`FRZ-10`).
3. **Spend the Streak Freeze:** tap Spend a Streak Freeze; the confirmation names the date (`FRZ-04`).
   Tap Not now first and check nothing changed, then spend it: the banner goes, Fern stops Wilting, the Streak stays 7, and the snowflake empties (`PLANT-06`, `FRZ-09`).
   In the Journal calendar, yesterday carries the frost mark and its panel says it is covered by a Streak Freeze (`FRZ-11`).
4. **Let a missed date go by:** run with `-TGResetState YES -TGSeedProgress "w20 m2" -TGPlantName Fern`.
   On the Plant screen: Sapling, Growth 14 (back from 20 to the start of sapling), Streak 0, Longest Streak 20, two Streak Freezes still held, and the Wilting line (`PLANT-07`, `STRK-03`, `STRK-06`, `FRZ-03`).
5. **Every Growth Stage:** run with `-TGSeedProgress` set to `w2`, `w4`, `w8`, `w20`, `w40`, `w70`, `w120`, and `w400` in turn, adding ` m1` to any for its Wilting variant.
   Check each look on the phone's screen in light and dark appearance, and that the ancient tree's look matches the current season for the phone's region (`PLANT-05`, `PLANT-11`).
   Note anything about the placeholder art that should guide the final art (docs/plant-art.md).

## 4. Real dates (`STRK-01` to `STRK-05`, `FRZ-01`, `FRZ-05`, `FRZ-06`, `PLANT-06`)

Run once without launch arguments (or with `-TGResetState YES` and nothing else) and use the app over real dates:

1. **Dates 1 to 7:** take one Completed Walk each date.
   Each morning, before walking, Home's Streak still counts through the day before (`STRK-02`).
   On date 7 the finish screen announces the Streak Freeze earned, and Home shows it (`FRZ-01`, `FRZ-10`).
2. **Date 8, cover a date ahead:** on the Plant screen, cover date 9 under Cover a date ahead and confirm.
   Then take it back, check the Streak Freeze returns, and cover date 9 again (`FRZ-06`).
3. **Date 9, skip walking.** On date 10, before walking: no banner, no Wilting, Streak 8, and the Journal shows date 9 with the frost mark (`FRZ-06`, `PLANT-06`).
4. **Date 10, walk; date 11, skip walking.** With no Streak Freeze held, on date 12 the Streak is 0 and Fern is Wilting from the moment date 11 ended (`STRK-03`, `PLANT-06`).
   Take a Completed Walk on date 12: Fern revives and the Streak is 1 (`STRK-04`).
5. Record the time you first saw each change against the local midnight it should follow.

## 5. A deadline passing while Home is open (`DAY-05`, `FRZ-05`)

1. With a Streak Freeze held and a missed date waiting to be covered, leave Home open across the following midnight.
   At midnight the banner disappears and the Streak breaks without the app being reopened (`STRK-03`, `FRZ-05`).

## 6. Two phones spending offline (`SYNC-06`, `SYNC-07`)

1. With both phones synced and holding the same single Streak Freeze, put both in airplane mode.
2. On Phone A, cover tomorrow on the Plant screen; a minute later on Phone B, cover the date after tomorrow.
3. Turn airplane mode off on Phone A, then on Phone B, and bring each to the foreground.
   Both phones show only Phone A's date covered and no Streak Freeze held; Phone B shows "A Streak Freeze didn't stick" naming its date, and Phone A shows no such notice (`SYNC-06`, `OQ-38`).
4. With both holding 2 Streak Freezes, repeat with both phones covering the **same** date: afterwards one is spent and one held on both phones (`SYNC-06`).
5. On both phones the Streak, Longest Streak, held Streak Freezes, Growth, and Wilting match (`SYNC-07`).

## 7. Verdict

State whether M4 is confirmed on a real iPhone, or list what must change before M5.
