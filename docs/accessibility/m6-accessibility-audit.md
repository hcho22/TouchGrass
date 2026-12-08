# M6 accessibility audit

- Task: M6-T1, "Accessibility audit and fixes".
- Date: 2026-12-08.
- Build: the Debug build of this change, on an iPhone 17 Pro simulator with iOS 26.5.
- Against: `A11Y-01` to `A11Y-07` in [the PRD](../prd/v1.md), and WCAG 2.2 AA for contrast (`A11Y-03`).
- Screen names follow [FEATURE_MAP.md](../../FEATURE_MAP.md).

## How every screen was checked

`TouchGrassUITests/AccessibilityAuditUITests` walks through every screen and runs Xcode's accessibility audit, the same checks as the Accessibility Inspector's audit, on each one, keeping a screenshot of every screen so each finding can be looked at by eye.

It audits the appearance the simulator is set to, since switching the appearance from inside a test does not take effect in the iOS 26 simulator, so it runs four times:

| Pass | Simulator appearance | Text size | Audits |
| --- | --- | --- | --- |
| 1 | Light | Default | Contrast (`A11Y-03`), hit regions (`A11Y-05`), element detection and descriptions (`A11Y-01`), traits |
| 2 | Dark | Default | The same |
| 3 | Light | Accessibility XXXL | Everything above, plus Dynamic Type and clipped text (`A11Y-02`) |
| 4 | Dark | Accessibility XXXL | The same |

At the default size the audit can only predict how text would behave at larger sizes, so the Dynamic Type and clipping checks run at the largest size, where they test the real layout.
Each pass is one command, here pass 4:

```sh
xcrun simctl ui "$UDID" appearance dark
TEST_RUNNER_TG_APPEARANCE=dark TEST_RUNNER_TG_CONTENT_SIZE=UICTContentSizeCategoryAccessibilityXXXL \
  xcodebuild -project TouchGrass.xcodeproj -scheme TouchGrass -destination "id=$UDID" CODE_SIGNING_ALLOWED=NO \
  -only-testing:TouchGrassUITests/AccessibilityAuditUITests test
```

Any issue the audit raises fails the test, unless the test's `accepted` list names it with the reason it is not a defect; every accepted item is listed below with its reason.
CI runs pass 1 with the rest of the UI tests on every pull request.

The screens audited, in all four passes:

| Area | Screens |
| --- | --- |
| Onboarding | Welcome to Touch Grass, Name your Plant, When should we nudge you?, You're all set |
| Home | Home with the Streak Freeze banner and a Wilting Plant, Home, Home with Back to your Walk |
| Plant screen | The Plant screen, and the same screen scrolled to Cover a date ahead |
| Walk | Walk in progress, Walk in progress with Today's bar is met, Sightings come from the camera, Sighting camera, Sighting saved card, Finish screen |
| Journal | Journal calendar, Day view, Sighting detail, Save Sightings to Photos, Sighting grid, Your Journal is waiting |
| Settings | Settings, Rename your Plant, Beta measures (and scrolled to What sharing sends), Delete everything? |
| Permissions | Touch Grass counts real walking, Motion access is off |

System alerts and confirmation dialogs (Finish this Walk?, Cover with a Streak Freeze?, Delete this Sighting?) are drawn by iOS, which owns their contrast and text sizes; the test keeps a screenshot of the first two instead of auditing them, since an audit over an alert also scores the dimmed screen behind it.
The debug-only Field log is not shipped and was not audited.

## Results

All four passes end with no open issue.

### Defects found and fixed

| Finding | Requirement | Fix |
| --- | --- | --- |
| Secondary text, such as the Streak tile labels, "5 more Growth", the Today status line, the Streak Freeze banner's body, and the hints on every card, was the system's secondary grey on the grey cards: 4.0 to 4.4:1, and "10 walking minutes and one Sighting make today a Walked day." failed outright. | `A11Y-03` | A theme colour, `Theme.secondaryText`, that meets AA on the cards and the screen in both appearances (about 6.8:1 light and 7.8:1 dark on the cards), used for all secondary text and icons. |
| Settings' and Beta measures' section headers and footers were the system's grey on the grouped background, just under 4.5:1. | `A11Y-03` | The same theme colour. |
| Green text on the pale green buttons and badges, such as "Spend a Streak Freeze", "Completed Walk", and "Cover", measured about 4.1:1 in the light appearance. | `A11Y-03` | The accent green, light appearance only, went from #1E7F45 to #186B3B (about 5:1 there); white text on green buttons gains contrast too. |
| The red of Delete on the Sighting saved card and of Delete all data was the system red, under 4.5:1 on white and on its own tint. | `A11Y-03` | `Theme.destructive`, a deeper red in the light appearance and a lighter one in the dark. |
| The empty Streak Freeze slots were a 35% grey snowflake, under the 3:1 a meaningful graphic needs, and told apart from a held one only by colour. | `A11Y-03` | A dashed circle in the secondary colour: the shape says it as well as the colour. |
| A Walked day's white date number in the Journal calendar was over a 28% dark scrim, which a bright photo brought under 3:1. | `A11Y-03` | A 50% scrim, which keeps it at 3.9:1 or more even over a white photo. |
| The Back to your Walk bar's minutes line was faded to 85%. | `A11Y-03` | Full opacity. |
| The camera's close button and Sighting count sat on a 45% dark backing, which a bright scene washes out. | `A11Y-03` | A 60% backing. |
| At the largest text size, Home's Growth Stage and its Wilting badge shared a row, and both broke mid-word ("Seedlin / g", "Wilti / ng"). | `A11Y-02` | At accessibility sizes they stack. |
| At the largest text size, the Lookalike field's placeholder showed only "What does…". | `A11Y-02` | At accessibility sizes the field shows no placeholder; the label above it already says "What does it look like?" in full. |
| An Honour Walk's copy and Home talked about walking minutes to Walkers whose Walks count elapsed time (found in the voice review). | `A11Y-01`, `VOICE-02` | Honour Walk copy, see [the voice review](../voice/m6-voice-review.md). |

