# Feature map

Touch Grass, a habit app for iPhone (iOS only, portrait).

## First launch iCloud check
Where: full screen shown instead of Home on the very first launch on a phone, only while the phone holds no Touch Grass data.
What: looks for the Walker's existing data in iCloud for up to 10 seconds before anything is created, then opens Home, or Welcome back when data was found.
Code: TouchGrass/UI/FirstLaunchView.swift

### Looking for your Walks in iCloud
Where: centre of the screen, a green spinner above the title and "Hang tight, this takes a few seconds at most."
What: shows while the check runs; it has no buttons and moves on by itself.
Also called: restore check, first launch spinner.

### Welcome back!
Where: replaces the spinner when existing data was found: a green heart with a down arrow in a pale circle, the title, a line saying photos keep arriving, two tiles "Walks" and "Sightings", and a full-width green "Let's go" button pinned to the bottom.
What: tells the Walker their Journal is coming back from iCloud; the tile counts grow while the restore carries on, and Let's go opens Home.
Also called: restore screen, welcome back screen.

## Home
Where: the screen the app opens to whenever no Walk is on screen.
What: start a Walk, or get back to the Walk in progress, and open the Journal and Settings.

### Touch Grass hero
Where: centre of the screen, a green walking figure in a pale circle above the "Touch Grass" title and the one-line tagline.
What: tells the Walker what a day's Walk takes; it is not tappable.
Also called: logo, title, tagline.
Code: TouchGrass/UI/HomeView.swift

### Start a Walk
Where: full-width green capsule button pinned to the bottom, shown when no Walk is in progress.
What: starts a Walk, first showing a motion permission explanation when one is needed.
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
Where: sheet shown on Start when motion access was denied or is restricted, with Open Settings and Close buttons.
What: explains how to turn motion access back on; no Walk starts.
Also called: motion denied, motion restricted.

### This iPhone can't count walking
Where: sheet shown on Start when the device provides no motion data, with a Close button.
What: explains that a Walk can't start on this iPhone yet.
Also called: motion unavailable.

## Walk in progress
Where: slides up over Home after starting a Walk, or after tapping Back to your Walk.
What: watch walking minutes count toward the 10-minute bar, take Sightings, and finish the Walk.
Also called: Walk screen.
Code: TouchGrass/UI/WalkView.swift

### Back to Home chevron
Where: top-left corner, a green down chevron whose VoiceOver label is "Back to Home"; not the Finish screen's Back to Home button.
What: hides the Walk screen and returns to Home while the Walk keeps going.
Also called: minimize button.

### Progress ring
Where: upper middle, a large ring with the walking minutes in the centre and "of 10 walking minutes" under the number.
What: fills as walking minutes count toward the 10-minute bar.
Also called: ring, timer, minutes counter.

### Walking status line
Where: below the progress ring, an icon and one line of text.
What: says whether minutes are counting ("Walking - minutes are counting"), paused ("Stopped - minutes count again when you walk"), or on hold because motion can't be read.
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
Where: white card in the middle of the camera right after a capture, showing the photo, "Sighting saved", and Delete and Done buttons side by side.
What: Done keeps the Sighting and returns to the shutter; Delete asks "Delete this Sighting?" and removes it on Delete Sighting.
Also called: review card, photo card, Sighting card.

## Finish screen
Where: replaces the Walk screen, or Home if the Walk was minimized, when the Walk is finished or ends itself.
What: shows how the Walk turned out and returns to Home.
Also called: outcome screen, results screen.
Code: TouchGrass/UI/FinishView.swift

### Outcome heading
Where: upper part of the screen, a large icon in a circle above the title and a short message.
What: "Completed Walk!" with a seal icon, or "Unfinished Walk" with a walking figure (short of 10 walking minutes) or a camera icon (no Sighting); adds a line when the Walk ended itself after a long stop, and, for a Walk short of walking minutes that has Sightings, notes they are kept in the Journal.
Also called: Completed Walk screen, Unfinished Walk screen, auto-ended message.

### Walk stat tiles
Where: two tiles side by side below the outcome heading, "Walking minutes" and "Sightings".
What: show the Walk's walking minutes and Sighting count.
Also called: stats.

### Back to Home
Where: full-width green capsule button pinned to the bottom; not the Walk screen's Back to Home chevron.
What: closes the finish screen and returns to Home.

## Journal
Where: pushed from the Journal button on Home, with a back button to Home in the top-left corner and the large title "Journal".
What: shows every Sighting as a photo grid, newest first, including Sightings of Unfinished Walks; the calendar arrives in a later milestone.
Code: TouchGrass/UI/JournalView.swift

### Sighting grid
Where: fills the screen below the title, square photo cells with thin gaps, three to a row at default text size and fewer at larger sizes.
What: tapping a cell opens that Sighting's detail screen.
Also called: Journal grid, photo grid.

### Photo on its way placeholder
Where: in place of a photo, in a grid cell or on the Sighting detail screen, a grey square with a cloud-download icon; the detail screen adds a "Photo still on its way from iCloud" pill at the bottom of the photo.
What: shows that a Sighting arrived from iCloud before its photo; the photo replaces it once downloaded.
Also called: placeholder, downloading photo.

### Your Journal is waiting
Where: centre of the Journal when there are no Sightings yet, a book icon above the title and a line about Sightings landing here, with a full-width green "Start a Walk" button.
What: Start a Walk returns to Home and starts a Walk as Home's Start a Walk does.
Also called: empty Journal.

## Sighting detail
Where: pushed from a cell in the Journal grid, titled "Sighting", with a back button in the top-left corner.
What: look at one Sighting's photo, give it a Lookalike, or delete it.
Also called: Sighting screen.
Code: TouchGrass/UI/SightingDetailView.swift

### Sighting photo
Where: large rounded photo filling the width at the top, with "Taken" and the capture date and time below it.
What: shows the Sighting; it is not tappable.

### What does it look like?
Where: below the capture time, a bold label above a grey rounded text field with the same placeholder.
What: the Lookalike: whatever the Walker types is saved as they type, up to 80 characters, with no suggestions, autocorrection, or judgement.
Also called: Lookalike field, caption.

### Delete Sighting
Where: top-right corner, a round trash icon whose VoiceOver label is "Delete".
What: asks "Delete this Sighting?"; Delete Sighting removes it from this iPhone and every other iPhone on the same iCloud and returns to the Journal.
Also called: trash button.

## Settings
Where: pushed from the Settings button on Home, or from See why on the iCloud sync is off notice, with a back button in the top-left corner and the title "Settings" centred at the top.
What: shows whether data is syncing with iCloud; the rest of Settings arrives in a later milestone.
Code: TouchGrass/UI/SettingsView.swift

### iCloud sync status
Where: the only row, under the "iCloud sync" header, an icon beside a bold title and an explanation, with a footer saying the data is in the Walker's private iCloud; at the largest text sizes the icon sits above the text.
What: says whether data is synced ("Synced with iCloud" with the last sync time), syncing, waiting for a connection, or not syncing and why: signed out or turned off for Touch Grass, restricted, needing attention, storage full, or not set up in this build.
Also called: sync status, iCloud row.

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

### Walks, newest first
Where: third section of the list, one row per Walk.
What: shows each Walk's start time, outcome, walking time, and Sightings, with an Export motion records button that shares them as JSON.
Also called: walk list, export.

### Done
Where: top-right corner of the Field log.
What: closes the Field log.

## Storage error screen
Where: shown instead of Home when the on-device store cannot be opened.
What: explains that Touch Grass couldn't open its storage and suggests restarting.
Code: TouchGrass/UI/RootView.swift (StorageErrorView)
