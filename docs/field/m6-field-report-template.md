# M6 field report

Copy this file to `docs/field/m6-field-report.md` and fill in every slot.
The steps are in [m6-field-protocol.md](m6-field-protocol.md).
Write "not done" with a reason for any slot you could not fill; never leave one blank.

## Build and phones

| | Phone O (oldest) | Phone C (current) |
| --- | --- | --- |
| Model | | |
| iOS version | | |
| Battery health | | |
| Build (Beta from Xcode, or TestFlight) | | |
| Version and build number | | |
| Build commit | | |
| Tester | | |
| Dates | | |

## Battery: a 30-minute locked Walk (`BATT-02`, `BATT-01`)

| Run | Start % | End % | Drop | Walking minutes shown | Notes |
| --- | --- | --- | --- | --- | --- |
| Walk 1 | | | | | |
| Walk 2 (only if the first drop was 2% or 3%) | | | | | |
| Baseline, no Walk | | | | n/a | |

| Check | Observed | Met |
| --- | --- | --- |
| Drop during the Walk at most 2% (`BATT-02`) | | |
| Touch Grass's share and background time in Settings > Battery for that hour (`BATT-01`) | | |

## Cold launch to Home (`REL-01`)

| Run | Instruments: process start to initial frame (s) |
| --- | --- |
| 1 | |
| 2 | |
| 3 | |
| 4 | |
| 5 | |
| Median | |

| Check | Observed | Met |
| --- | --- | --- |
| Instruments median under 2 seconds on Phone O (`REL-01`) | | |
| `LaunchPerformanceUITests` on Phone O, Debug build: average and standard deviation | | n/a (upper bound) |

## The camera turns off (`BATT-03`)

| Check | Phone O | Phone C | Met |
| --- | --- | --- | --- |
| Close camera: the green indicator turns off within 1 second | | | |
| Going to the Home Screen from the camera: the indicator turns off | | | |
| Locking the phone on the camera, then closing it after unlocking | | | |

## VoiceOver and the largest text (`A11Y-01`, `A11Y-02`, `A11Y-06`, `A11Y-07`)

| Check | Observed | Met |
| --- | --- | --- |
| Onboarding completed with VoiceOver only, nothing cut off at the largest size | | |
| The progress ring speaks its minutes | | |
| A Sighting taken with VoiceOver, and "Sighting saved" announced on each capture (`A11Y-06`) | | |
| Journal Sightings speak their Lookalike, or their capture time without one (`A11Y-01`) | | |
| Every haptic came with a visible change (`A11Y-07`); list each one felt | | |
| With Reduce Motion on, the finish screen's celebration and Plant appear without movement (`A11Y-04`) | | |
| Beta measures readable at the largest size, each measure read as one item | | |
| Any screen where text was cut off or a control had no spoken name | | |

## The TestFlight build and the M6 demo (M6-T7)

| Check | Observed | Met |
| --- | --- | --- |
| Installed from TestFlight; version and build number | | |
| Onboarding and a Completed Walk with VoiceOver and the largest text | | |
| Beta measures opened from Settings > TestFlight beta | | |
| The shared summary, pasted here: counts only, no Sightings, Lookalikes, or dates (`OQ-31`) | | |
| No purchase offered anywhere (`PLAT-06`) | | |
| The App Store page draft shows "Data Not Collected" (`PRIV-03`) | | |

## Conclusion

| Requirement | Met, not met, or flagged for a decision |
| --- | --- |
| `BATT-02` | |
| `REL-01` | |
| `BATT-03` | |
| `A11Y-06` | |
| `A11Y-07` | |
| `A11Y-04` | |
| The M6 demo | |

What must change before the App Store release:
