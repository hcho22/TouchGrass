# Plant art handoff

The Plant's art lives in dedicated image slots in the app's asset catalog, so final art replaces the placeholders without any code change (`OQ-34`, `PLANT-11`).
Until the project owner's art arrives, every slot holds a simple flat placeholder drawn as SVG.

## Where the slots are

Each slot is one image set in `TouchGrass/Resources/Assets.xcassets/Plant/`.
The `Plant` folder provides a namespace, so the app asks for `Plant/<slot>`, such as `Plant/SaplingWilting`.
`PlantLook.assetName` in `TouchGrass/Domain/PlantLook.swift` is the only code that names a slot, and `PlantLookTests` checks that the catalog holds exactly one slot per look and that every slot loads.

## The 20 slots

| Slot | Shown when |
| --- | --- |
| `Seed` | Before the first Walked day, with 0 Growth (`PLANT-04`); the seed never wilts. |
| `Sprout` | Growth 1 to 2. |
| `SproutWilting` | A sprout while it is Wilting. |
| `GrassTuft` | Growth 3 to 6. |
| `GrassTuftWilting` | A grass tuft while it is Wilting. |
| `Seedling` | Growth 7 to 13. |
| `SeedlingWilting` | A seedling while it is Wilting. |
| `Sapling` | Growth 14 to 29. |
| `SaplingWilting` | A sapling while it is Wilting. |
| `YoungTree` | Growth 30 to 59. |
| `YoungTreeWilting` | A young tree while it is Wilting. |
| `Tree` | Growth 60 to 99. |
| `TreeWilting` | A tree while it is Wilting. |
| `FloweringTree` | Growth 100 to 364. |
| `FloweringTreeWilting` | A flowering tree while it is Wilting. |
| `AncientTreeSpring` | Growth 365 and up, in spring (`PLANT-05`). |
| `AncientTreeSummer` | Growth 365 and up, in summer. |
| `AncientTreeAutumn` | Growth 365 and up, in autumn. |
| `AncientTreeWinter` | Growth 365 and up, in winter. |
| `AncientTreeWilting` | An ancient tree while it is Wilting, in every season. |

The Growth ranges follow the thresholds in `GrowthRules.stageThresholds`; if those are tuned, the ranges move with them and the slots stay the same.
Seasons are meteorological and follow the calendar month: March to May is spring in the Northern Hemisphere, and the Southern Hemisphere is six months on.
The hemisphere comes from the phone's region setting, never from location, with the Northern Hemisphere as the fallback (`OQ-27`).

## Size and format

- Square canvas, drawn for 512 by 512 points, with a transparent background.
- The Plant stands on its patch of ground with the ground line about 86% of the way down (y = 440 of 512), centred horizontally, so every stage sits on the same spot and the Plant grows upwards between stages.
- Leave about 4% clear at the top so the tallest stages are not clipped.
- The app shows the art at up to 240 pt on Home, 320 pt on the Plant screen, and 240 pt on the finish screen, on a pale green circle, so it must read on that circle in light and dark appearance.
- Preferred format: SVG or PDF with "Preserve Vector Data" on, as the placeholders use, so it stays sharp at every size.
  PNG also works: supply 1x, 2x, and 3x renditions of the 512 pt canvas (512, 1024, and 1536 pixels square).

## Wilting variants

Wilting must be visible from the shape, not only the colour (`A11Y-03`): drooping leaves or branches, a lean, fallen leaves.
The placeholders also shift to a dry olive palette, and the app always shows the word "Wilting" beside the Plant as well.

## Replacing a placeholder

1. Open the slot's folder, such as `Plant/SaplingWilting.imageset`.
2. Replace the placeholder file with the final art, keeping the slot's name.
3. If the file name or format changes, update the `filename` entries in that folder's `Contents.json`, or drop the files onto the slot in Xcode's asset catalog editor, which does it for you.
4. Build and run the tests: `PlantLookTests` fails if a slot is missing or does not load.

To see every stage, run a debug build with a seeded history, for example `-TGSeedProgress "w20 m1" -TGPlantName Fern` for a Wilting sapling, and open the Plant screen (see the README's debug launch arguments).
