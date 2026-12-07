# Touch Grass

Touch Grass is an iOS habit app that gets people who sit all day to take one real walk of at least 10 minutes every day.
Each walk is proven with a photo of something along the way, which the walker may reimagine as an animal or object.

## Language

### Walking

**Walk**:
One session started in the app during which the Walker moves on foot, walking or running, and makes Sightings, running until the Walker finishes it or it ends itself after a long stretch without walking.
_Avoid_: Session, workout, activity

**Completed Walk**:
A Walk that has accumulated at least 10 minutes of walking, with short stops allowed, and includes at least one Sighting.
_Avoid_: Successful walk, valid walk

**Unfinished Walk**:
A Walk that ended without becoming a Completed Walk, either short of 10 minutes of walking or without a Sighting; its Sightings stay in the Journal but it earns no Walked day.
_Avoid_: Failed walk, partial walk, abandoned walk

**Honour Walk**:
A Walk recorded without motion data, available only when the device cannot record motion or the Walker has declared they do not walk on foot; its 10 minutes are elapsed time rather than walking time, and it counts like any other Walk but is marked in the Journal.
_Avoid_: Manual walk, unverified walk, trust mode

**Walker**:
The person using Touch Grass.
_Avoid_: User, player, member

**Walked day**:
A local calendar day on which at least one Completed Walk started.
_Avoid_: Active day, check-in

### Sightings

**Sighting**:
A photo taken with the in-app camera during a Walk, optionally given a Lookalike at any time.
_Avoid_: Snap, find, spotting, proof photo

**Subject**:
The real thing photographed in a Sighting, such as a stick, a cloud, or a crack in the pavement.
_Avoid_: Object, target

**Lookalike**:
The Walker's own free-text answer to what they imagine the Subject looks like, such as "grumpy penguin"; it is optional and never judged.
_Avoid_: Name, label, tag, caption, guess

**Favourite Sighting**:
The one Sighting the Walker picks to represent a Walked day in the Journal, defaulting to that day's first Sighting.
_Avoid_: Cover, highlight, best

### Progress

**Streak**:
The count of consecutive Walked days, where a day covered by a Streak Freeze keeps the count alive without adding to it.
_Avoid_: Chain, run

**Longest Streak**:
The highest Streak the Walker has ever reached, kept when the current Streak breaks.
_Avoid_: Best streak, record, high score

**Streak Freeze**:
An earned allowance the Walker chooses to spend to cover one missed day so the Streak survives.
_Avoid_: Grace day, skip, pass

**Journal**:
The Walker's personal collection of every Sighting, kept over time.
_Avoid_: Gallery, feed, history

### Companion

**Plant**:
The Walker's companion, a single plant they name that starts as a seed and grows through Growth Stages as they keep walking.
_Avoid_: Mascot, pet, avatar, garden

**Growth**:
The Plant's own accumulated progress from Walked days, separate from the Streak; a broken Streak takes it back to the start of its current Growth Stage, never below the first.
_Avoid_: XP, points, health

**Growth Stage**:
One of the Plant's ordered sizes, from sprout to full tree.
_Avoid_: Level, tier, evolution

**Wilting**:
The Plant's drooping look after a missed day that no Streak Freeze covers, lasting until the next Completed Walk revives it.
_Avoid_: Dying, damage
