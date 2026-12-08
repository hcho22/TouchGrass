# Feature map

Touch Grass, a habit app for iPhone (iOS only, portrait).

## Onboarding
Where: full screen shown instead of Home on the very first launch on a phone, and again after Delete all data.
What: explains the daily bar, looks for the Walker's data in iCloud, names the Plant, picks the reminder time, and opens Home with the Plant as a seed.
Also called: first launch, setup.
Code: TouchGrass/UI/OnboardingView.swift

### Welcome to Touch Grass
Where: first screen: the seed in a pale green circle, the title, a grey card listing "One Walk", "At least 10 minutes of walking", and "At least one Sighting" each beside a green symbol, a line that the Plant grows, and a full-width green Continue button pinned to the bottom.
What: explains the daily bar; the iCloud check runs behind it, and Continue moves on.
Also called: welcome screen, daily bar.

### Looking for your Walks in iCloud
Where: centre of the screen, a green spinner above the title and "Hang tight, this takes a few seconds at most."; shown only when Continue is tapped before the iCloud check has answered.
What: waits up to 10 seconds for the check, then moves on by itself.
Also called: restore check, first launch spinner.

### Welcome back!
Where: replaces Name your Plant when existing data was found: the Plant in a pale green circle, the title, a bold line with the Plant's name and Growth Stage, a line saying photos keep arriving, two tiles "Walks" and "Sightings", and a full-width green Continue button.
What: tells the Walker their Plant and Journal are coming back from iCloud; the tile counts grow while the restore carries on, and Continue goes to the reminder step (or Name your Plant when no Plant came back).
Also called: restore screen, welcome back screen.

### Name your Plant
Where: a back chevron in the top-left corner, the seed in a pale green circle, the title, a grey rounded name field holding an editable suggested name, a hint under it, and Continue pinned to the bottom.
What: names the Plant, 1 to 24 characters; Continue stays greyed out until the name is valid.
Also called: naming step, Plant name field.

### When should we nudge you?
Where: a back chevron in the top-left corner, a bell in a pale green circle, the title, a line about the reminder, an hour-and-minute wheel preset to 8:00, and Continue pinned to the bottom.
What: picks the daily reminder time; Continue asks iOS for notification permission, and either answer moves on.
Also called: reminder step, reminder time picker.

### You're all set
Where: last screen: the Plant in a pale green circle, the title, a bold line about the Plant, a grey card saying motion and camera come on the first Walk (and, when notifications were not allowed, that reminders are off for now), and a full-width green "Let's go" button.
What: Let's go saves the Plant, the reminder time, and the onboarding date, and opens Home.
Also called: ready screen.

## Home
Where: the screen the app opens to whenever no Walk is on screen.
What: see the Plant, the Streak, held Streak Freezes, and whether today is a Walked day yet; start a Walk or get back to the Walk in progress; cover a missed date with a Streak Freeze; and open the Journal, the Plant screen, and Settings.

### Plant
Where: centre of the screen, the Plant's picture in a pale green circle above its name (or "Your Plant" before it has one) and its Growth Stage, with a "Wilting" badge beside the stage while it is Wilting.
What: shows the Plant as a seed, its Growth Stage, or its Wilting look; tapping it opens the Plant screen.
Also called: Plant picture, Fern, hero.
Code: TouchGrass/UI/HomeView.swift (plantHero), TouchGrass/UI/PlantComponents.swift (PlantArtwork)

### Streak tile
Where: grey rounded tile below the Plant, on the left, a large number above "Streak".
What: shows the current Streak, the same number as on the Plant screen.
Also called: streak counter.
Code: TouchGrass/UI/PlantComponents.swift (ProgressTile)

### Streak Freezes tile
Where: grey rounded tile beside the Streak tile, two slots above "Streak Freezes": a blue snowflake for each held Streak Freeze and a grey dashed circle for the rest.
What: shows how many Streak Freezes are held, 0 to 2.
Also called: freezes, snowflakes.
Code: TouchGrass/UI/PlantComponents.swift (FreezeMeter)

