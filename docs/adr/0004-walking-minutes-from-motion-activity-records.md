# Walking minutes come from the motion coprocessor's activity records, rebuilt on every return

A Walk must keep counting while the phone is locked in a pocket and Touch Grass is suspended or terminated, without location and without background execution (ADR 0001, `WALK-14`, `BATT-01`).
The iPhone's motion coprocessor records motion all the time and keeps several days of it, so Touch Grass never tracks a Walk live in the background: it stores only the Walk's start instant and, whenever it becomes active, reads back the motion records for the Walk's whole time range and recomputes everything.
Walking minutes are the time covered by Core Motion activity records (`CMMotionActivity`) classified as walking or running, which the coprocessor derives from the same built-in sensors as its step count (`PLAT-03`, `OQ-01`).
A pure function, `WalkingEngine`, turns those records into walking intervals, walking minutes, and any automatic end, so a rebuilt Walk is identical to one watched live and every rule is pinned by fixtures.

## Considered Options

- Step counts from `CMPedometer` in fixed time buckets: aggregates only, so stops shorter than a bucket blur into walking and the 10% accuracy target (`WALK-04`) would depend on bucket size; rejected as the primary signal, and available to M1's field report as a cross-check if accuracy falls short.
- Live tracking in the background: needs a background mode or location, both ruled out.
- Storing walking minutes as they are counted: a suspended app counts nothing, so the stored value would be wrong exactly when it matters.

## Consequences

- The classification has some latency at transitions, and the field report (`docs/field/m1-field-protocol.md`) measures whether it meets `WALK-04`; the engine's minimum confidence and idle threshold are tunable values for that reason.
- Core Motion keeps about seven days of records, so a Walk left open for longer than that cannot be fully rebuilt; the idle rule (`WALK-06`) ends real Walks long before then.
- If the records cannot be read mid-Walk (for example motion access was turned off), the Walk holds its last saved walking time and neither counts nor ends itself until the records are readable again or the Walker taps Finish.
