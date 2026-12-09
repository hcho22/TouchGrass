# M6 voice review

- Task: M6-T2, "Voice review of all copy".
- Date: 2026-12-08.
- Scope: every string in `TouchGrass/Resources/Localizable.xcstrings` and `TouchGrass/Resources/InfoPlist.xcstrings`, 382 in all, including the beta measures copy added in M6-T5.
- Against: `VOICE-01` to `VOICE-04` in [the PRD](../prd/v1.md), the "Avoid" lists of [GLOSSARY.md](../../GLOSSARY.md) (section 1 of the PRD), `HON-06` for the Honour Walk copy, and `SIGHT-09` for anything about Lookalikes.

## How the review was done

Each string was read in full, in the context of the screen or notification it appears on (named in its catalog comment and in [FEATURE_MAP.md](../../FEATURE_MAP.md)), and judged on four questions:

1. Is it playful and gently cheeky where the moment allows it (`VOICE-01`)?
2. Does it avoid shaming, guilt about missed dates, any comment on bodies, weight, or fitness, and any comment on a Lookalike's quality (`VOICE-02`)?
3. When it is about permissions, errors, data, or privacy, is it clear first and cheeky second (`VOICE-03`)?
4. Does it use the glossary's terms, capitalised, and none of their "Avoid" synonyms (section 1)?

It was also read as each kind of Walker sees it: one who walks on foot, one whose Walks are Honour Walks because they declared they don't walk on foot, and one whose iPhone cannot record motion.

Two automated checks back the review and keep it true after M6: `StringCatalogTests` fails on any glossary "Avoid" word, an em dash, a lowercase glossary term, a copy literal in a view, or a key used in code but missing from the catalog (`VOICE-04`), and its Honour Walk check fails on any Honour Walk string that mentions walking.

## Findings and fixes

Six strings failed and were fixed in the same change; the table below shows each one's new text.

| Finding | Rule | Fix |
| --- | --- | --- |
| A Completed Honour Walk was told "Ten minutes of walking and a Sighting to prove it", and an Honour Walk without a Sighting "Plenty of walking". A Walker who gets around in a wheelchair was being told about walking they don't do. | `VOICE-02`, `HON-06` | New `finish.honour.completed.body` and `finish.honour.noSighting.body`, chosen for Honour Walks. |
| Home's "Today's Walk is still out there" card asked every Walker for "10 walking minutes", including those whose Walks count elapsed minutes. | `VOICE-02`, `HON-08` | New `home.today.notYet.honour.body`, shown while the next or current Walk is an Honour Walk. |
| `reminder.wilting.2` said "A Walk is all it takes" to revive a Wilting Plant, but only a Completed Walk revives it (`OQ-09`). | `VOICE-03` (a reminder that promises the wrong thing is not clear) | "A Walk and a Sighting are all it takes." |
| `reminder.seed.3` said "A short Walk does it" to make the seed sprout, leaving out the Sighting. | `VOICE-03` | "A short Walk and a Sighting do it." |
| `plant.ahead.none` said a Streak Freeze is earned when the Streak "reaches a multiple of 7", which reads like a maths lesson. | `VOICE-01` | "reaches 7, 14, 21, and so on". |

## Judgement calls that pass

- "Your grass" stands for the Plant in a few playful lines, such as "Your grass is delighted".
  It is the PRD's own voice example ("your grass is getting thirsty", `VOICE-01`), so it is not treated as a synonym the glossary forbids.
- `onboarding.reminder.body` says a reminder is "skipped" on a day already walked.
  "Skip" is an "Avoid" word only as a name for a Streak Freeze, and here it describes a reminder, so it stays.
- "Cover" is used as a verb for what a Streak Freeze does to a date, as the PRD does (`FRZ-05`); it is never used as a noun for a Favourite Sighting, which the glossary forbids.
- `reminder.seed.4` asks "Shoes on?".
  It is about heading out, not about the body or fitness, and it reads the same to a Walker in a wheelchair, so it stays.
- The beta measures copy names "missed dates saved" and "Sightings with a Lookalike" as counts only.
  Neither is framed as a goal, and nothing comments on how many there are (`VOICE-02`, `SIGHT-09`).

## Every string

The verdict "Pass" means the string meets all four questions; a ¶ marks a paragraph break.