### Streak Freeze banner
Where: grey rounded card at the top of Home with a blue snowflake, titled "<Weekday> can still be covered", a line naming the missed date and its deadline, and a "Spend a Streak Freeze" button; shown while a missed date can still be covered and a Streak Freeze is held.
What: Spend a Streak Freeze asks to confirm the date, then covers it, which keeps the Streak and stops the Wilting.
Also called: missed date banner, deadline banner, cover banner.
Code: TouchGrass/UI/HomeView.swift (freezeBanner)

### Cover <date> with a Streak Freeze? confirmation
Where: system alert over Home or the Plant screen after Spend a Streak Freeze or Cover.
What: names the date and how many Streak Freezes will be left; Spend a Streak Freeze spends one, Not now spends nothing.
Also called: spend confirmation.
Code: TouchGrass/UI/PlantComponents.swift (freezeConfirmation)

### A Streak Freeze didn't stick notice
Where: grey rounded card at the top of Home with a crossed-out snowflake and a "Got it" button, shown after a sync when this iPhone had shown a date as covered and the merge undid its Streak Freeze because more were spent across iPhones than were held.
What: names the date that is no longer covered; Got it dismisses it for good.
Also called: undone Streak Freeze notice, over-spend notice.
Code: TouchGrass/UI/HomeView.swift (undoneNotice)

### Today status
Where: grey rounded card below the Streak tiles, an icon in a circle beside a bold title and one line.
What: says "Today's Walk is still out there" with a sun and what makes a Walked day (elapsed minutes instead of walking minutes while Walks are Honour Walks), or "Today is a Walked day" with a green seal once a Completed Walk started today (Start stays available for a bonus Walk); during a Walk that started before midnight it says "This Walk counts for <weekday>" with a moon, since its outcome goes to the date it started.
Also called: today card, day status, Walked day status.
Code: TouchGrass/UI/HomeView.swift (TodayStatusCard)

### Start a Walk
Where: full-width green capsule button pinned to the bottom, shown when no Walk is in progress.
What: starts a Walk, first showing a motion permission explanation when one is needed; it starts an Honour Walk at once while "I don't walk on foot" is on or the iPhone cannot record motion.
Also called: Start button.
Code: TouchGrass/UI/HomeView.swift

### Back to your Walk
Where: full-width green bar pinned to the bottom in place of Start a Walk, while a Walk is in progress; shows the walking minutes so far and an up chevron.
What: reopens the Walk in progress screen.
Also called: walk bar, minimized Walk.
Code: TouchGrass/UI/HomeView.swift

### Journal button
Where: top-left corner, a round button with a book icon whose VoiceOver label is "Journal".
What: opens the Journal.
Code: TouchGrass/UI/HomeView.swift

### Settings button
Where: top-right corner, a gear icon whose VoiceOver label is "Settings"; in debug builds it shares a capsule with the Field log button.
What: opens Settings.
Also called: gear button.
Code: TouchGrass/UI/HomeView.swift

### Field log button
Where: top-right corner, a clipboard icon to the right of the Settings button; debug builds only.
What: opens the Field log.
Also called: clipboard button, debug button.
Code: TouchGrass/UI/HomeView.swift

### iCloud sync is off notice
Where: grey rounded card at the top of Home, below the toolbar buttons, with an orange cloud icon, the title "iCloud sync is off", one line saying the data stays on this iPhone, and "See why" and "Got it" buttons side by side; shown once, the first time sync stops working.
What: See why opens Settings to the iCloud sync status, Got it dismisses the notice; neither brings it back.
Also called: sync notice, iCloud banner.
Code: TouchGrass/UI/HomeView.swift

## Motion permission explanations
Where: a sheet over Home after tapping Start a Walk, when motion access is not yet granted.
What: explains why Touch Grass needs motion data, then asks iOS or points to Settings.
Code: TouchGrass/UI/HomeView.swift

