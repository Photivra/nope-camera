# Group B: Show Controls, quieter (#120)

Branch `n110-B`, from `int-1.1.0` at `8e40237` (T1 merged). Plan: [1.1.0.md](../1.1.0.md), 3.2, 5.3 and section 6's row for #120; design: [release-1.1.md](../../design/release-1.1.md), section 1, and the figure `release-1.1/eye-button.svg`; decisions 1 (a) and 2 (a), as the design draws them. No research waited on this group (4.5).

Behavior is unchanged. Only the resting look of Show Controls in clean view changes. No setting, no flag, no Q tile, no new string.

## What changed

- **`Sources/NopeUI/NopeButtonStyles.swift`**
  - New `NopeControlProminence` (`.standard`, `.quiet`).
  - `NopeControlAppearance` gains `outlineWidth` (default `NopeSize.outline`, so every existing call site and `FormatChip`'s own appearance keep 1 pt), and `NopeControlBackground` strokes with it.
  - `NopeControlAppearance.resolve` takes `prominence:` (default `.standard`). The quiet states are one pure function, `NopeControlAppearance.quiet(isNightMode:increaseContrast:)`:

    | State | Fill | Ring (1.5 pt) and symbol |
    | --- | --- | --- |
    | Normal | none | `NopeColor.quietControl` (`#767676` with Standard) |
    | Increase Contrast | `nil`: `resolve` falls through to the standard look (fill `#333333`, white eye, 1 pt `#B0B0B0` outline) | |
    | Night Mode | none | `nightOutlineUnderMultiply` (`#CC0000` under the multiply) |
    | Night Mode with Increase Contrast | none | `label` (`#FF0000` under the multiply) |

    Selected still wins over prominence; pressed is the shared press effect.
  - `NopeIconButtonStyle` gains `prominence:` (default `.standard`), passed to `resolve`.
  - The Debug button gallery (`-NopeButtonGallery`) has a new "Quiet icon" section: the quiet button ("Show Controls") and, beside it, `QuietIncreasedContrastSample` ("Show Controls, Increase Contrast"), which draws `resolve(prominence: .quiet, increaseContrast: true)` with `NopeControlBackground`, because the UI tests can't turn Increase Contrast on (the system setting has no launch argument). Gallery labels are fixed English sample words, as for the rest of the gallery, not catalog strings.
- **`Sources/NopeUI/DesignTokens.swift`:** `NopeColor.quietControl`, themed as T1 built the tokens: `themed(Color(white: 0x76 / 255), \.labelSecondary)`. `NopeSize.quietOutline` (1.5). Both are rows of tokens.md and in `NopeColor.all` and `NopeSize.all`.
- **`Sources/NopeUI/CameraReadyView.swift`:** `ShowControlsButton` only: `NopeIconButtonStyle(size: NopeSize.thumbnail, prominence: .quiet)`, and its doc comment records the layout check below. Label, hint, Voice Control name, size, place, Large Content Viewer, the shutter's VoiceOver action and the swipe are unchanged.
- **`docs/design/tokens.md`:** the two token rows, the Icon row of "Button types", and a "Quiet icon button" table with the four states and the theme rule.

### Each layout, for "only on solid black" (design, 1.2)

Read from `CameraReadyView.swift`: `thumbnailOrShowControls` is drawn in two places only, `shutterRow` and `controlColumn`.

- **Stacked** (iPhone, the iPhone Duo's outer display): the shutter row is its own row of the `VStack`, below `StackedMiddle`. When the bands overlay the picture (a 4.7-inch iPhone) only the lens row and drive strip go over it, in `.rowOverlay`; the shutter row never does.
- **Scrolling** (accessibility text sizes): the shutter row is pinned below the scroll view, outside it.
- **Column** (iPad, the Duo's inner display, wide windows): the trailing column, beside the picture, not over it.
- **Lock Screen camera:** `NopeCaptureExtension` hosts the same `CameraScreen`, so the same three layouts.

In every case the spot is on the camera's background (`NopeColor.cameraBackground`: black with Standard and in Night Mode, B in another theme), never on the picture or a material, so the quiet look applies everywhere and no layout keeps the old look. The iPhone sideways layout only turns the button upright (`uprightUnit()`); it stays in the shutter row. The Duo and the Lock Screen camera were not run in a Simulator by this group.

## Tests

- **Unit, `Tests/NopeUITests/DesignTokensTests.swift`:**
  - `DesignTokensTests`: `quietTokensMatchTheDesign` (`#767676` in dark and light, 1.5 pt); `quietColorsMeetContrastOnBlack` (calculated with the WCAG 2.2 formula on black: normal 4.62:1, at least 4.5; night 3.57:1 under the red multiply and night with Increase Contrast 5.25:1, each at least 3; quieter than the white symbol); `quietColorHoldsInEveryTheme` (for each of the nine provided themes, the palette's secondary text, which is the quiet color, is at least 4.5:1 on the theme's background). The existing `colorTokensMatchTheDesign` and `numericTokensMatchTheDesign` check the new tokens.md rows against the code.
  - `NopeControlAppearanceTests`: `quietIsARingAndSymbolInTheQuietGray`, `quietWithIncreaseContrastIsTheStandardLook`, `quietInNightModeIsRedWithNoFill` (with and without Increase Contrast), `selectedIgnoresProminence`, `standardProminenceIsTheDefault` (every idle fill, night or not, Increase Contrast or not: no other button changes), `theOutlineIsOnePointByDefault`; and the existing night test now checks the 1 pt width.
  - `NopeButtonStylesTests`: the style's default and quiet prominence; the gallery's new sample; `ShowControlsButton` draws and its action runs.
- **UI, new `App/NopeAppUITests/CleanViewContrastUITests.swift`** (an extension of `NopeAppUITests`, as the other UI test files are):
  - `testShowControlsIsQuietAndReadableInCleanView`: clean view from Q; the label is "Show Controls", the frame 52 × 52 pt, at least 44 and hittable; a screenshot of the frame shows no fill (the most common color is black) and `MeasuredContrast` gives at least 3:1 and less than 7:1 (the quiet gray, not the white symbol); the clean-view audit passes; the button brings the controls back.
  - `testShowControlsIsQuietAndRedInNightMode`: the same in Night Mode; no pixel in the frame that isn't red or black; at least 3:1 and less than 4.5:1 (the outline's red, not the full red); the audit passes.
  - `testShowControlsWithIncreaseContrastIsFullStrength`: in the gallery, normal and night: the Increase Contrast sample measures above the quiet sample; normal has the `#333333` fill and at least 7:1; night has no non-red pixel and at least 4.5:1.
  - All three are added to `scripts/ui-test-shards.txt` with estimated times (the shards with the least time on each device); `scripts/ui-test-shards.sh check` passes.

### Results (2026-11-29, iOS 27.2 Simulator, Xcode 27.2)

- `xcodebuild build-for-testing`, scheme `NopeApp`: passes on iPhone 18 Pro and on iPad Air 11-inch (M4) (the app, the Lock Screen camera extension, the widget extension, the watch app and both UI test bundles).
- Unit tests, scheme `NopeKit-Package`, on iPhone 18 Pro, with coverage and the atomic counters (TESTING.md, "Unit tests and coverage"): 1,634 tests pass on the first run (263, 56, 35, 1,151 and 129), the new ones included. `scripts/check-coverage.sh`: 100% of lines and regions (NopeCore 9,039/9,039 lines, 4,807/4,807 regions; NopeCapture, NopeDevelop and NopeSigning unchanged at 100%).
- `scripts/check-architecture.sh` (the color-literal lint included), `scripts/check-security.sh`, `scripts/check-manual.sh`, `scripts/ui-test-shards.sh check`: pass. `scripts/check-repo.sh`: fails only on `llms.txt` not listing the notes files (`MT.md`, `MW.md`, `T1.md`, and now this one).
- UI tests, once each with `scripts/run-ui-test-shard.sh --only` (no retry), from this branch's `build-for-testing` products: the three new tests and every existing test that enters clean view or audits the button gallery (16 in all: `testAfterAPinchControlsStayAndATapStillFocuses`, `testButtonTypesPassAccessibilityAudits`, `testCameraShellSideways`, `testCleanViewHidesControlsButKeepsTheShutter`, `testCleanViewHidesManualControlsButton`, `testCleanViewKeepsTheNoRAWWarning`, `testGuideCardIsHiddenInCleanView`, `testIntervalCardOpensSettings`, `testLightStaysOnWhileTakingPhotosAndTurnsOffFromItsPill`, `testQuickMenuTogglesStayOpen`, `testStartInCleanViewSetting`, `OverlayUITests/testHistogramAndReadoutShowWithTheManualControls`, `OverlayUITests/testPinnedReadoutStaysInCleanView`, and the three new ones).
  - iPhone 18 Pro (iOS 27.2): 16 passed.
  - iPad Air 11-inch (M4) (iOS 27.2): 15 passed, 1 skipped (`testCameraShellSideways`, iPhone only).
  - Measured from screenshots, the same on both devices: quiet 4.62:1, quiet in Night Mode 3.57:1, Increase Contrast 12.63:1 (white eye on the `#333333` fill), Increase Contrast in Night Mode 5.25:1. Each equals the calculated value of the design's table.
- Not run: the full shards and the watch tests (integration).

## Strings

None added. The label "Show Controls", its comment and its use as the shutter's VoiceOver action are unchanged (design, 39.2: "Groups R, B, S, N and Z add no string"). The gallery's sample labels are Debug-only fixed English, like the rest of the gallery, and are not interface text.

## Hand-offs

- **Group T2 (wave 3):** measure Show Controls in clean view in each provided theme in `AppearanceThemeUITests` (plan 3.2, "Themes"). `quietControl` is themed, so nothing in B's files needs editing for it. `quietColorHoldsInEveryTheme` already checks the calculated ratios.
- **Group R (#142, `NopeButtonStyles.swift` in wave 3):** `NopeControlAppearance` now has `outlineWidth` and `resolve` a `prominence:` parameter; Show Controls is never disabled (design 18, "Never disabled, so not in the table").
- **Group MP (manual screenshots):** `shot:camera-clean-view` (used by `manual/en-US/clean-view.md`) shows the old button until it is captured again.
- **Design:** redraw `docs/design/screens/camera-clean` and the clean-view figures for iPad, Duo and Night Mode (design 1.3, last item), once accepted.
- **Integration:** list this file in `llms.txt` (or remove the notes as the plan says); `docs/api/` has no change (the new symbols are internal to `NopeUI`); a CHANGELOG line, for example: "Show Controls in clean view is quieter: a gray ring and eye instead of a filled circle, at full strength with Increase Contrast."
- **On a device:** the measured contrast on a real screen in normal and Night Mode, and the Increase Contrast look with the system setting itself (the Simulator tests use the gallery for it).

## Help topics affected (for MW)

- `manual/en-US/clean-view.md`: the text names the button but not its colors, so no wording changes. Its `tests:` front matter could add `NopeAppUITests/testShowControlsIsQuietAndReadableInCleanView`, `testShowControlsIsQuietAndRedInNightMode` and `testShowControlsWithIncreaseContrastIsFullStrength`. Its figure is MP's (above).
- No other topic describes the button's look.

## The design lead's review (2026-11-29), and the owner's decisions

Verdict: merge. The owner decided that Increase Contrast keeps the 1 pt outline, and that Night Mode with Increase Contrast stays as built (a 1.5 pt ring and the eye in the full red, no fill). Review items, fixed in a new commit:

1. `quietControlReadsTheThemesSecondaryText` draws every provided theme through a `NopeThemeState.Store` of its own and expects `NopeColor.quietControl(drawing:)` to be the palette's secondary text (`#767676` with Standard and in Night Mode). `quietControl` now reads through `quietControl(drawing:)`, and `themed` has a `drawing:` form, so a test can pass its own store; the shared store stays Standard.
2. The two clean-view UI tests also sample the ring at 0, 90, 180 and 270 degrees (radius 26 pt less 0.75 pt, the strongest pixel across the ring's width) and expect each at least 3:1 against the background.
3. The gallery test asserts that the quiet sample and the Increase Contrast sample are wholly on screen after scrolling.
4. The UI tests measure with `MeasuredContrast.ratio(ofRGBA:)` on the pixels they already drew, not a second drawing.
5. The `standardProminenceIsTheDefault` comment reads "the default prominence is standard".
6. tokens.md and the `quiet(isNightMode:increaseContrast:)` doc comment give the Increase Contrast row as "12.63:1 on its fill; outline 9.68:1 on black".

Runs after the fixes (iOS 27.2 Simulator): `build-for-testing` NopeApp on iPhone 18 Pro passes; `DesignTokensTests`, `NopeControlAppearanceTests` and `NopeButtonStylesTests`, 38 tests, pass; the three `CleanViewContrastUITests` pass once each on iPhone 18 Pro and on iPad Air 11-inch (M4), with the ring measured at 4.62:1 and, in Night Mode, 3.57:1 on both devices. `check-architecture.sh` and `ui-test-shards.sh check` pass. `scripts/ui-test-shards.txt` is unchanged.
