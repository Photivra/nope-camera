# Group CD notes: Details in the Compare bar and the Details page's bar (#242, decision 128)

Branch `n110f-CD`, from `cc2a7ff2`. Built from the design round's diagnosis (the Compare bar's
Details was a dim icon in the tint, measured at 1.39:1 on the dark glass with Standard), plus two
items the design listed as other bugs, which the owner wants in 1.1: Night Mode glass on Details
and on the Details page's back button, and a "?" on the Details page that opens the Compare topic
(owner decision of 2026-12-09; decision 128: back, "?" and Done).

## What changed

- Details is the word "Details" in the screen's text color (`NopeColor.primaryStyle`; the night
  ink in Night Mode), with the plain button style so that in Night Mode, without the glass, the
  word's own frame is a 44-point-high target.
- Outside Night Mode the word has a 4-point inset a side inside its glass
  (`ComparisonScreen.detailsGlassInset`): with the plain style and no inset the capsule was 61.7
  points wide around 51.7 points of ink, the letters 4.7 to 6 points from its ends (review of
  `3f78e625`). In Night Mode there is no inset, so the word starts on the bar's margin.
- In Night Mode neither Details nor the Details page's back button has the system's gray glass,
  as the "?" (`HelpToolbarItem`) hasn't.
- The Details page shows back, "?" (the Compare topic, `screen.comparison`) and Done.

## Measured (iPhone 18 Pro and iPad Air 11-inch (M4) Simulators, iOS 27.2, Debug)

`testCompareBarButtonsAreReadable`, in light, dark, Hot Pink, White, Night Mode and Night Mode
right to left:

| | iPhone | iPad |
| --- | --- | --- |
| Details element, outside Night Mode | 61.7 x 44 | 62 x 44 |
| Details element, Night Mode | 53.7 x 44 | 54 x 44 |
| Glass around Details, light and dark | 69.7 | 70 |
| Glass around Details, Hot Pink and White | 71 | 71 |
| Ink inset inside the glass (51.7 points of ink) | 9 to 9.7 a side | 9 to 9.7 a side |
| Details contrast | 16.29:1 light and dark, 20.65:1 Hot Pink, 16.73:1 White, 5.25:1 Night Mode | same |
| Details center against the title's | 0.0 | 0.2 |
| Back on Details | 44 x 44; 15.66:1, 5.25:1 Night Mode | same |
| "?" on Details | 15.48:1, 11.70:1 Hot Pink, 5.25:1 Night Mode | same (17.26:1 White) |
| Done on Details | 6.49:1, 5.03:1 Night Mode | same |

Details at the largest text size: see docs/TESTING.md (`isCompareBarTextFinding`).

## For the owner

- Confirm the narrow audit exception `isCompareBarTextFinding` (docs/TESTING.md); earlier
  exceptions of this kind were owner decisions.
- Device check: in Night Mode the Details page's back button is the app's own, so going back with
  a swipe happens when the drag ends, not following the finger, and there is no long-press back
  menu on that page. Other pushed pages keep the system's back button with gray glass in Night
  Mode; a consistent pass is for a later release.
- Not in this group: the text under the zoom buttons and the divider's color (TT).
