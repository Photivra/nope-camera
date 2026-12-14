# Group HB notes: the Help "?" button and the sheets' top bar (#242), Appearance's Done (#234)

Branch `n110f-HB`, from `int-1.1.0` (`a9ae29bf`). Plan `docs/plans/1.1.0-final.md` on
`plan-1.1.0-final`: sections 3.21 and 3.29, HB's row in 5.2, 6, acceptance check 17 and decisions
128 and 129. Design `docs/design/release-1.1-final.md`, sections 19 and 27, with the figure
`release-1.1-final/help-button.html`.

## The report, reproduced in the Simulator

Reproduced on an iPhone 18 Pro Simulator (iOS 27.2) with the new `BarButtonUITests`, before any
change, by cutting each bar button out of a screenshot and measuring it as
`AppearanceMeasuredUITests` measures the themes (`MeasuredContrast`).

| Where | Appearance | "?" measured | Back | Done |
| --- | --- | --- | --- | --- |
| Formats (Settings page) | light | 19.66:1 | 17.56:1 | — |
| Formats (Settings page) | dark | **1.85:1** | 11.35:1 | — |
| Settings list | dark | **1.85:1** | — | 5.69:1 |
| Appearance (camera sheet) | dark | **1.85:1** | — | 5.69:1 |
| Pro Tools (camera sheet) | light and dark | **no mark found** (under 1.5:1) | — | a row at the foot |
| Light Meter (pushed in Pro Tools) | light and dark | **no mark found** | 15.66:1 | none |
| Every page | Hot Pink, White, Night Mode | 5.25:1 to 17.08:1 | 3.90:1 to 18.84:1 | 5.03:1 to 18.00:1 |

**Cause, as measured:** the mark was `questionmark.circle` in the tint (`.tint(nil)` outside Night
Mode). On the system's glass it was drawn near black whatever the screen's appearance: black on
the light glass of a light Settings page passes, but on the dark glass of a dark Settings page and
of the camera's sheets, which are dark in either system setting (`ScreenAppearance.camera`), it
is dark on dark. The back mark, drawn by the system in the bar's label color, was white there.
The themes passed because a theme sets the tint and the text color itself.

**The "?" above the title's line was not reproduced.** On every page measured, in every
appearance, the mark's vertical center was within 0.5 points of the title's (the title's
frame), before and after the change. It was seen on the owner's phone; the device check of
acceptance check 17 looks for it again. The test now holds it within 1 point.

