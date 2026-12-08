# M3 field report

Copy this file to `docs/field/m3-field-report.md` and fill in every slot.
The steps are in [m3-field-protocol.md](m3-field-protocol.md).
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

## Daily use over several days

| Check | Observed | Met |
| --- | --- | --- |
| Today status before and after the first Completed Walk of a date; Start still available after (`WALK-13`) | | |
| Two Completed Walks on Day 1 make one Walked day (`DAY-04`) | | |
| Day 2 with only an Unfinished Walk: dot in the calendar, "Not a Walked day" (`JRNL-05`) | | |
| Walk across midnight: start and finish times; Home says "This Walk counts for" the start weekday (`DAY-03`) | | |
| After it: the start date is a Walked day, the next date is not (`DAY-03`) | | |
| Panel starts on the most recent Walked day with its Favourite Sighting and Lookalike (`JRNL-01`) | | |
| Calendar stops at the first month with a Walk and at the current month (`JRNL-02`) | | |
| Day view groups by Walk in time order, Favourite marked (`JRNL-03`) | | |
| One tap switches to the grid, which includes Unfinished Walks' Sightings (`JRNL-04`) | | |

## Lookalikes, Favourites, Photos, and deleting

| Check | Observed | Met |
| --- | --- | --- |
| Lookalike changed on a Sighting from an earlier date shows in the panel (`SIGHT-07`) | | |
| Another Sighting made Favourite, including an Unfinished Walk's (`JRNL-06`, `OQ-17`) | | |
| Explanation, then the iOS prompt; its exact wording; add-only (`PERM-05`, `PERM-06`) | | |
| "Saved to Photos"; copy dated at capture time; saving again adds a second copy (`JRNL-09`) | | |
| Saved copy's metadata has no GPS section (`PRIV-04`) | | |
| Auto-save on: card says "Also saved to Photos", Photos has the new Sightings, not older ones (`JRNL-10`) | | |
| Access set to None: card line, auto-save turns off, Save to Photos explains with a working Settings link (`PERM-05`) | | |
| Deleting the Favourite falls back to the default (`JRNL-07`) | | |
| A Walked day with every Sighting deleted keeps its leaf placeholder and stays a Walked day (`SIGHT-11`) | | |
| Copies already in Photos stay after deleting (`SIGHT-12`) | | |

## Time zones and the clock

| Check | Observed | Met |
| --- | --- | --- |
| Zones used | | |
| Today status follows the new zone's date (`DAY-05`) | | |
| The earlier Walk keeps its date (`DAY-02`) | | |
| Clock set a day ahead and back: the Walk stays on its date, nothing objects (`DAY-09`) | | |

## Two phones

| Check | Observed | Met |
| --- | --- | --- |
| Concurrent Favourite picks resolve to the most recent on both phones (`SYNC-04`) | | |
| Phone B's auto-save does not save Phone A's Sightings (`JRNL-10`) | | |

## Verdict

M3 confirmed on a real iPhone, or what must change before M4:
