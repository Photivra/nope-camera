# Group S: Camera rows (#169)

Branch `n110-S`, from `int-1.1.0` at `883a567` (T1 and group B merged). Plan: [1.1.0.md](../1.1.0.md), 3.41, 5.4c (wave 1 notes), 5.6 and section 6's row for #169; design: [release-1.1.md](../../design/release-1.1.md), section 25, and the figure `release-1.1/camera-rows.html`. No owner decision is specific to this group.

No setting, no flag, no Q tile, no new string.

## What changed

- **`Sources/NopeUI/DriveStrip.swift`**
  - The words are `NopeSpace.xs` (8 pt) apart in the fitted rows (padding 12, then 8) and in the scrolling row. The sideways symbols row is 8 pt apart too (a symbol's capsule can be narrower than its 44 pt target, so its shapes are at least 8 pt apart). The scrolling layout's rows keep their 12 pt.
  - The scrolling row has `.edgeFade(axis: .horizontal)` and the identifier `driveStripScroll` (for the UI tests; no VoiceOver change). The selected word is still scrolled to the center, so it is clear of the fade, or at an end, where there is none.
  - With 8 pt gaps the six words no longer fit the row of a 402-point iPhone at the default text size: the row scrolls and Astro is cut by the fade at the start, as the design's figure B draws it. On iPad they fit.
- **New `Sources/NopeUI/EdgeFade.swift`**
  - `EdgeFadeRule.edges(offset:contentLength:containerLength:)`: the fade at each end, 0 to 1, growing over the first 16 pt of content beyond that end; none within 0.5 pt (a row that exactly fills its container). `edges(…, reduceTransparency:)` gives none with Reduce Transparency. `Edges.sides(in:)` mirrors the ends right to left.
  - `View.edgeFade(axis:)`: reads the scroll position with `onScrollGeometryChange` and masks the scroll view with an alpha mask (`EdgeFadeMask`, drawn by screen side, hidden from accessibility, no hit testing). Right to left was checked in the UI test: SwiftUI reports the offset from the leading end, and the fade is on the left at the start.
  - `EdgeFadeRule.length` (16) stands in for the design's `NopeSize.edgeFade` (see hand-offs).
  - Debug builds only: `-NopeSimulatedReduceTransparency YES` draws the fade as with Reduce Transparency (`EdgeFadeRule.simulatesReduceTransparency`, read from the launch arguments' defaults domain, compiled out of Release). The system setting has no launch argument, so the UI test needs it. It simulates a setting and switches no feature.
- **New `Sources/NopeUI/ReadoutValueLayout.swift`**
  - `ReadoutValueLayout` (a `Layout`) measures the readout's forms and draws one: (1) the full value; (2) scaled, to 85% at most (`minimumScaleFactor(0.85)`); (3) for ISO only, "ISO" beside the mode letter over the number. It picks the first that fits with at least 4 pt on each side; its ideal width keeps 8 pt. Offered no width, it answers its narrowest form at 4 pt, which the row reads. `form(fullWidth:unitBesideModeWidth:tileWidth:)`, `idealWidth`, `minimumWidth` are the pure parts.
  - `ReadoutValue` and `ReadoutModeLetter` draw the forms; unchosen forms get no size and are clipped. The readout stays one accessibility element, so VoiceOver reads the same label and value in every form.
- **`Sources/NopeUI/ManualControlsView.swift`**
  - `ReadoutLabel` draws `ReadoutValue` (it still takes back the tile style's 8 pt padding). `ControlReadout` passes ISO's unit and number separately (`"ISO"` is `ControlText.name(.iso)`, not a new string); the full value string is unchanged.
  - `ReadoutRowLayout.arrangement(ideals:minimums:width:spacing:)`: one row is tried with the ideal widths (as before, with the existing 4 pt margin), then with every value whole at 4 pt, then with each readout's narrowest form, before two rows. Without `minimums` it is exactly the old function, so `ManualControlsTests` passes unchanged.
- **`Sources/NopeUI/ManualControlsList.swift`:** not changed. At the largest text size the ISO value "12,096" is shown whole in its stepper row (checked in the UI test); its row has 12 pt of padding.

## Tests

- **Unit, new `Tests/NopeUITests/EdgeFadeTests.swift`:**
  - `EdgeFadeTests`: the 16 pt length; no fade for a row that fits or exactly fills; trailing only at the start, leading only at the end (and after a bounce), both in the middle; the fade grows with the content beyond; Reduce Transparency gives none; left to right and right to left sides; the modifier and mask draw on both axes and directions.
  - `ReadoutValueLayoutTests`: the insets and scale; a short value in full; a five-digit ISO whole at 4 pt, scaled, then with its unit moved up; a value without a unit stays scaled; the narrowest tile; the ideal tile is the text plus 16 pt (measured with `ImageRenderer`); every form draws at any width; the row's three tries and its two rows.
- **UI, `App/NopeAppUITests/CameraSpacingUITests.swift`:**
  - `testCameraRowsKeepTheirGapsAndInsets`: Astro (the simulated wide lens's highest ISO, "ISO 12,096"; no new launch argument was needed) with the Manual bar open, at the default and the largest text size, in Night Mode and right to left: neighboring drive words at least 8 pt apart (side by side, or one above the other in the scrolling layout); each readout's text at least 4 pt inside its tile, measured from a screenshot of the tile (the brightest pixels, away from the outline and corners); the ISO readout's VoiceOver value is "Manual, 12,096"; at the largest size the value is whole in the list; audits.
  - `testDriveStripFadesTowardHiddenWords` (iPhone): left to right and right to left, the brightest pixel in the outer 4 pt of the edge that hides words is under 60% of the same pixel with Reduce Transparency (simulated), which is at full strength (over 190); the opposite edge is not faded; the cut word is hittable, a tap on its shown part selects it and scrolls it clear of the fade; the row scrolls to Astro, which is wholly in view and hittable; audit. On iPad: every word is offered and the strip does not scroll.
  - `NopeAppUITests.driveStripWord` (outside S's file list, see hand-offs) scrolls a word wholly into the strip's sideways row before it is tapped: a tap goes to the middle of the frame, which for Astro is now outside the row.
  - Both tests are in `scripts/ui-test-shards.txt` with estimated times (twice the local time, in the shards with the least time on each device).

### Results (2026-11-29, iOS 27.2 Simulator, Xcode 27.2, slot 4: "n110 slot4 iPhone" (iPhone 18 Pro) and "n110 slot4 iPad" (iPad Air 11-inch (M4)))

- `xcodebuild build-for-testing`, scheme `NopeApp`, generic iOS Simulator: passes.
- Unit tests, scheme `NopeKit-Package`, with coverage and the atomic counters: the first run failed one new test (`theNarrowestTileHoldsTheNarrowestForm`, a test bug: an integer literal compared with a `CGFloat`); fixed, and the three affected suites (`EdgeFadeTests`, `ReadoutValueLayoutTests`, `ManualControlsTests`, 30 tests) pass. The other bundles passed in that run: 56, 35, 1,151 and 129 tests. `scripts/check-coverage.sh`: 100% of lines and regions (NopeCore 9,039/9,039 lines, 4,807/4,807 regions; NopeCapture, NopeDevelop, NopeSigning 100%).
- `check-architecture.sh` (color lint), `check-security.sh`, `check-manual.sh`, `ui-test-shards.sh check`: pass.
- New UI tests, once each with `run-ui-test-shard.sh --only`:
  - iPhone: both pass. Readout text from the tile's sides, in Astro: ISO 5.0 and 5.3 pt (full value in a 72 pt tile, the "whole at 4 pt" try), the others 8.3 to 21.7 pt; the same in Night Mode and right to left.
  - iPad: both pass.
- Affected existing UI tests: every UI test that taps a drive word or uses the readouts (81 tests, found by searching the test files for the drive strip's words, its helpers and the readouts), once each:
  - iPhone: 78 passed, 3 failed. `testAstroCardsCoverage` and `testAstroFromStrip` tapped Astro through their own private helpers, outside the row that now scrolls; `testManualDialForEachControl`'s aperture audit, which does not skip element-less findings as the shared `audit` does, reported "Text clipped" with no element. The same failure with ISO's unit form removed ruled that form out; the assumption, not proven, is that it is the word cut by the strip's edge. Fixed in the test files (commit `UI tests: scroll drive words into the strip's row`), then the three passed, and the 24 affected tests of the three changed files passed again (1 skipped, iPad only).
  - iPad: the 81 and the two new tests: 77 passed, 6 skipped (iPhone only), none failed.
- Not run: the narrowest supported iPhone (no slot device is narrower than 402 pt; see the question below), the full shards, the watch tests.

## Strings

None added. "ISO" in the unit-beside-mode form is the existing untranslated `ControlText.name(.iso)` (design, 39.2: "Groups R, B, S, N and Z add no string").

## Hand-offs

- **Integration (tokens):** add `NopeSize.edgeFade` (16) to `DesignTokens.swift` (with its row in `NopeSize.all`) and to docs/design/tokens.md, and replace `EdgeFadeRule.length` with it (EdgeFade.swift and `EdgeFadeTests.theFadeIsTheDesignsSixteenPoints`).
- **Outside S's file list, needs the integrator's or owner's OK** (UI test files only; no app code):
  - `App/NopeAppUITests/NopeAppUITests.swift`: `driveStripWord` scrolls the word wholly into the strip's row through a new `scrolledIntoTheStrip`. Without it, UI tests that tap Astro on a 402-point iPhone tap outside the row now that it scrolls.
  - `CameraShellUITests.swift` (`driveWord`) and `DriveCardsUITests.swift` (`driveCardsWord`): the same, one line each.
  - `ManualControlsUITests.swift` (`auditApertureDial`): skips clipped text with no element, as the shared `audit` does. `scripts/ui-test-shards.txt` is a shared file by 5.1; the two lines are added here as group B did, so that `ui-test-shards.sh check` passes; the integrator may move them.
- **The simulated Reduce Transparency argument** is read in `NopeUI` (EdgeFade.swift), not by the app's debug tools, to stay inside S's files. The usual pattern is an environment value set by `App/NopeApp/NopeApp.swift`; the integrator may move it there.
- **Group MW (manual):** `manual/en-US/camera-screen.md`, "The drive strip": the row may scroll sideways on smaller iPhones, faded at the edge with more words; `manual/en-US/manual-controls.md`, "The readouts": a long ISO value may show "ISO" beside the A or M. Neither topic was changed by S.
- **Group MP:** `shot:camera-*` captures of the drive strip and the Manual bar show the new gaps once captured again.
- **Group LM (wave 2, `ManualControlsView.swift`):** `ReadoutLabel` now draws `ReadoutValue`; `ReadoutRowLayout` reads `minimums` from its subviews (each offered width 0).
- **Design:** redraw the camera screens with the drive strip and the readouts (`screens/camera-*`, `drive-astro`) once accepted; device check 36.
- **Integration:** list this file in `llms.txt` (or remove the notes as 5.6 says); `docs/api/` has no change (the new symbols are internal to `NopeUI`); a CHANGELOG line, for example: "The drive words are 8 points apart, a row that scrolls fades toward the words it hides, and a long manual value is never cut."

## Help topics affected (for MW)

- `manual/en-US/camera-screen.md` (#drive) and `manual/en-US/manual-controls.md` (#readouts), as above.

## Question

- **The narrowest supported iPhone.** The plan asks for the measurements on the narrowest supported iPhone; the Simulator slots have only iPhone 18 Pro (402 pt). Should a narrower device (for example a 375-point iPhone SE) be added to a slot, or is this left to device check 36?
