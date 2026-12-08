# The Streak, Streak Freezes, and Growth are replayed from records, never stored

`DATA-03` keeps the Walked days, the Streak, held Streak Freezes, Growth, the Growth Stage, and Wilting out of the store, so they must be computed.
They cannot be computed date by date in isolation: a Streak Freeze is earned when the Streak reaches a multiple of 7, held Streak Freezes decide when a missed date becomes final (`STRK-03`), a Streak break costs Growth relative to the Growth at that moment (`PLANT-07`), and a spend is valid or not depending on what was held when it was made.

So `ProgressEngine` replays history in time order: each Completed Walk becoming one, each date ending, each deadline to cover a missed date passing, and each Streak Freeze spent or taken back, from the Walk records, the Streak Freeze spend records, the current time, and the time zones the phone has been in.
It reads every value off the end of the replay.
Events at the same instant are ordered by kind and then by identifier, so the replay gives the same answer on every device that holds the same records, whatever order they arrived in.

The sync rules for Streak Freezes (`SYNC-06`, `OQ-38`) fall out of the replay instead of being separate merge code:

- A spend record is never edited after it is made, apart from the moment it was taken back, which merges to the earliest (`MergeRules.earliest`), so spends never conflict.
- When two devices cover the same date, the earlier spend covers it and the later one is never spent, so the Walker keeps that Streak Freeze.
- When devices together spent more Streak Freezes than were held, the replay finds none held at the later spends and leaves them undone.
- Nothing is deleted or rewritten to apply these rules, so a record that arrives late, such as a Walk from another phone that makes a covered date a Walked day, changes the outcome on every device the same way (`SYNC-07`).

The one fact that is not in the records is what each phone showed the Walker.
A phone tells the Walker a date is no longer covered only when it showed that date as covered before a merge undid its spend, and it keeps what it has shown in its own settings, like the time zones it has been in.

The screens ask the same rule the replay uses (`ProgressEngine.checkSpend`) whether a spend is allowed, so a spend the Walker is offered is one that counts.

## Considered Options

- Storing a running Streak, held count, and Growth, updated as things happen: simple to read, but it breaks `DATA-03`, and two devices updating their own counts offline cannot be merged into the right answer; rejected.
- Computing each value with its own formula over dates: workable for the Streak alone, but earning, holding, spending, and Growth loss depend on each other's history, and separate formulas drift apart; rejected.
- Resolving over-spends by deleting or marking the later spend records in a merge rule: it needs a device to decide and write, which races with other devices doing the same; rejected for the replay, which needs no writes.

## Consequences

- The replay is recomputed only when a Walk or a Streak Freeze spend changes, the current date changes, or the time zone changes, since nothing else can move its values; other edits, such as Lookalikes, never trigger it.
- Its cost grows with the number of dates since the first Walked day: ten years of history replay in about 30 ms in an optimised build on a Mac, and a unit test keeps a ten-year replay under a second in a debug build.
- A Streak Freeze spend that the replay refuses stays in the store and in iCloud as a record of what the Walker did, and counts for nothing.