### Touch Grass counts real walking
Where: sheet shown on the very first Start, with Continue and Not now buttons at the bottom; it cannot be swiped away.
What: Continue shows the iOS Motion & Fitness prompt; Not now returns to Home.
Also called: motion explanation, motion pre-prompt.

### Motion access is off
Where: sheet shown on Start when motion access was denied or is restricted (including Fitness Tracking turned off), with Open Settings and Close buttons.
What: explains how to turn motion access back on; no Walk and no Honour Walk starts.
Also called: motion denied, motion restricted.

## Plant screen
Where: pushed from the Plant on Home, with a back button in the top-left corner and the title "Plant" centred at the top.
What: the Plant large, its Growth and the way to the next Growth Stage, Wilting and how to revive it, the Streak, the Longest Streak, held Streak Freezes, and covering dates ahead with Streak Freezes.
Code: TouchGrass/UI/PlantScreen.swift

### Plant picture
Where: top of the screen, the Plant large in a pale green circle, its name in large bold type and its Growth Stage under it.
What: shows the seed, the Growth Stage, its Wilting look, or after the ancient tree stage its seasonal look.
Also called: Plant art.

### Wilting line
Where: under the Growth Stage while the Plant is Wilting, a "Wilting" badge with a drop above one line saying a Completed Walk perks it right back up.
What: says the Plant is Wilting and how to revive it.
Also called: wilting badge, revival line.

### Growth card
Where: grey rounded card below the Plant, "Growth" with its number, a progress bar, and "Next: <Growth Stage>" with how much more Growth it takes; after the ancient tree stage, "<Season> look" and a line that Growth keeps counting instead.
What: shows the Plant's Growth and how far it is from the next Growth Stage.
Also called: progress bar, next stage.

### Streak, Longest Streak, and Streak Freezes tiles
Where: three grey rounded tiles in a row below the Growth card (one under the other at the largest text sizes).
What: show the current Streak, the highest Streak ever reached as a plain number, and the held Streak Freezes as snowflakes, with a dashed circle for each one not held.
Also called: best streak, record.

### Cover a date ahead
Where: below the tiles, a heading over a grey rounded list of today and the next 6 dates, each with a Cover button, or "Covered" with a blue snowflake and a Take back button, or "Walked day"; a footnote explains taking back and returns; with no Streak Freeze held and nothing covered, one line explains how to earn one instead.
What: Cover asks to confirm, then spends a Streak Freeze on that date; Take back asks to confirm, then returns it, until the date begins.
Also called: advance Streak Freeze, plan ahead.

### Take back the Streak Freeze on <date>? confirmation
Where: system alert over the Plant screen after Take back.
What: says the Streak Freeze comes back (or is not kept when 2 are held) and the date is no longer covered; Take it back returns it, Not now keeps the date covered.

## Walk in progress
Where: slides up over Home after starting a Walk, or after tapping Back to your Walk.
What: watch walking minutes count toward the 10-minute bar, take Sightings, and finish the Walk; an Honour Walk counts elapsed minutes instead.
Also called: Walk screen.
Code: TouchGrass/UI/WalkView.swift

### Back to Home chevron
Where: top-left corner, a green down chevron whose VoiceOver label is "Back to Home"; not the Finish screen's Back to Home button.
What: hides the Walk screen and returns to Home while the Walk keeps going.
Also called: minimize button.

### Progress ring
Where: upper middle, a large ring with the walking minutes in the centre and "of 10 walking minutes" under the number ("of 10 minutes" on an Honour Walk).
What: fills as walking minutes, or an Honour Walk's elapsed minutes, count toward the 10-minute bar.
Also called: ring, timer, minutes counter.

### Walking status line
Where: below the progress ring, an icon and one line of text.
What: says whether minutes are counting ("Walking - minutes are counting"), paused ("Stopped - minutes count again when you walk"), or on hold because motion can't be read; on an Honour Walk it reads "Honour Walk: minutes are counting" beside a raised hand.
Also called: status, counting indicator.

### Sighting count
Where: below the walking status line, a camera-viewfinder icon with "No Sightings yet" or "N Sightings".
What: shows how many Sightings this Walk has.

