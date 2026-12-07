# M1 field report

Copy this file to `docs/field/m1-field-report.md` and fill in every slot.
The steps are in [m1-field-protocol.md](m1-field-protocol.md).
Write "not done" with a reason for any slot you could not fill; never leave one blank.

## Build and phones

| | Phone O (oldest) | Phone C (current) |
| --- | --- | --- |
| Model | | |
| iOS version | | |
| Battery health | | |
| Build commit | | |
| Installs and opens (`PLAT-01`, `PLAT-02`) | | |
| Tester | | |
| Dates | | |

## First run and permissions

| Check | Phone O | Phone C |
| --- | --- | --- |
| First Start shows the explanation, then the iOS prompt (`PERM-01`) | | |
| Denied motion shows "Motion access is off", Open Settings works, no Walk starts (`PERM-02`, `HON-02`) | | |
| OQ-08: Field log authorization with Fitness Tracking off | | |
| OQ-08: what tapping Start does with Fitness Tracking off | | |
| Field log authorization with only Touch Grass's Motion & Fitness switch off | | |
| Camera explanation, then the iOS prompt (`PERM-03`) | | |
| Denied camera shows "Camera access is off", Open Settings works, Walk keeps counting (`PERM-03`) | | |
| Camera has only a shutter and close, no library access (`SIGHT-01`, `SIGHT-02`, `SIGHT-04`) | | |

## Session A: walking-minute accuracy (`WALK-04`)

At least 6 Walks of 12 to 30 minutes, phone locked in a pocket, each with a stop of about 1 minute.

| # | Phone | Date and start time | Route and pace | Stops | Stopwatch walking (s) | App walking (s) | Error % | Rebuild on unlock (s) | Outcome | Export file |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| A1 | | | | | | | | | | |
| A2 | | | | | | | | | | |
| A3 | | | | | | | | | | |
| A4 | | | | | | | | | | |
| A5 | | | | | | | | | | |
| A6 | | | | | | | | | | |

Largest error: ____ %.
Criterion met (every Walk within 10%): yes / no.

## Session B: phone at rest (`WALK-04`)

| Phone | Walking credited (s) | Ended itself after (min) | Outcome shown | Met |
| --- | --- | --- | --- | --- |
| O | | | | |
| C | | | | |

## Session C: automatic end (`WALK-06`)

| Phone | Stop | Still in progress after the stop? | Ended itself at | Time walking stopped | Walking minutes | Met |
| --- | --- | --- | --- | --- | --- | --- |
| O | 3 minutes | | | | | |
| O | 6 minutes | | | | | |
| C | 3 minutes | | | | | |
| C | 6 minutes | | | | | |

## Session D: battery (`BATT-02`)

| Phone | Run | Start % | End % | Drop % | Field log start -> end | Touch Grass share in Settings > Battery | Met (at most 2%) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| O | Walk, 30 min locked | | | | | | |
| O | Baseline, no Walk | | | | | | |
| O | Repeat (if needed) | | | | | | |
| C | Walk, 30 min locked | | | | | | |
| C | Baseline, no Walk | | | | | | |

Gap flagged for a decision: yes / no, and why.

## Session E: survival and foreground updates

| Check | Expected | Observed | Met |
| --- | --- | --- | --- |
| Force-quit mid-Walk (`WALK-14`) | about 8 walking minutes on reopening | | |
| Rebuild time after force-quit (`WALK-15`) | 2 seconds or less | | |
| Phone restart mid-Walk (`WALK-14`) | about 6 walking minutes | | |
| Completed, then force-quit, then idle (`WALK-09`) | Completed Walk that ended itself | | |
| Live counting in the foreground (`WALK-16`) | "counting" within a few seconds, minutes go up | | |
| Live "Stopped" in the foreground (`WALK-05`) | "Stopped" within a few seconds | | |
| Ended Walk after a restart (`REL-02`) | still listed with the same outcome | | |

## Session F: camera

| Check | Phone O | Phone C |
| --- | --- | --- |
| Capture shows the saved card at once (`SIGHT-05`) | | |
| Camera indicator off within 1 second of closing (`BATT-03`) | | |
| 50 Sightings in one Walk (`SIGHT-06`) | | |
| Lag, failed captures, orientation problems | | |

## M1 demo

| Step | Observed |
| --- | --- |
| 12-minute locked Walk with a 1-minute stop, Sighting, Finish: Completed Walk with walking minutes | |
| Second Walk, stand still 6 minutes: ended itself as an Unfinished Walk | |

## Other observations

- Did you miss a live lock-screen display of the Walk (`OQ-06`)?
- Anything that looked or felt wrong:

## Conclusion

Choose one and explain:

- [ ] **Confirmed:** every criterion is met and M2 can start on this approach.
- [ ] **Changes needed before M2:** list each failed or borderline criterion, what was observed, and the proposed change.
