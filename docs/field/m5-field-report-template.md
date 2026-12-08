# M5 field report

Copy this file to `docs/field/m5-field-report.md` and fill in every slot.
The steps are in [m5-field-protocol.md](m5-field-protocol.md).
Write "not done" with a reason for any slot you could not fill; never leave one blank.

## Build and phones

| | Phone A | Phone B |
| --- | --- | --- |
| Model | | |
| iOS version | | |
| Build commit | | |
| Time zone | | |
| Tester | | |
| Dates | | |

## Onboarding

| Check | Observed | Met |
| --- | --- | --- |
| The welcome explains the daily bar (`ONB-01`) | | |
| How long the iCloud check showed, if at all (`ONB-06`) | | |
| Suggested name; Continue greys out when empty; the field stops at 24 (`ONB-02`, `PLANT-01`) | | |
| The reminder wheel starts at 8:00 and Continue shows the iOS prompt (`ONB-03`, `PERM-04`) | | |
| No motion or camera prompt during onboarding; the last screen says they come later (`ONB-07`) | | |
| Home shows the named seed and Start a Walk (`ONB-05`) | | |
| No goal, account, sign-in, or payment (`ONB-04`) | | |
| Phone B: Don't Allow still finishes onboarding; Settings shows reminders off with Open Settings (`PERM-04`) | | |
| Phone B on the same account: Welcome back with the Plant's name and Growth Stage, no naming step (`ONB-06`) | | |

## The daily reminder

| Check | Observed | Met |
| --- | --- | --- |
| Arrived at the picked time with the app closed and in Airplane Mode; time to the minute (`REM-01`, `REM-07`) | | |
| Title and line, with the Plant's name (`REM-04`) | | |
| Tapping it opened Home with Start a Walk ready (`REM-06`) | | |
| No reminder on a date already walked before the reminder time (`REM-03`) | | |
| Lines on 3 consecutive dates, all different, none shaming (`REM-04`, `VOICE-02`) | | |
| A Wilting line after a missed date (`PLANT-06`) | | |
| With a Streak Freeze held, the line names the missed date and the deadline (`REM-05`) | | |
| After a time-zone change, the reminder follows the new local clock (`REM-08`) | | |
| The in-Walk nudge about 11 minutes in, and none after a Sighting (`REM-09`) | | |
| Tapping the nudge opened the Walk | | |
| Any reminder that arrived during a Walk that was already a Completed Walk | | |

## Settings

| Check | Observed | Met |
| --- | --- | --- |
| Every item in the section 7.11 order (`SET-01`) | | |
| Each permission's state and its Open Settings link (`SET-02`) | | |
| Renaming the Plant shows everywhere, including the next reminder (`PLANT-01`) | | |
| Turning the reminder off stops it (`REM-02`) | | |
| Reminder time, Plant name, and the declaration reach phone B; auto-save does not (`SET-06`) | | |
| Concurrent offline changes settle on the most recent (`SYNC-04`) | | |

## Honour Walks

| Check | Observed | Met |
| --- | --- | --- |
| The declaration is off by default and explained plainly (`SET-03`) | | |
| With it on, Start starts an Honour Walk with elapsed time against 10 minutes (`HON-07`, `HON-08`) | | |
| 10 minutes still on a desk and a Sighting make a Completed Walk that counts for Growth (`HON-03`, `HON-05`) | | |
| The Honour mark in the calendar, the panel, and the Sighting detail; copy never suggests it counts less (`HON-06`) | | |
| It ends itself 2 hours after it started (`HON-04`) | | |
| Turning the declaration off applies from the next Walk; past Walks keep their mark (`HON-07`) | | |
| Motion denied: explanation, no Walk, no Honour Walk (`HON-02`, `PERM-02`) | | |
| Field log value with Fitness Tracking off, and what Start does (`OQ-08`) | | |
| Field log value and Start behaviour under a Screen Time restriction, if available (`OQ-08`) | | |

## Delete all data

| Check | Observed | Met |
| --- | --- | --- |
| A wrong name keeps Delete everything greyed out (`SET-05`) | | |
| Phone A returns to the welcome; Photos copies stay | | |
| Phone B loses the data on its next sync | | |
| iCloud storage for Touch Grass before and after | | |
| A reinstall finds nothing to restore | | |
| Offline delete, then reconnect: phone B loses the data | | |

## Largest text and appearance

| Screen | Light | Dark | Largest text |
| --- | --- | --- | --- |
| Onboarding, every step | | | |
| Settings | | | |
| Delete everything? | | | |
| Honour Walk in progress and finish | | | |

## Verdict

State whether M5 is confirmed on a real iPhone, or list what must change before M6, including the OQ-08 finding.