### Today's bar is met banner
Where: pale green banner just above Take a Sighting, shown once the Walk has 10 walking minutes and a Sighting.
What: tells the Walker the Walk is already a Completed Walk and they can keep going.
Also called: bar met, success banner.

### Take a Sighting
Where: bottom of the screen, a large round green camera button labelled "Take a Sighting"; not the camera's shutter.
What: opens the Sighting camera.
Also called: camera button.

### Finish
Where: full-width pale green capsule button at the very bottom.
What: ends the Walk; if it is not yet a Completed Walk, asks first.
Also called: end Walk, stop.

### Finish this Walk? confirmation
Where: system alert over the Walk screen after tapping Finish before the bar is met.
What: says what is still missing; Keep walking (default) dismisses it, Finish anyway ends the Walk.
Also called: finish early alert.

## Sighting camera
Where: full-screen cover opened from Take a Sighting during a Walk.
What: take Sighting photos with the in-app camera.
Also called: camera, camera screen.
Code: TouchGrass/UI/SightingCameraFlow.swift

### Sightings come from the camera
Where: full-screen explanation shown the first time the camera opens, with Continue and Not now buttons.
What: Continue shows the iOS camera prompt; Not now returns to the Walk.
Also called: camera explanation, camera pre-prompt.

### Camera access is off
Where: full-screen explanation shown when camera access was denied, with Open Settings and Close buttons.
What: explains how to turn the camera back on; the Walk keeps counting.
Also called: camera denied.

### Close camera
Where: top-left corner of the camera, a white X in a dark circle.
What: returns to the Walk in progress screen.

### Camera Sighting count
Where: top-right corner of the camera, a dark pill reading "No Sightings yet" or "N Sightings".
What: shows how many Sightings this Walk has.

### Take a Sighting shutter
Where: bottom centre of the camera, a white ring shutter button whose VoiceOver label is "Take a Sighting"; not the Walk screen's Take a Sighting button.
What: takes and saves a Sighting.
Also called: shutter.

### Camera message
Where: dark rounded box just above the shutter, shown only when the camera fails or a save fails.
What: says the camera isn't available or the Sighting couldn't be saved.

### Sighting saved card
Where: white card in the middle of the camera right after a capture, showing the photo, "Sighting saved", the What does it look like? field, and Delete and Done buttons side by side; with auto-save on, a grey line under "Sighting saved" says "Also saved to Photos" or why it was not.
What: the field gives the Sighting a Lookalike as the Walker types, and the photo shrinks while typing so Done stays in reach; Done keeps the Sighting and returns to the shutter; Delete asks "Delete this Sighting?" and removes it on Delete Sighting.
Also called: review card, photo card, Sighting card, post-capture card.

## Finish screen
Where: replaces the Walk screen, or Home if the Walk was minimized, when the Walk is finished or ends itself.
What: shows how the Walk turned out and returns to Home.
Also called: outcome screen, results screen.
Code: TouchGrass/UI/FinishView.swift

### Outcome heading
Where: upper part of the screen, a large icon in a circle above the title and a short message; for a Completed Walk that made its date a Walked day, the Plant grows into view in place of the icon.
What: "Completed Walk!" with the Plant or, for a bonus Walk on a date that was already a Walked day, a seal icon and a line saying it is a bonus for the Journal; or "Unfinished Walk" with a walking figure (short of 10 walking minutes) or a camera icon (no Sighting); adds a line when the Walk ended itself after a long stop, or when an Honour Walk ended itself 2 hours after it started, and, for a Walk short of walking minutes that has Sightings, notes they are kept in the Journal.
Also called: Completed Walk screen, Unfinished Walk screen, auto-ended message, bonus Walk.

### Progress moments
Where: below the message of a Completed Walk that made its date a Walked day, bold lines each beside a leaf or a snowflake.
What: says when the Plant reached a new Growth Stage, and when a Streak Freeze was earned, could not be kept because 2 are held, or came back because its date was walked.
Also called: celebration, new stage line, Streak Freeze earned.