### Accepted, with reasons

| Issue | Screens | Why it is not a defect |
| --- | --- | --- |
| Contrast of content passing under the navigation bar or under a pinned button at the bottom | Home, Plant screen, Day view, Beta measures, Delete everything?, Sighting saved card | iOS fades scrolled content under those bars on purpose (the scroll edge effect); the same content reads at full contrast once scrolled clear. The test sets aside only text and images in those bands, and a button only when it straddles a band's edge, so pinned controls such as Start a Walk are still checked. |
| Contrast reported with no element on a screen audited scrolled partway down | Home, Plant screen scrolled to Cover a date ahead, Beta measures scrolled to What sharing sends | The same elements pass at rest on the unscrolled pass of the same screen, and the screenshots show every flagged text at full contrast. |
| The camera's Sighting count is dimmed while the Sighting saved card is open | Sighting saved card | The card's scrim covers the camera on purpose; the count reads at full contrast as soon as the card closes. |
| A Walked day's date number "nearly passes" | Journal calendar | Bold white over the darkened photo is large text, which needs 3:1, and the scrim keeps it at 3.9:1 or more. |
| The calendar's date numbers stop growing past xxxLarge | Journal calendar | The month grid keeps seven columns; each date's VoiceOver label and the selected-date panel under the grid say everything a cell shows, at every text size. |
| Save is greyed out | Rename your Plant | It is disabled until the name changes, and WCAG 2.2 exempts inactive controls from contrast. |
| Save does not grow past a size | Rename your Plant | It is the system navigation bar's button, whose size iOS caps; a long press shows it in the system's Large Content Viewer. |
| An unnamed element of type Other | Rename your Plant | It appears only while the keyboard is up, and the keyboard's suggestion strip is empty because autocorrection is off for Plant names; the name field itself is labelled. |
| "May be clipped at larger Dynamic Type sizes", reported with no element | Settings, Beta measures scrolled | A prediction for sizes beyond the largest one; the screenshots show every line whole. |
| A Lookalike ending in an emoji is "clipped" | Day view | The emoji's glyph rises above its line box; the text wraps and shows whole in every screenshot. |

## Requirement by requirement

- **`A11Y-01` VoiceOver descriptions:** the audit found no control without a description in the app's own screens.
  A Sighting's VoiceOver description is its Lookalike, or "Sighting taken" and its capture time without one (`journal.sighting.accessibility`), on the grid, the day view, the calendar panel, and the detail screen; the Plant's says its name, Growth Stage, and Wilting state.
- **`A11Y-02` Dynamic Type:** every screen was audited and photographed at Accessibility XXXL; the two layouts that broke were fixed, and nothing essential is hidden or truncated.
  The calendar grid stops growing at xxxLarge on purpose, as above.
- **`A11Y-03` contrast and colour:** fixed as above.
  Colour is never the only signal: Wilting has a badge with a drop and the word, the Honour mark is a raised hand, a covered date a snowflake, a date with only Unfinished Walks a dot, held Streak Freezes a snowflake against a dashed circle, and every Walk outcome a word.
- **`A11Y-04` Reduce Motion:** every animated view reads the Reduce Motion setting (the finish screen's celebration and growing Plant, the Walk screen, the Sighting saved card, and the Saved to Photos pill), and with it on they change without movement, as built in M4-T7; nothing in M6 added an animation.
  No UI test switches Reduce Motion on, so the field protocol checks it on a real iPhone (section 6).
- **`A11Y-05` hit areas:** the audit's hit-region check passes on every screen.
- **`A11Y-06` the camera with VoiceOver:** the shutter is a button named "Take a Sighting", the close button "Close camera", and every capture posts the announcement "Sighting saved" as the card appears (`SightingCameraFlow`).
  The field protocol confirms it with VoiceOver on a real iPhone, since the simulator has no camera ([m6-field-protocol.md](../field/m6-field-protocol.md), section 6).
- **`A11Y-07` haptics:** every haptic comes with a visible change at the same moment:

  | Haptic | Where | The visible change with it |
  | --- | --- | --- |
  | Success | Walk in progress, when the bar is met | The ring completes and Today's bar is met appears. |
  | Success | Finish screen, for a Completed Walk | The finish screen itself, with the Plant growing into view. |
  | Success | Home, when a Streak Freeze is spent | The Streak Freeze banner goes and the Plant stops Wilting. |
  | Success | Plant screen, when a date ahead is covered or taken back | The date's row changes to Covered, or back to Cover, and the snowflakes change. |

  No haptic is the only signal of anything, and the app plays none without one of these changes.

## What a real iPhone still checks

The simulator cannot run VoiceOver end to end or use a camera.
[The M6 field protocol](../field/m6-field-protocol.md), section 6, has the Walker complete onboarding and a Walk with VoiceOver on at the largest text size, take a Sighting with VoiceOver, and feel for every haptic, and the report records the result.