**Sizes, as measured:** XCTest reports a glass bar item as its 36 by 36 point content, Done and
"?" alike (Appearance's Done, 36 by 36, was the case #234 named); the back button reports 44 by
44. The glass circle the system draws around the content measures 44.3 to 45.7 points across in
the screenshots, and a tap 20 points below Appearance's Done's center, outside the 36-point
element and inside the glass, closes the sheet. Without the glass (the "?" in Night Mode) the
element is now 44 by 44.

## What is built

- **`Sources/NopeUI/HelpLink.swift`:**
  - New `HelpMark`, the mark of `HelpButton` and `HelpHomeButton` (decision 129): the plain
    `questionmark`, in `NopeColor.primaryStyle` (the system's primary color with Standard, the
    theme's text color in a theme) or the night ink in Night Mode, not the tint, at the bar's own
    symbol size and weight, as the back mark and Done's check are drawn; at least 44 by 44 points
    (`nopeHitTarget()`). Names, hint and identifiers are unchanged.
  - New environment value `closeSheet`. `sheetHelpButton(_:)` on a sheet's root passes the
    sheet's dismiss to the content below it; `HelpToolbarItem` takes it (`closeSheet:`) and then
    puts the sheet's Done after the "?", so a pushed page shows back, "?" and Done, and Done
    closes the whole sheet (decision 128, design 19). The Help topic sheets presented from here
    start again with none.
  - The help map's example in `sheetHelpButton(_:)`'s comment is `sheet.manualTools` (handed by
    RT, plan 5.2).
- **`Sources/NopeUI/FormatChip.swift`, `DoneButton` only:** its content is at least 44 by 44
  points (`nopeHitTarget()`); its comment says it is in the top bar of every sheet.
- **`App/NopeAppUITests/BarButtonUITests.swift`** (new, two tests, five launches a device):
  light and dark; Hot Pink, White over the dark setting, and Night Mode. Each launch measures
  the Formats page, the Settings list, Appearance, Pro Tools and the Light Meter pushed in it:
  every bar button's mark at 3:1 or more against the most common color in its frame, its
  vertical center within 1 point of the title's, and its target at least 44 by 44 (the element,
  or where the element is the glass's 36-point content, the glass measured from the screenshot).
  Appearance's Done is tapped 20 points below its center. The Light Meter's Done must close the
  whole sheet.
- **`App/NopeAppUITests/HelpLinksUITests.swift`:** on every sheet whose "?" it opens, Done, when
  the bar has it, is after the "?" and on its line.
- **`manual/en-US/get-help.md`:** one sentence on the question mark at the top of a page or
  sheet, two A to Z entries, and the two test files. The topic is at its 250-word limit, so the
  sentence is short; a picture of the "?" would need a `ManualShotsUITests` test and an entry in
  `manual/shots.json`, which aren't HB's files, and isn't added.

## Measured after the change

On the iPhone 18 Pro Simulator every "?" measures 11.35:1 or more outside Night Mode (15.48:1 on
the camera's dark sheets) and 5.25:1 in Night Mode; back, Done and "?" are centered on the title's
line within 0.5 points. On the iPhone and the iPad Air 11-inch (M4) Simulators every bar button's
target measures 44.0 to 46.0 points, and `BarButtonUITests` (3:1, 1 point, 44 points) and
`HelpLinksUITests` pass on both.

## Handed to other groups (decision 128 (a))

- **RT, `ManualToolsSheet.swift` (`ProToolsSheet.swift` before the rename):** remove the Done
  section at the foot of the form, with its comment about the audit; add Done to the bar:

  ```swift
  .toolbar {
      ToolbarItem(placement: .confirmationAction) {
          DoneButton { dismiss() }
      }
  }
  ```

  before `.sheetHelpButton("sheet.manualTools")`; and give the Light Meter row's destination the
  sheet's Done: `LightMeterSheet(model: model).environment(\.closeSheet, dismiss)`. (A
  `NavigationLink` destination takes its environment from the navigation stack, not from the
  link, so the value `sheetHelpButton` sets on the root's content doesn't reach it: measured, no
  Done appeared until this line was added.) Both were tried on this branch and reverted: with
  them, every check of `BarButtonUITests` passes. `BarButtonUITests` holds the two findings as
  a strict expected failure (`awaitingRT`); RT deletes `awaitingRT`, its two `awaiting:`
  arguments and the `XCTExpectFailure` wrapper when the lines are merged, and changes "Pro Tools"
  to "Manual Tools" in the file with its sweep.
- **MC, `BracketControls.swift` and `IntervalControls.swift`:** remove the Done row at the foot
  of each sheet and put `DoneButton { dismiss() }` in a `ToolbarItem(placement:
  .confirmationAction)` on the same view as `.sheetHelpButton(...)`, before it. The helpers that
  close those sheets in the UI tests (`closeBracketSettings` and the interval sheet's) then tap
  the bar's Done.
- **Every Tag (`PhotoDetailsTags.swift`, at integration or the file's next owner):** a page
  pushed in What's in This Photo, it calls `HelpToolbarItem` directly and so shows no Done. To
  match design 19, `EveryTagSection` reads `@Environment(\.closeSheet)` and passes it on its
  destination (`.environment(\.closeSheet, closeSheet)`), and `EveryTagPage` passes its own to
  `HelpToolbarItem(..., closeSheet:)`.
- **TT:** `underMinimumTargets["appearance.done"]` in `ManualShotsUITests.swift` can go with the
  rest of that list; this branch measures Appearance's Done's target at 44 points or more.

## Not done, and why

- **Increase Contrast** can't be turned on from a UI test (as `MeasuredContrast` says); the mark
  is the text color, which Increase Contrast only darkens or lightens further.
- **The fallback of 3.21's risk** (`NopeIconButtonStyle` in the bar) wasn't needed: the system's
  glass reached 3:1 in every appearance measured.