### Walk stat tiles
Where: two tiles side by side below the outcome heading, "Walking minutes" ("Minutes" for an Honour Walk) and "Sightings", with "Growth" (+1) and "Streak" under them for a Completed Walk that made its date a Walked day.
What: show the Walk's walking minutes and Sighting count, and the Growth and new Streak its Walked day brought.
Also called: stats.

### Back to Home
Where: full-width green capsule button pinned to the bottom; not the Walk screen's Back to Home chevron.
What: closes the finish screen and returns to Home.

## Journal
Where: pushed from the Journal button on Home, with a back button to Home in the top-left corner and the large title "Journal".
What: the Walker's Sightings by date on a month calendar, or all at once in a grid; before the first Walk it shows Your Journal is waiting instead.
Code: TouchGrass/UI/JournalView.swift

### Calendar and All Sightings switch
Where: full-width segmented control under the title, "Calendar" on the left and "All Sightings" on the right.
What: one tap switches between the Journal calendar and the Sighting grid; the Journal opens on Calendar.
Also called: view switch, mode picker.

### Journal calendar
Where: the Journal's main view under the switch: the month header, the month grid, and the selected-date panel, scrolling together.
What: shows each Walked day with its Favourite Sighting, from the first month with a Walk to the current month.
Also called: calendar, month view.
Code: TouchGrass/UI/JournalCalendarView.swift

### Month header
Where: top of the calendar, the month and year centred between round previous and next chevron buttons; at the largest text sizes the buttons sit under the month.
What: moves one month back or forward; previous stops at the first month with a Walk and next at the current month, each greying out at its end.
Also called: month switcher, calendar arrows.

### Month grid
Where: below the month header, weekday initials over the month's dates in rounded square cells, seven to a week.
What: a Walked day shows its Favourite Sighting as a darkened photo behind a white date number, or a pale green cell with a small leaf when its Sightings were all deleted; a date with only Unfinished Walks has a small grey dot under its number; today has a pale green cell and a green number; later dates are faded and not tappable; a date a Streak Freeze covers, including one ahead, has the frost mark, a pale blue cell with a small snowflake in its top-right corner; a date with an Honour Walk has the Honour mark, a small grey raised hand in a white circle in its top-left corner; the selected date has a dark outline. Tapping a date selects it, and opens its day view when it has Sightings.
Also called: date cells, calendar cells, day cells.

### Selected-date panel
Where: grey rounded card under the month grid, headed by the selected date in full with a "Walked day" seal, a "Not a Walked day" dot, or a blue "Covered by a Streak Freeze" snowflake under it.
What: shows the date's Favourite Sighting large with a "Favourite" badge and its Lookalike (or "No Lookalike yet"), and tapping it opens the day view; otherwise one line explains the date (only Unfinished Walks, with a See this date's Sightings button; Sightings all deleted; covered by a Streak Freeze; nothing yet today; no Walks). It starts on the most recent Walked day.
Also called: panel, Favourite panel, preview card.

### Sighting grid
Where: the All Sightings side of the switch, square photo cells with thin gaps, three to a row at default text size and fewer at larger sizes.
What: every Sighting newest first, Unfinished Walks' included; tapping a cell opens that Sighting's detail screen.
Also called: Journal grid, photo grid, All Sightings.

### Photo on its way placeholder
Where: in place of a photo in a grid cell, a calendar cell, the panel, the day view, or the Sighting detail screen, a grey square with a cloud-download icon; the detail screen adds a "Photo still on its way from iCloud" pill at the bottom of the photo.
What: shows that a Sighting arrived from iCloud before its photo; the photo replaces it once downloaded.
Also called: placeholder, downloading photo.

### Your Journal is waiting
Where: centre of the Journal when there are no Walks or Sightings yet, a book icon above the title and a line about Sightings landing here, with a full-width green "Start a Walk" button.
What: Start a Walk returns to Home and starts a Walk as Home's Start a Walk does.
Also called: empty Journal.