| Key | English | Verdict |
| --- | --- | --- |
| `beta.activation.detail` | A Walked day on the date you started or the next one | Pass. |
| `beta.activation.title` | First two dates | Pass. |
| `beta.check.no` | No | Pass. |
| `beta.check.notYet` | Not yet | Pass. |
| `beta.check.yes` | Yes | Pass. |
| `beta.completed.detail` | Out of every Walk that has ended | Pass. |
| `beta.completed.title` | Completed Walks | Pass. |
| `beta.day30.detail` | A Walked day 30 days after the date you started | Pass. |
| `beta.day30.title` | Day 30 | Pass. |
| `beta.day7.detail` | A Walked day 7 days after the date you started | Pass. |
| `beta.day7.title` | Day 7 | Pass. |
| `beta.honour.detail` | Out of your Completed Walks | Pass. |
| `beta.honour.title` | Honour Walks | Pass. |
| `beta.intro` | Thanks for trying the Touch Grass beta! These counts come from your own Walks on this iPhone. Nothing leaves it unless you share the summary below yourself. | Pass: clear first, cheeky second (`VOICE-03`). |
| `beta.lookalikes.detail` | Out of the Sightings in your Journal | Pass. |
| `beta.lookalikes.title` | Sightings with a Lookalike | Pass. |
| `beta.ofTotal` | %1$lld of %2$lld | Pass. |
| `beta.saves.detail` | Covered by a Streak Freeze, out of the missed dates one could have saved | Pass. |
| `beta.saves.title` | Missed dates saved | Pass. |
| `beta.settings.footer` | Only in beta builds. Counts worked out on this iPhone, which you can share if you like. | Pass: clear first, cheeky second (`VOICE-03`). |
| `beta.settings.header` | TestFlight beta | Pass: clear first, cheeky second (`VOICE-03`). |
| `beta.settings.row` | Beta measures | Pass: clear first, cheeky second (`VOICE-03`). |
| `beta.share.button` | Share these counts | Pass: clear first, cheeky second (`VOICE-03`). |
| `beta.share.footer` | Counts only: no Sightings, no Lookalikes, and no dates. You pick where it goes, and nothing is sent until you do. | Pass: clear first, cheeky second (`VOICE-03`). |
| `beta.share.header` | What sharing sends | Pass: clear first, cheeky second (`VOICE-03`). |
| `beta.start.header` | Since you started | Pass. |
| `beta.start.unknown` | This iPhone doesn't know when you started yet. It finds out once your settings arrive from iCloud. | Pass: clear first, cheeky second (`VOICE-03`). |
| `beta.summary.line` | %1$@: %2$@ | Pass. |
| `beta.summary.startUnknown` | Start date not known on this iPhone yet | Pass. |
| `beta.summary.title` | Touch Grass beta measures, version %@ | Pass. |
| `beta.summary.weekDays` | Walked days in those weeks: %lld | Pass. |
| `beta.summary.weeks` | Full weeks with a Walked day: %lld | Pass. |
| `beta.title` | Beta measures | Pass. |
| `beta.walks.header` | Your Walks | Pass. |
| `beta.weekly.detail` | Average over the %lld full week that had a Walked day / Average over the %lld full weeks that had a Walked day | Pass. |
| `beta.weekly.detail.none` | Counted once a full week with a Walked day is over | Pass. |
| `beta.weekly.title` | Walked days per week | Pass. |
| `camera.autoSaveDenied` | Not saved to Photos: access is off, so auto-save is off now. | Pass: clear first, cheeky second (`VOICE-03`). |
| `camera.autoSaveFailed` | Couldn't save a copy to Photos this time. | Pass: clear first, cheeky second (`VOICE-03`). |
| `camera.autoSaved` | Also saved to Photos | Pass: clear first, cheeky second (`VOICE-03`). |
| `camera.close` | Close camera | Pass. |
| `camera.delete` | Delete | Pass. |
| `camera.delete.cancel` | Keep it | Pass. |
| `camera.delete.confirm` | Delete Sighting | Pass. |
| `camera.delete.message` | Once it's deleted, it's gone for good. | Pass. |
| `camera.delete.title` | Delete this Sighting? | Pass. |
| `camera.denied.body` | A Completed Walk needs at least one Sighting, and Sightings come from the camera. In Settings, turn on Camera for Touch Grass. ¶ Your Walk keeps counting in the meantime. | Pass: clear first, cheeky second (`VOICE-03`). |
| `camera.denied.title` | Camera access is off | Pass: clear first, cheeky second (`VOICE-03`). |
| `camera.done` | Done | Pass. |
| `camera.explain.body` | A Sighting is a photo you take in Touch Grass during a Walk. The camera is on only while this screen is open, and Touch Grass never looks in your photo library. ¶ iOS will ask you next. | Pass: clear first, cheeky second (`VOICE-03`). |
| `camera.explain.title` | Sightings come from the camera | Pass: clear first, cheeky second (`VOICE-03`). |
| `camera.photo.accessibility` | Sighting taken at %@ | Pass. |
| `camera.saveFailed` | That Sighting couldn't be saved. Try again. | Pass: clear first, cheeky second (`VOICE-03`). |
| `camera.saved` | Sighting saved | Pass. |
| `camera.shutter` | Take a Sighting | Pass. |
| `camera.unavailable` | The camera isn't available right now. Your Walk keeps counting. | Pass: clear first, cheeky second (`VOICE-03`). |
| `common.cancel` | Cancel | Pass. |
| `common.close` | Close | Pass. |
| `common.continue` | Continue | Pass. |
| `common.notNow` | Not now | Pass. |
| `common.openSettings` | Open Settings | Pass. |
| `delete.body` | This removes every Walk, Sighting, Streak Freeze, your Plant, and your settings from this iPhone and from your iCloud, so your other iPhones lose them too. Copies you saved to Photos stay there. It can't be undone. | Pass: clear first, cheeky second (`VOICE-03`). |
| `delete.confirm` | Delete everything | Pass: clear first, cheeky second (`VOICE-03`). |
| `delete.failed` | Something went wrong and nothing was deleted. Try again in a moment. | Pass: clear first, cheeky second (`VOICE-03`). |
| `delete.prompt` | Type “%@” to confirm | Pass: clear first, cheeky second (`VOICE-03`). |
| `delete.title` | Delete everything? | Pass: clear first, cheeky second (`VOICE-03`). |
| `error.storage.body` | Your Walks are stored on this iPhone, and something stopped Touch Grass from reading them. Restarting the app or the iPhone usually fixes it. | Pass: clear first, cheeky second (`VOICE-03`). |
| `error.storage.title` | Touch Grass couldn't open its storage | Pass: clear first, cheeky second (`VOICE-03`). |
| `finish.autoEnded` | This Walk ended itself at %1$@ after about %2$lld minutes without walking. | Pass: playful, no shame or guilt about missed dates or Unfinished Walks (`VOICE-01`, `VOICE-02`). |
| `finish.bonus.date` | %@ was already a Walked day, so this Walk is a bonus for your Journal. | Pass: playful, no shame or guilt about missed dates or Unfinished Walks (`VOICE-01`, `VOICE-02`). |
| `finish.bonus.today` | Today was already a Walked day, so this Walk is a bonus for your Journal. | Pass: playful, no shame or guilt about missed dates or Unfinished Walks (`VOICE-01`, `VOICE-02`). |
| `finish.completed.body` | Ten minutes of walking and a Sighting to prove it. Your grass is delighted. | Pass: playful, no shame or guilt about missed dates or Unfinished Walks (`VOICE-01`, `VOICE-02`). |
| `finish.completed.title` | Completed Walk! | Pass: playful, no shame or guilt about missed dates or Unfinished Walks (`VOICE-01`, `VOICE-02`). |
| `finish.freezeEarned` | You earned a Streak Freeze: your Streak reached %lld. | Pass: playful, no shame or guilt about missed dates or Unfinished Walks (`VOICE-01`, `VOICE-02`). |
| `finish.freezeNotKept` | Your Streak reached %lld, but you already hold 2 Streak Freezes, so this one couldn't be kept. | Pass: playful, no shame or guilt about missed dates or Unfinished Walks (`VOICE-01`, `VOICE-02`). |
| `finish.freezeReturned` | The Streak Freeze covering this date wasn't needed, so it came back to you. | Pass: playful, no shame or guilt about missed dates or Unfinished Walks (`VOICE-01`, `VOICE-02`). |
| `finish.freezeReturnedNotKept` | The Streak Freeze covering this date wasn't needed, but you already hold 2, so it couldn't be kept. | Pass: playful, no shame or guilt about missed dates or Unfinished Walks (`VOICE-01`, `VOICE-02`). |
| `finish.home` | Back to Home | Pass: playful, no shame or guilt about missed dates or Unfinished Walks (`VOICE-01`, `VOICE-02`). |
| `finish.honour.completed.body` | Ten minutes out and a Sighting to prove it. Your grass is delighted. | New: a Completed Honour Walk was told "Ten minutes of walking". |
| `finish.honour.noSighting.body` | Plenty of minutes, but a Walk needs a Sighting to count. Next time, take one of anything that catches your eye. | New: an Honour Walk without a Sighting was told "Plenty of walking". |
| `finish.honour.short.body` | You got %1$lld of %2$lld minutes in. Try again whenever you're ready. Your grass isn't going anywhere. | Pass: playful, no shame or guilt about missed dates or Unfinished Walks (`VOICE-01`, `VOICE-02`). |
| `finish.honour.timeLimit` | This Walk ended itself at %1$@, %2$lld hours after it started. | Pass: playful, no shame or guilt about missed dates or Unfinished Walks (`VOICE-01`, `VOICE-02`). |
| `finish.newStage.ancientTree` | %@ is an ancient tree now. Magnificent. | Pass: playful, no shame or guilt about missed dates or Unfinished Walks (`VOICE-01`, `VOICE-02`). |
| `finish.newStage.floweringTree` | %@ is flowering! | Pass: playful, no shame or guilt about missed dates or Unfinished Walks (`VOICE-01`, `VOICE-02`). |
| `finish.newStage.grassTuft` | %@ grew into a grass tuft! | Pass: playful, no shame or guilt about missed dates or Unfinished Walks (`VOICE-01`, `VOICE-02`). |
| `finish.newStage.sapling` | %@ is a sapling now! | Pass: playful, no shame or guilt about missed dates or Unfinished Walks (`VOICE-01`, `VOICE-02`). |
| `finish.newStage.seedling` | %@ is a seedling now! | Pass: playful, no shame or guilt about missed dates or Unfinished Walks (`VOICE-01`, `VOICE-02`). |
| `finish.newStage.sprout` | %@ sprouted! | Pass: playful, no shame or guilt about missed dates or Unfinished Walks (`VOICE-01`, `VOICE-02`). |
| `finish.newStage.tree` | %@ is a proper tree now! | Pass: playful, no shame or guilt about missed dates or Unfinished Walks (`VOICE-01`, `VOICE-02`). |
| `finish.newStage.youngTree` | %@ is a young tree now! | Pass: playful, no shame or guilt about missed dates or Unfinished Walks (`VOICE-01`, `VOICE-02`). |
| `finish.noSighting.body` | Plenty of walking, but a Walk needs a Sighting to count. Next time, take one of anything that catches your eye. | Pass: playful, no shame or guilt about missed dates or Unfinished Walks (`VOICE-01`, `VOICE-02`). |
| `finish.noSighting.title` | Unfinished Walk | Pass: playful, no shame or guilt about missed dates or Unfinished Walks (`VOICE-01`, `VOICE-02`). |
| `finish.short.body` | You got %1$lld of %2$lld walking minutes in. Try again whenever you're ready. Your grass isn't going anywhere. | Pass: playful, no shame or guilt about missed dates or Unfinished Walks (`VOICE-01`, `VOICE-02`). |
| `finish.short.sightingKept` | Your Sighting is kept in the Journal. | Pass: playful, no shame or guilt about missed dates or Unfinished Walks (`VOICE-01`, `VOICE-02`). |
| `finish.short.sightingsKept` | Your Sightings are kept in the Journal. | Pass: playful, no shame or guilt about missed dates or Unfinished Walks (`VOICE-01`, `VOICE-02`). |
| `finish.short.title` | Unfinished Walk | Pass: playful, no shame or guilt about missed dates or Unfinished Walks (`VOICE-01`, `VOICE-02`). |
| `finish.stat.growth` | Growth | Pass: playful, no shame or guilt about missed dates or Unfinished Walks (`VOICE-01`, `VOICE-02`). |
| `finish.stat.honourMinutes` | Minutes | Pass: playful, no shame or guilt about missed dates or Unfinished Walks (`VOICE-01`, `VOICE-02`). |
| `finish.stat.sightings` | Sightings | Pass: playful, no shame or guilt about missed dates or Unfinished Walks (`VOICE-01`, `VOICE-02`). |
| `finish.stat.streak` | Streak | Pass: playful, no shame or guilt about missed dates or Unfinished Walks (`VOICE-01`, `VOICE-02`). |
| `finish.stat.walkingMinutes` | Walking minutes | Pass: playful, no shame or guilt about missed dates or Unfinished Walks (`VOICE-01`, `VOICE-02`). |
| `firstLaunch.checking.body` | Hang tight, this takes a few seconds at most. | Pass. |
| `firstLaunch.checking.title` | Looking for your Walks in iCloud | Pass. |
| `firstLaunch.continue` | Let's go | Pass. |
| `firstLaunch.stat.sightings` | Sightings | Pass. |
| `firstLaunch.stat.walks` | Walks | Pass. |
| `firstLaunch.welcomeBack.body` | Your Journal is on its way back from iCloud. Photos keep arriving in the background, so some may show up a little later. | Pass. |
| `firstLaunch.welcomeBack.title` | Welcome back! | Pass. |
| `freeze.confirm.advance` | You can take it back until that date begins, and if you walk that date anyway, it comes back to you. | Pass: playful, no shame or guilt about missed dates or Unfinished Walks (`VOICE-01`, `VOICE-02`). |
| `freeze.confirm.lastOne` | It's the last Streak Freeze you hold for now. | Pass: playful, no shame or guilt about missed dates or Unfinished Walks (`VOICE-01`, `VOICE-02`). |
| `freeze.confirm.left` | You'll hold %lld Streak Freeze afterwards. / You'll hold %lld Streak Freezes afterwards. | Pass: playful, no shame or guilt about missed dates or Unfinished Walks (`VOICE-01`, `VOICE-02`). |
| `freeze.confirm.missed` | It stays part of your Streak without adding to it, and your Plant stops wilting. | Pass: playful, no shame or guilt about missed dates or Unfinished Walks (`VOICE-01`, `VOICE-02`). |
| `freeze.confirm.title` | Cover %@ with a Streak Freeze? | Pass: playful, no shame or guilt about missed dates or Unfinished Walks (`VOICE-01`, `VOICE-02`). |
| `freeze.spend` | Spend a Streak Freeze | Pass: playful, no shame or guilt about missed dates or Unfinished Walks (`VOICE-01`, `VOICE-02`). |
| `freeze.takeBack.body` | It comes back to you, and the date is no longer covered. | Pass: playful, no shame or guilt about missed dates or Unfinished Walks (`VOICE-01`, `VOICE-02`). |
| `freeze.takeBack.bodyFull` | You already hold 2 Streak Freezes, so this one won't be kept, and the date is no longer covered. | Pass: playful, no shame or guilt about missed dates or Unfinished Walks (`VOICE-01`, `VOICE-02`). |
| `freeze.takeBack.confirm` | Take it back | Pass: playful, no shame or guilt about missed dates or Unfinished Walks (`VOICE-01`, `VOICE-02`). |
| `freeze.takeBack.title` | Take back the Streak Freeze on %@? | Pass: playful, no shame or guilt about missed dates or Unfinished Walks (`VOICE-01`, `VOICE-02`). |
| `home.backToWalk` | Back to your Walk | Pass. |
| `home.freezeBanner.body.date` | %1$@ went by without a Walk. Spend a Streak Freeze on it before the end of %2$@ and your Streak carries on. | Pass: playful, no shame or guilt about missed dates or Unfinished Walks (`VOICE-01`, `VOICE-02`). |
| `home.freezeBanner.body.today` | %@ went by without a Walk. Spend a Streak Freeze on it before the end of today and your Streak carries on. | Pass: playful, no shame or guilt about missed dates or Unfinished Walks (`VOICE-01`, `VOICE-02`). |
| `home.freezeBanner.title` | %@ can still be covered | Pass: playful, no shame or guilt about missed dates or Unfinished Walks (`VOICE-01`, `VOICE-02`). |
| `home.journal` | Journal | Pass. |
| `home.settings` | Settings | Pass. |
| `home.start` | Start a Walk | Pass. |
| `home.syncNotice.body` | Your Walks and Sightings are safe on this iPhone, but they stay here until sync is back. | Pass: clear first, cheeky second (`VOICE-03`). |
| `home.syncNotice.details` | See why | Pass: clear first, cheeky second (`VOICE-03`). |
| `home.syncNotice.dismiss` | Got it | Pass: clear first, cheeky second (`VOICE-03`). |
| `home.syncNotice.title` | iCloud sync is off | Pass: clear first, cheeky second (`VOICE-03`). |
| `home.today.notYet.body` | %lld walking minutes and one Sighting make today a Walked day. | Pass. |
| `home.today.notYet.honour.body` | %lld minutes and one Sighting make today a Walked day. | New: Home no longer asks a Walker whose Walks are Honour Walks for "walking minutes". |
| `home.today.notYet.title` | Today's Walk is still out there | Pass. |
| `home.today.walked.body` | Grass: touched. Another Walk today is a bonus for your Journal. | Pass. |
| `home.today.walked.title` | Today is a Walked day | Pass. |
| `home.undone.body` | More Streak Freezes were spent across your iPhones than you held, so %@ is no longer covered. | Pass: clear first, cheeky second (`VOICE-03`). |
| `home.undone.dismiss` | Got it | Pass: clear first, cheeky second (`VOICE-03`). |
| `home.undone.title` | A Streak Freeze didn't stick | Pass: clear first, cheeky second (`VOICE-03`). |
| `home.walkCountsFor.body` | It started before midnight, so it belongs to %@. Today still gets its own Walk. | Pass. |
| `home.walkCountsFor.title` | This Walk counts for %@ | Pass. |
| `home.walkInProgress` | %lld walking minute so far / %lld walking minutes so far | Pass. |
| `journal.completedWalk` | Completed Walk | Pass. |
| `journal.covered` | Covered by a Streak Freeze | Pass. |
| `journal.covered.body` | A Streak Freeze kept your Streak going on this date. | Pass. |
| `journal.empty.body` | Every Sighting you take on a Walk lands here. Head out and spot something odd along the way. | Pass. |
| `journal.empty.start` | Start a Walk | Pass. |
| `journal.empty.title` | Your Journal is waiting | Pass. |
| `journal.favourite.accessibility` | Favourite Sighting: %@ | Pass. |
| `journal.favourite.accessibility.noLookalike` | Favourite Sighting, no Lookalike | Pass. |
| `journal.favouriteBadge` | Favourite | Pass. |
| `journal.grid.empty` | No Sightings yet. They land here as soon as you take one on a Walk. | Pass. |
| `journal.honourWalk` | Honour Walk | Pass. |
| `journal.mode.calendar` | Calendar | Pass. |
| `journal.mode.grid` | All Sightings | Pass. |
| `journal.mode.label` | Journal view | Pass. |
| `journal.nextMonth` | Next month | Pass. |
| `journal.noLookalike` | No Lookalike yet | Pass. |
| `journal.noSightingsLeft` | no Sightings left | Pass. |
| `journal.noSightingsLeft.body` | Every Sighting from this date was deleted, but it's still a Walked day. The leaf keeps its spot. | Pass. |
| `journal.notWalkedDay` | Not a Walked day | Pass. |
| `journal.nothingOnDate` | No Walks on this date. | Pass. |
| `journal.nothingYetToday` | Nothing here yet today. Start a Walk from Home and this square gets a photo. | Pass. |
| `journal.onlyUnfinished` | Unfinished Walks only, not a Walked day | Pass: playful, no shame or guilt about missed dates or Unfinished Walks (`VOICE-01`, `VOICE-02`). |
| `journal.openDay` | See this date's Sightings | Pass. |
| `journal.openDay.hint` | Shows every Sighting from this date | Pass. |
| `journal.photoPending` | Photo still on its way from iCloud | Pass. |
| `journal.previousMonth` | Previous month | Pass. |
| `journal.sighting.accessibility` | Sighting taken %@ | Pass. |
| `journal.title` | Journal | Pass. |
| `journal.today` | Today | Pass. |
| `journal.unfinished.body` | Not a Walked day: the Walks here ended as Unfinished Walks. Their Sightings are kept all the same. | Pass: playful, no shame or guilt about missed dates or Unfinished Walks (`VOICE-01`, `VOICE-02`). |
| `journal.unfinishedWalk` | Unfinished Walk | Pass: playful, no shame or guilt about missed dates or Unfinished Walks (`VOICE-01`, `VOICE-02`). |
| `journal.walk.heading` | Walk at %@ | Pass. |
| `journal.walk.honourMinutes` | %lld minute / %lld minutes | Pass. |
| `journal.walk.minutes` | %lld walking minute / %lld walking minutes | Pass. |
| `journal.walkInProgress` | Walk in progress | Pass. |
| `journal.walkWithoutSightings.body` | A Walk happened here, but no Sightings came home from it. | Pass. |
| `journal.walkedDay` | Walked day | Pass. |
| `motion.denied.body` | Touch Grass counts walking minutes from your iPhone's motion data, so a Walk can't start without it. ¶ In Settings, turn on Motion & Fitness for Touch Grass. If Fitness Tracking is off under Privacy & Security > Motion & Fitness, turn that on too. | Pass: clear first, cheeky second (`VOICE-03`). |
| `motion.denied.title` | Motion access is off | Pass: clear first, cheeky second (`VOICE-03`). |
| `motion.explain.body` | Your iPhone's motion sensors tell Touch Grass when you're walking, so only real walking minutes count toward your Walk. Touch Grass never uses your location. ¶ iOS will ask you next. | Pass: clear first, cheeky second (`VOICE-03`). |
| `motion.explain.title` | Touch Grass counts real walking | Pass: clear first, cheeky second (`VOICE-03`). |
| `motion.restricted.body` | Touch Grass counts walking minutes from your iPhone's motion data, and this iPhone isn't sharing it right now. ¶ Check that Fitness Tracking is on under Settings > Privacy & Security > Motion & Fitness. If Screen Time or an organisation manages this iPhone, they can allow it there. | Pass: clear first, cheeky second (`VOICE-03`). |
| `onboarding.back` | Back | Pass. |
| `onboarding.bar.minutes.body` | Short stops for crossings and photos are fine. | Pass. |
| `onboarding.bar.minutes.title` | At least %lld minutes of walking | Pass. |
| `onboarding.bar.sighting.body` | A photo of something you spot along the way, taken in the app. | Pass. |
| `onboarding.bar.sighting.title` | At least one Sighting | Pass. |
| `onboarding.bar.walk.body` | Start it in the app, whenever suits you. | Pass. |
| `onboarding.bar.walk.title` | One Walk | Pass. |
| `onboarding.name.body` | It starts as a seed and grows every day you walk. You can rename it in Settings any time. | Pass. |
| `onboarding.name.hint` | Up to %lld characters. | Pass. |
| `onboarding.name.hint.invalid` | Your Plant needs a name of 1 to %lld characters. | Pass. |
| `onboarding.name.label` | Plant name | Pass. |
| `onboarding.name.placeholder` | Plant name | Pass. |
| `onboarding.name.title` | Name your Plant | Pass. |
| `onboarding.ready.back` | %@ is right where you left it. | Pass. |
| `onboarding.ready.permissions.body` | Touch Grass asks for motion access when you first tap Start, and for the camera when you take your first Sighting. | Pass: clear first, cheeky second (`VOICE-03`). |
| `onboarding.ready.permissions.title` | Motion and camera come later | Pass: clear first, cheeky second (`VOICE-03`). |
| `onboarding.ready.remindersOff.body` | Everything else works. You can turn reminders on in Settings whenever you like. | Pass. |
| `onboarding.ready.remindersOff.title` | Reminders are off for now | Pass. |
| `onboarding.ready.seed` | %@ is a seed for now. Your first Completed Walk makes it sprout. | Pass. |
| `onboarding.ready.start` | Let's go | Pass. |
| `onboarding.ready.title` | You're all set | Pass. |
| `onboarding.reminder.body` | One reminder a day at this time, skipped once that day's Walk is done. Next, iOS asks if Touch Grass may send it. | Pass: clear first, cheeky second (`VOICE-03`). |
| `onboarding.reminder.title` | When should we nudge you? | Pass. |
| `onboarding.saveFailed` | That didn't save. Try again in a moment. | Pass: clear first, cheeky second (`VOICE-03`). |
| `onboarding.suggestion.1` | Fern | Pass. |
| `onboarding.suggestion.2` | Basil | Pass. |
| `onboarding.suggestion.3` | Clover | Pass. |
| `onboarding.suggestion.4` | Moss | Pass. |
| `onboarding.suggestion.5` | Sprout | Pass. |
| `onboarding.suggestion.6` | Juniper | Pass. |
| `onboarding.suggestion.7` | Pip | Pass. |
| `onboarding.suggestion.8` | Sage | Pass. |
| `onboarding.welcome.body` | One small thing a day gets you outside: | Pass. |
| `onboarding.welcome.grow` | Do it every day and your Plant grows with you. | Pass. |
| `onboarding.welcome.title` | Welcome to Touch Grass | Pass. |
| `onboarding.welcomeBack.noPlant` | Your Walks are on their way back. | Pass. |
| `onboarding.welcomeBack.plant` | %1$@ made it back, still a %2$@. | Pass. |
| `onboarding.welcomeBack.seed` | %@ made it back, still a seed. | Pass. |
| `photos.autoSaveDenied.body` | Auto-save is off because Touch Grass can't add to your photo library. Allow Photos access for Touch Grass in Settings, then turn auto-save back on. Your Sightings are safe in your Journal either way. | Pass: clear first, cheeky second (`VOICE-03`). |
| `photos.denied.body` | Touch Grass can't add this copy to your photo library. To save Sightings there, allow Photos access for Touch Grass in Settings. Your Sightings are safe in your Journal either way. | Pass: clear first, cheeky second (`VOICE-03`). |
| `photos.denied.title` | Photos access is off | Pass: clear first, cheeky second (`VOICE-03`). |
| `photos.explain.body` | Next, iOS asks whether Touch Grass may add photos to your library. It can only add copies there: it never sees the photos you already have, and your Sightings stay in your Journal either way. | Pass: clear first, cheeky second (`VOICE-03`). |
| `photos.explain.title` | Save Sightings to Photos | Pass: clear first, cheeky second (`VOICE-03`). |
| `plant.ahead.cover` | Cover | Pass. |
| `plant.ahead.cover.accessibility` | Cover %@ with a Streak Freeze | Pass. |
| `plant.ahead.covered` | Covered | Pass. |
| `plant.ahead.footer` | Spend a Streak Freeze on today or any of the next 6 dates. You can take it back until that date begins, and if you walk that date anyway, it comes back to you. | Pass. |
| `plant.ahead.header` | Cover a date ahead | Pass. |
| `plant.ahead.none` | You earn a Streak Freeze each time your Streak reaches 7, 14, 21, and so on. Hold one to cover a date ahead. | Changed: "a multiple of 7" read like a maths lesson; now "7, 14, 21, and so on". |
| `plant.ahead.takeBack` | Take back | Pass. |
| `plant.ahead.takeBack.accessibility` | Take back the Streak Freeze on %@ | Pass. |
| `plant.ancient.body` | No more Growth Stages to reach. Growth keeps counting, and the ancient tree dresses for the season. | Pass. |
| `plant.art.accessibility` | %1$@, %2$@ | Pass. |
| `plant.art.accessibility.wilting` | %1$@, %2$@, Wilting | Pass. |
| `plant.defaultName` | Your Plant | Pass. |
| `plant.freezes` | Streak Freezes | Pass. |
| `plant.freezes.accessibility` | %lld Streak Freeze held, of 2 at most / %lld Streak Freezes held, of 2 at most | Pass. |
| `plant.growth` | Growth | Pass. |
| `plant.longestStreak` | Longest Streak | Pass. |
| `plant.moreGrowth` | %lld more Growth / %lld more Growth | Pass. |
| `plant.next` | Next: %@ | Pass. |
| `plant.open.hint` | Opens the Plant screen. | Pass. |
| `plant.season.autumn` | Autumn | Pass. |
| `plant.season.spring` | Spring | Pass. |
| `plant.season.summer` | Summer | Pass. |
| `plant.season.winter` | Winter | Pass. |
| `plant.seasonalLook` | %@ look | Pass. |
| `plant.seed.body` | Your first Completed Walk makes it sprout. | Pass. |
| `plant.stage.ancientTree` | ancient tree | Pass. |
| `plant.stage.floweringTree` | flowering tree | Pass. |
| `plant.stage.grassTuft` | grass tuft | Pass. |
| `plant.stage.sapling` | sapling | Pass. |
| `plant.stage.seed` | seed | Pass. |
| `plant.stage.seedling` | seedling | Pass. |
| `plant.stage.sprout` | sprout | Pass. |
| `plant.stage.tree` | tree | Pass. |
| `plant.stage.youngTree` | young tree | Pass. |
| `plant.streak` | Streak | Pass. |
| `plant.title` | Plant | Pass. |
| `plant.wilting` | Wilting | Pass: playful, no shame or guilt about missed dates or Unfinished Walks (`VOICE-01`, `VOICE-02`). |
| `plant.wilting.body` | %@ is a little droopy. One Completed Walk perks it right back up. | Pass: playful, no shame or guilt about missed dates or Unfinished Walks (`VOICE-01`, `VOICE-02`). |
| `reminder.growing.1` | %@ is getting thirsty. A Walk and a Sighting would hit the spot. | Pass: playful, no shame or guilt about missed dates or Unfinished Walks (`VOICE-01`, `VOICE-02`). |
| `reminder.growing.2` | %@ says the outside is still there. Go check? | Pass: playful, no shame or guilt about missed dates or Unfinished Walks (`VOICE-01`, `VOICE-02`). |
| `reminder.growing.3` | Ten minutes of fresh air, one Sighting, one happy %@. | Pass: playful, no shame or guilt about missed dates or Unfinished Walks (`VOICE-01`, `VOICE-02`). |
| `reminder.growing.4` | %@ heard there are clouds shaped like things today. Go find one. | Pass: playful, no shame or guilt about missed dates or Unfinished Walks (`VOICE-01`, `VOICE-02`). |
| `reminder.growing.5` | Your desk will wait. %@ is rooting for a Walk. | Pass: playful, no shame or guilt about missed dates or Unfinished Walks (`VOICE-01`, `VOICE-02`). |
| `reminder.growing.6` | %@ is stretching towards the sun. Join it for ten minutes? | Pass: playful, no shame or guilt about missed dates or Unfinished Walks (`VOICE-01`, `VOICE-02`). |
| `reminder.growing.7` | Quick one: a Walk, a Sighting, and %@ grows a little. | Pass: playful, no shame or guilt about missed dates or Unfinished Walks (`VOICE-01`, `VOICE-02`). |
| `reminder.growing.8` | %@ would like a postcard from outside. A Sighting counts. | Pass: playful, no shame or guilt about missed dates or Unfinished Walks (`VOICE-01`, `VOICE-02`). |
| `reminder.miss.date.1` | %1$@ can still be covered: spend a Streak Freeze by the end of %2$@ to keep %3$@'s Streak going. | Pass: playful, no shame or guilt about missed dates or Unfinished Walks (`VOICE-01`, `VOICE-02`). |
| `reminder.miss.date.2` | A Streak Freeze can still cover %1$@ until the end of %2$@. %3$@ says thanks in advance. | Pass: playful, no shame or guilt about missed dates or Unfinished Walks (`VOICE-01`, `VOICE-02`). |
| `reminder.miss.today.1` | %1$@ can still be covered: spend a Streak Freeze before midnight tonight to keep %2$@'s Streak going. | Pass: playful, no shame or guilt about missed dates or Unfinished Walks (`VOICE-01`, `VOICE-02`). |
| `reminder.miss.today.2` | Good news: a Streak Freeze can still cover %1$@ until midnight tonight. %2$@ says thanks in advance. | Pass: playful, no shame or guilt about missed dates or Unfinished Walks (`VOICE-01`, `VOICE-02`). |
| `reminder.nudge.body` | Take a photo of something fun so this Walk can count. Any Sighting will do. | Pass: playful, no shame or guilt about missed dates or Unfinished Walks (`VOICE-01`, `VOICE-02`). |
| `reminder.nudge.title` | No Sighting yet | Pass: playful, no shame or guilt about missed dates or Unfinished Walks (`VOICE-01`, `VOICE-02`). |
| `reminder.seed.1` | %@ is a seed with big plans. One Walk and one Sighting and it sprouts. | Pass: playful, no shame or guilt about missed dates or Unfinished Walks (`VOICE-01`, `VOICE-02`). |
| `reminder.seed.2` | %@ is waiting in the soil. Ten minutes outside should wake it up. | Pass: playful, no shame or guilt about missed dates or Unfinished Walks (`VOICE-01`, `VOICE-02`). |
| `reminder.seed.3` | Psst. %@ would love to see daylight. A short Walk and a Sighting do it. | Changed: "A short Walk does it" left out the Sighting a Walked day needs. |
| `reminder.seed.4` | %@ is ready to sprout the moment you are. Shoes on? | Pass: playful, no shame or guilt about missed dates or Unfinished Walks (`VOICE-01`, `VOICE-02`). |
| `reminder.title` | Time to touch grass | Pass: playful, no shame or guilt about missed dates or Unfinished Walks (`VOICE-01`, `VOICE-02`). |
| `reminder.title.miss` | A Streak Freeze can still save the day | Pass: playful, no shame or guilt about missed dates or Unfinished Walks (`VOICE-01`, `VOICE-02`). |
| `reminder.title.wilting` | A little drink, maybe? | Pass: playful, no shame or guilt about missed dates or Unfinished Walks (`VOICE-01`, `VOICE-02`). |
| `reminder.wilting.1` | %@ is drooping a bit. One Completed Walk perks it right back up. | Pass: playful, no shame or guilt about missed dates or Unfinished Walks (`VOICE-01`, `VOICE-02`). |
| `reminder.wilting.2` | %@ is a little floppy today. A Walk and a Sighting are all it takes. | Changed: "A Walk is all it takes" promised that any Walk revives the Plant; only a Completed Walk does (`OQ-09`). |
| `reminder.wilting.3` | No harm done: a Walk and a Sighting and %@ stands tall again. | Pass: playful, no shame or guilt about missed dates or Unfinished Walks (`VOICE-01`, `VOICE-02`). |
| `reminder.wilting.4` | %@ could use some sunshine. Ten minutes and it's back on its feet. | Pass: playful, no shame or guilt about missed dates or Unfinished Walks (`VOICE-01`, `VOICE-02`). |
| `settings.about.header` | Privacy and about | Pass. |
| `settings.autoSave.body` | Adds each new Sighting to your photo library right after you take it. | Pass: clear first, cheeky second (`VOICE-03`). |
| `settings.autoSave.footer` | Only Sightings taken on this iPhone after you turn it on are saved. Touch Grass only ever adds to your photo library and never looks at it. | Pass: clear first, cheeky second (`VOICE-03`). |
| `settings.autoSave.title` | Auto-save Sightings to Photos | Pass: clear first, cheeky second (`VOICE-03`). |
| `settings.declaration.footer` | For Walkers who get around without walking, for example in a wheelchair. While it's on, each new Walk counts %lld minutes of elapsed time instead of walking motion, and shows the Honour Walk mark. Walks you've already taken stay as they are. | Pass: clear first, cheeky second (`VOICE-03`). |
| `settings.declaration.title` | I don't walk on foot | Pass: clear first, cheeky second (`VOICE-03`). |
| `settings.deleteAll` | Delete all data | Pass: clear first, cheeky second (`VOICE-03`). |
| `settings.deleteAll.footer` | Removes every Walk, Sighting, Streak Freeze, your Plant, and your settings from this iPhone and from your iCloud, then starts Touch Grass over. | Pass: clear first, cheeky second (`VOICE-03`). |
| `settings.icloud.footer` | Touch Grass keeps your data in your own private iCloud. Nobody else can see it, us included. | Pass: clear first, cheeky second (`VOICE-03`). |
| `settings.icloud.header` | iCloud sync | Pass: clear first, cheeky second (`VOICE-03`). |
| `settings.notificationsOff.body` | Touch Grass can't send your daily reminder while notifications are off for it. ¶ In Settings, open Notifications and turn on Allow Notifications. Everything else works either way. | Pass: clear first, cheeky second (`VOICE-03`). |
| `settings.notificationsOff.title` | Notifications are off | Pass: clear first, cheeky second (`VOICE-03`). |
| `settings.permission.camera` | Camera | Pass: clear first, cheeky second (`VOICE-03`). |
| `settings.permission.denied` | Off: turn it on in Settings | Pass: clear first, cheeky second (`VOICE-03`). |
| `settings.permission.granted` | Allowed | Pass: clear first, cheeky second (`VOICE-03`). |
| `settings.permission.motion` | Motion & Fitness | Pass: clear first, cheeky second (`VOICE-03`). |
| `settings.permission.notAsked.camera` | Asked when you take your first Sighting | Pass: clear first, cheeky second (`VOICE-03`). |
| `settings.permission.notAsked.motion` | Asked when you first tap Start | Pass: clear first, cheeky second (`VOICE-03`). |
| `settings.permission.notAsked.notifications` | Asked when you turn the reminder on | Pass: clear first, cheeky second (`VOICE-03`). |
| `settings.permission.notAsked.photos` | Asked the first time you save to Photos | Pass: clear first, cheeky second (`VOICE-03`). |
| `settings.permission.notifications` | Notifications | Pass: clear first, cheeky second (`VOICE-03`). |
| `settings.permission.photos` | Adding to Photos | Pass: clear first, cheeky second (`VOICE-03`). |
| `settings.permission.unavailable` | Not available on this iPhone, so Walks count elapsed time | Pass: clear first, cheeky second (`VOICE-03`). |
| `settings.permissions.footer` | Touch Grass asks for each one only when it needs it, and never asks for your location. | Pass: clear first, cheeky second (`VOICE-03`). |
| `settings.permissions.header` | Permissions | Pass: clear first, cheeky second (`VOICE-03`). |
| `settings.plant.header` | Plant | Pass. |
| `settings.plant.name` | Name | Pass. |
| `settings.privacy.body` | Your Walks, Sightings, and Plant live on this iPhone and in your own private iCloud, and nowhere else. Touch Grass has no accounts, no ads, and no tracking, never uses your location, and never looks at what's in your photos. | Pass: clear first, cheeky second (`VOICE-03`). |
| `settings.reminder.body` | One nudge a day, unless that day's Walk is already done. | Pass. |
| `settings.reminder.deniedFooter` | Notifications are off for Touch Grass, so reminders are off too. Turn them on in Settings to get your daily nudge. | Pass: clear first, cheeky second (`VOICE-03`). |
| `settings.reminder.footer` | The time follows your iPhone's clock wherever you are, and is the same on all your iPhones. | Pass. |
| `settings.reminder.header` | Daily reminder | Pass. |
| `settings.reminder.time` | Time | Pass. |
| `settings.reminder.title` | Remind me to walk | Pass. |
| `settings.rename.save` | Save | Pass. |
| `settings.rename.title` | Rename your Plant | Pass. |
| `settings.sightings.header` | Sightings | Pass. |
| `settings.title` | Settings | Pass. |
| `settings.version` | Version | Pass. |
| `settings.version.value` | %1$@ (%2$@) | Pass. |
| `settings.walking.header` | Walking | Pass. |
| `sighting.belongsTo` | From a Walk on %@ | Pass. |
| `sighting.capturedAt` | Taken %@ | Pass. |
| `sighting.isFavourite` | Favourite Sighting | Pass. |
| `sighting.lookalike.label` | What does it look like? | Pass. |
| `sighting.makeFavourite` | Make Favourite | Pass. |
| `sighting.saveToPhotos` | Save to Photos | Pass. |
| `sighting.saveToPhotosFailed` | Couldn't save to Photos. Try again in a moment. | Pass: clear first, cheeky second (`VOICE-03`). |
| `sighting.savedToPhotos` | Saved to Photos | Pass. |
| `sighting.title` | Sighting | Pass. |
| `sync.active.body` | Your Walks and Sightings are kept in your private iCloud, so any iPhone signed in to it has them too. | Pass: clear first, cheeky second (`VOICE-03`). |
| `sync.checking.body` | This only takes a moment. | Pass: clear first, cheeky second (`VOICE-03`). |
| `sync.checking.title` | Checking iCloud | Pass: clear first, cheeky second (`VOICE-03`). |
| `sync.lastSynced` | Last synced %@ | Pass: clear first, cheeky second (`VOICE-03`). |
| `sync.noAccount.body` | Your data stays on this iPhone only. To sync it, sign in to iCloud in the Settings app and make sure iCloud is on for Touch Grass. | Pass: clear first, cheeky second (`VOICE-03`). |
| `sync.noAccount.title` | iCloud is signed out or turned off for Touch Grass | Pass: clear first, cheeky second (`VOICE-03`). |
| `sync.notConfigured.body` | Your data stays on this iPhone only. | Pass: clear first, cheeky second (`VOICE-03`). |
| `sync.notConfigured.title` | iCloud sync isn't set up in this build | Pass: clear first, cheeky second (`VOICE-03`). |
| `sync.restricted.body` | Screen Time or device management keeps Touch Grass away from iCloud, so your data stays on this iPhone only. | Pass: clear first, cheeky second (`VOICE-03`). |
| `sync.restricted.title` | iCloud is restricted on this iPhone | Pass: clear first, cheeky second (`VOICE-03`). |
| `sync.storageFull.body` | Your data stays on this iPhone only until there's room. Free up iCloud storage or get more in the Settings app. | Pass: clear first, cheeky second (`VOICE-03`). |
| `sync.storageFull.title` | Your iCloud storage is full | Pass: clear first, cheeky second (`VOICE-03`). |
| `sync.syncing.title` | Syncing with iCloud | Pass: clear first, cheeky second (`VOICE-03`). |
| `sync.temporarilyUnavailable.body` | Your data stays on this iPhone only for now. Open the Settings app and check your Apple Account. | Pass: clear first, cheeky second (`VOICE-03`). |
| `sync.temporarilyUnavailable.title` | iCloud needs your attention | Pass: clear first, cheeky second (`VOICE-03`). |
| `sync.upToDate.title` | Synced with iCloud | Pass: clear first, cheeky second (`VOICE-03`). |
| `sync.waiting.body` | Everything works in the meantime, and changes sync by themselves once you're back online. | Pass: clear first, cheeky second (`VOICE-03`). |
| `sync.waiting.title` | Waiting for a connection | Pass: clear first, cheeky second (`VOICE-03`). |
| `walk.barMet` | Today's bar is met! Keep wandering as long as you like. | Pass. |
| `walk.camera` | Take a Sighting | Pass. |
| `walk.confirm.finishAnyway` | Finish anyway | Pass. |
| `walk.confirm.keepWalking` | Keep walking | Pass. |
| `walk.confirm.minutes` | You still need %lld more walking minute for a Completed Walk. / You still need %lld more walking minutes for a Completed Walk. | Pass. |
| `walk.confirm.minutesAndSighting` | You still need %lld more walking minute and a Sighting for a Completed Walk. / You still need %lld more walking minutes and a Sighting for a Completed Walk. | Pass. |
| `walk.confirm.sighting` | You still need a Sighting for a Completed Walk. | Pass. |
| `walk.confirm.title` | Finish this Walk? | Pass. |
| `walk.finish` | Finish | Pass. |
| `walk.honour.confirm.minutes` | You still need %lld more minute for a Completed Walk. / You still need %lld more minutes for a Completed Walk. | Pass. |
| `walk.honour.confirm.minutesAndSighting` | You still need %lld more minute and a Sighting for a Completed Walk. / You still need %lld more minutes and a Sighting for a Completed Walk. | Pass. |
| `walk.honour.minutes.accessibility` | %1$lld of %2$lld minutes | Pass. |
| `walk.honour.minutes.caption` | of %lld minutes | Pass. |
| `walk.minimize` | Back to Home | Pass. |
| `walk.minutes.accessibility` | %1$lld of %2$lld walking minutes | Pass. |
| `walk.minutes.caption` | of %lld walking minutes | Pass. |
| `walk.sightings.count` | %lld Sighting / %lld Sightings | Pass. |
| `walk.sightings.none` | No Sightings yet | Pass. |
| `walk.status.counting` | Walking - minutes are counting | Pass. |
| `walk.status.honour` | Honour Walk: minutes are counting | Pass. |
| `walk.status.paused` | Stopped - minutes count again when you walk | Pass. |
| `walk.status.unavailable` | Can't read motion right now - minutes are on hold | Pass. |
| `CFBundleDisplayName` | Touch Grass | Pass. |
| `NSCameraUsageDescription` | Touch Grass uses the camera to take Sightings during your Walks. | Pass: clear first, cheeky second (`VOICE-03`). |
| `NSMotionUsageDescription` | Touch Grass uses your iPhone's motion data to count your walking minutes during a Walk. | Pass: clear first, cheeky second (`VOICE-03`). |
| `NSPhotoLibraryAddUsageDescription` | Touch Grass saves copies of your Sightings to your photo library when you ask it to. | Pass: clear first, cheeky second (`VOICE-03`). |