## Day view
Where: pushed from a date with Sightings in the Journal calendar, or from the selected-date panel, with a back button and the short date as its title.
What: every Sighting of one date, grouped by Walk in time order, with the Favourite Sighting marked.
Also called: date view, day screen.
Code: TouchGrass/UI/JournalDayView.swift

### Day heading
Where: top of the screen, the date in full above a "Walked day" seal or a "Not a Walked day" dot.
What: says whether the date is a Walked day.

### Walk sections
Where: one per Walk with Sightings, headed "Walk at <time>" above its outcome badge ("Completed Walk", "Unfinished Walk", or "Walk in progress"), an "Honour Walk" badge for an Honour Walk, and its walking minutes (minutes for an Honour Walk), with its Sightings below in two columns (one at the largest text sizes).
What: tapping a Sighting's photo opens its detail screen; the Favourite Sighting has a "Favourite" badge on its photo.
Also called: Walk groups.

### Make Favourite star
Where: right of each Sighting's Lookalike and capture time under its photo, on Walked days only; an outlined green star, or a filled one on the Favourite Sighting.
What: tapping an outlined star makes that Sighting the date's Favourite Sighting.
Also called: favourite star, star button.

## Sighting detail
Where: pushed from a Sighting in the Sighting grid or the day view, titled "Sighting", with a back button in the top-left corner.
What: look at one Sighting, see its Walk, give it a Lookalike, save it to Photos, make it the Favourite, or delete it.
Also called: Sighting screen.
Code: TouchGrass/UI/SightingDetailView.swift

### Sighting photo
Where: large rounded photo filling the width at the top, with "Taken" and the capture date and time below it.
What: shows the Sighting; it is not tappable.

### Walk outcome
Where: below the capture time, a capsule badge "Completed Walk" with a green seal, "Unfinished Walk", or "Walk in progress", with an "Honour Walk" badge beside it for an Honour Walk; a Sighting taken after midnight on a Walk that started the day before adds a line "From a Walk on <date>".
What: says how the Sighting's Walk turned out and which date it belongs to.
Also called: outcome badge, Honour mark.

### What does it look like?
Where: below the Walk outcome, a bold label above a grey rounded text field with the same placeholder.
What: the Lookalike: whatever the Walker types is saved as they type, up to 80 characters, with no suggestions, autocorrection, or judgement.
Also called: Lookalike field, caption.

### Make Favourite
Where: below the Lookalike field, a full-width pale green capsule button with a star, on Walked days only; when the Sighting already is the Favourite it reads "Favourite Sighting" with a filled star and is not a button.
What: makes the Sighting its date's Favourite Sighting.
Also called: favourite button.

### Save to Photos
Where: full-width pale green capsule button with a download icon, last on the screen.
What: adds a copy of the Sighting to the Photos library, confirmed by a green "Saved to Photos" pill that floats up from the bottom; it works again on the same Sighting, and the first time it explains and asks for Photos access.
Also called: save button, export.

### Delete Sighting
Where: top-right corner, a round trash icon whose VoiceOver label is "Delete".
What: asks "Delete this Sighting?"; Delete Sighting removes it from this iPhone and every other iPhone on the same iCloud and returns to the previous screen; the Walk's outcome and its Walked day stay.
Also called: trash button.

## Photos access explanations
Where: a sheet over the Sighting detail screen or Settings, when saving to Photos or turning on auto-save needs Photos access.
What: explains Touch Grass only adds copies to the photo library, then asks iOS, or points to Settings when access is off.
Code: TouchGrass/UI/PhotosAccessSheets.swift

### Save Sightings to Photos
Where: sheet shown the first time Save to Photos or auto-save needs access, with Continue and Not now buttons; it cannot be swiped away.
What: Continue shows the iOS add-to-Photos prompt and carries on saving or turning auto-save on; Not now closes it.
Also called: Photos explanation, Photos pre-prompt.

### Photos access is off
Where: sheet shown when Photos access is denied, with Open Settings and Close buttons; its message says the copy was not saved, or that auto-save is off.
What: explains how to allow Photos access again; the Sighting stays in the Journal.
Also called: Photos denied.

## Settings
Where: pushed from the Settings button on Home, or from See why on the iCloud sync is off notice, with a back button in the top-left corner and the title "Settings" centred at the top.
What: the daily reminder, the Plant's name, auto-save to Photos, "I don't walk on foot", permissions, iCloud sync, privacy and about, and Delete all data, in that order; debug and TestFlight builds add Beta measures before Delete all data.
Code: TouchGrass/UI/SettingsView.swift

### Remind me to walk
Where: first row, under the "Daily reminder" header, a switch beside its title and a line, with a "Time" row and a compact time button under it while it is on; when notifications are not allowed, the switch is off, an Open Settings row follows, and the footer says why.
What: turns the daily reminder on or off and changes its time; turning it on asks iOS for notification permission the first time, or explains how to allow it when it is off.
Also called: reminder switch, reminder time.

### Notifications are off
Where: sheet over Settings after turning the reminder on while notifications are not allowed, with Open Settings and Close buttons.
What: explains how to allow notifications for Touch Grass.

### Name
Where: the row under the "Plant" header, "Name" with the Plant's name and a chevron.
What: opens Rename your Plant.
Also called: Plant name, rename.

### Rename your Plant
Where: pushed from Name, a grey rounded name field with a hint under it and Save in the top-right corner.
What: renames the Plant, 1 to 24 characters; Save stays greyed out until the name is valid and different, and the new name reaches the Walker's other iPhones.
Code: TouchGrass/UI/SettingsView.swift (RenamePlantView)

### Auto-save Sightings to Photos
Where: the row under the "Sightings" header, a switch beside its title and a line about adding each new Sighting, with a footer saying only this iPhone's new Sightings are saved; at the largest text sizes the switch sits under the text.
What: while on, every Sighting taken on this iPhone is also added to the Photos library right after capture; it is off by default and set per iPhone, and turning it on explains and asks for Photos access first, staying off if access is denied.
Also called: auto-save, auto-save switch.

### I don't walk on foot
Where: the row under the "Walking" header, a switch, with a footer explaining it is for Walkers who get around without walking.
What: while on, every new Walk is an Honour Walk that counts 10 minutes of elapsed time instead of walking motion; it is off by default, applies from the next Walk, and reaches the Walker's other iPhones.
Also called: declaration, wheelchair setting, Honour Walk switch.

### Permissions
Where: four rows under the "Permissions" header, Motion & Fitness, Camera, Notifications, and Adding to Photos, each with a symbol, its status ("Allowed" with a green check, when it will be asked, or "Off: turn it on in Settings"), and an Open Settings button when it is off.
What: shows whether each permission is granted and links to Touch Grass's page in the Settings app for any that is off.
Also called: permission status.

### iCloud sync status
Where: the row under the "iCloud sync" header, an icon beside a bold title and an explanation, with a footer saying the data is in the Walker's private iCloud; at the largest text sizes the icon sits above the text.
What: says whether data is synced ("Synced with iCloud" with the last sync time), syncing, waiting for a connection, or not syncing and why: signed out or turned off for Touch Grass, restricted, needing attention, storage full, or not set up in this build.
Also called: sync status, iCloud row.

### Privacy and about
Where: under the "Privacy and about" header, a paragraph about where the data lives and what Touch Grass never does, and a Version row.
What: says the data stays on the iPhone and in the Walker's own iCloud, and shows the app version.
Also called: privacy statement, version.

### Beta measures row
Where: under the "TestFlight beta" header, after Privacy and about, a chart icon and "Beta measures" with a chevron, and a footer saying it is only in beta builds; debug and TestFlight builds only, never App Store builds.
What: opens Beta measures.
Also called: beta row, TestFlight section.
Code: TouchGrass/UI/SettingsView.swift (betaSection)

### Delete all data
Where: last row, a red trash icon and red title, with a footer saying what it removes.
What: opens Delete everything?.

### Delete everything?
Where: sheet over Settings: a red trash icon in a pale red circle, the title, a line saying what goes and from where, "Type "<Plant name>" to confirm" above a grey rounded field, a full-width red "Delete everything" button, and Cancel.
What: Delete everything stays greyed out until the Plant's name is typed exactly, capital letters included, then removes every Walk, Sighting, Streak Freeze, the Plant, and the settings from this iPhone and the Walker's iCloud and returns to Onboarding.
Also called: delete all confirmation, erase.
Code: TouchGrass/UI/SettingsView.swift (DeleteAllDataView)

## Beta measures
Where: pushed from the Beta measures row in Settings, with a back button in the top-left corner and the title "Beta measures" centred at the top; debug and TestFlight builds only.
What: the Walker's own success measures, worked out on this iPhone, and a counts-only summary they can choose to share.
Also called: beta summary, beta screen, measures screen.
Code: TouchGrass/Beta/BetaMeasuresView.swift

### Since you started
Where: the first section under a thank-you paragraph: "First two dates", "Day 7", and "Day 30", each with a line and Yes, No, or Not yet on the right, then "Walked days per week" with its average; at the largest text sizes each value sits under its text.
What: shows whether the Walker had a Walked day on the dates the activation and retention measures look at, and their Walked days per full week; one line says when this iPhone doesn't know the start date yet.
Also called: retention, activation.

### Your Walks
Where: the second section: "Completed Walks", "Honour Walks", "Sightings with a Lookalike", and "Missed dates saved", each with a line and a value such as "12 of 13".
What: shows each count and what it is out of.

### What sharing sends
Where: the third section, the exact summary text in small monospaced type, with a "Share these counts" button under it and a footer saying it holds counts only.
What: Share these counts opens the iOS share sheet with that text; nothing is sent until the Walker picks where it goes.
Also called: share button, beta summary text.

## Notifications
Where: iOS notifications from Touch Grass, on the Lock Screen, as banners, and in Notification Centre.
What: the daily reminder and the in-Walk nudge; Touch Grass sends nothing else.
Code: TouchGrass/Notifications/ReminderScheduler.swift

### Daily reminder
Where: arrives once a day at the picked time, titled "Time to touch grass" (or a Wilting or Streak Freeze title), with a playful line using the Plant's name; never on a date that is already a Walked day.
What: tapping it opens Home with Start a Walk ready; when a missed date can still be covered, the line names it and the deadline.
Also called: reminder, nudge.

### No Sighting yet
Where: arrives 11 minutes into a Walk that has no Sighting yet; never once a Sighting is taken or the Walk ends.
What: reminds the Walker to take a Sighting; tapping it opens the Walk in progress screen.
Also called: in-Walk nudge, Sighting nudge.

## Field log
Where: sheet opened from the Field log button on Home; debug builds only.
What: shows motion, camera, and iCloud diagnostics for this iPhone and lists past Walks for field testing.
Also called: debug log, diagnostics.
Code: TouchGrass/Debug/FieldLogView.swift

### This iPhone
Where: first section of the list.
What: shows the motion source, motion and camera authorization, and the device model and iOS version.

### iCloud
Where: second section of the list.
What: shows the sync transport, the iCloud container, the iCloud account status, the sync status, how many changes wait to send, the last sync time, and the Sightings on this iPhone, with a Sync now button that fetches and sends right away.
Also called: sync diagnostics.

### Reminders (M5 field protocol)
Where: third section of the list.
What: shows notification permission, the "I don't walk on foot" setting, and every scheduled reminder and nudge with its date, time, and text.
Also called: scheduled reminders.

### Walks, newest first
Where: fourth section of the list, one row per Walk.
What: shows each Walk's start time, outcome, walking time, and Sightings, with an Export motion records button that shares them as JSON.
Also called: walk list, export.

### Done
Where: top-right corner of the Field log.
What: closes the Field log.

## Storage error screen
Where: shown instead of Home when the on-device store cannot be opened.
What: explains that Touch Grass couldn't open its storage and suggests restarting.
Code: TouchGrass/UI/RootView.swift (StorageErrorView)
