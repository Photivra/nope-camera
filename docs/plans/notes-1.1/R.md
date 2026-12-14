# Group R: Disabled controls (#142)

Branch `n110-R`, from `int-1.1.0` at `69d2a0b`, started early in wave 3 (wave 2 not yet merged). Plan: [1.1.0.md](../1.1.0.md), 3.20, 5.4a, 5.9 (R's row) and 5.10, decision 51 (a), and #142's row in section 6; design: [release-1.1.md](../../design/release-1.1.md), section 18 and 18.1, figure `release-1.1/disabled-contrast.svg`.

No control is dimmed by an opacity any more. A disabled control's text and symbols take one disabled color, at least 3:1 on what is behind it in normal colors and Night Mode, and 4.5:1 with Increase Contrast outside Night Mode; its fill is dimmed. No setting, no flag, no Q tile, no new string.

## What changed

- **`Sources/NopeCore/NopeTheme.swift`:** `NopeThemePalette` gains `disabledFill` (B mixed 0.40 toward the button fill), `disabledLabel` and `disabledLabelHighContrast` (B mixed toward F by the smallest share, from 0 in steps of 0.01, that keeps 3.15:1, or 4.65:1, on B, the rows and the disabled fill; 1.00 when none does), the constants `disabledFillShare`, `disabledMinimum`, `disabledHighContrastMinimum`, and the shared search `smallestShare(from:toward:on:keeping:)`. Every provided theme gives the design's table exactly (checked with the WCAG formula and the palette's mixing before writing it).
- **`Sources/NopeUI/DesignTokens.swift`:** themed `NopeColor.disabledLabel` (`#6B6B6B`), `disabledLabelHighContrast` (`#878787`), `disabledFill` (`#141414`), in `NopeColor.all` and tokens.md; fixed `nightDisabledLabelUnderMultiply` (`#C8C8C8`, shown `#C80000`) and `nightDisabledFillUnderMultiply` (`#080808`, shown `#080000`), in `additional`; `disabledLabel(isNightMode:increaseContrast:)` and `disabledFill(isNightMode:)`. `NopeMotion.disabledOpacity` is now `disabledFillShare` (0.40, forwarded from NopeCore); `NopeMotion.opacity(isPressed:)` no longer takes `isEnabled`.
- **`Sources/NopeUI/NopeButtonStyles.swift`:** `NopeControlAppearance.resolve` takes `isEnabled:` (default `true`); `disabled(isSelected:idleFill:isNightMode:increaseContrast:)` is the design's table (not selected: dimmed fill and the disabled color; selected: filled with the disabled color, label in the background color; words: no fill; destructive: not red; Increase Contrast adds a 1 pt outline in the disabled color, except on words). `NopePressEffect` fades only while pressed. New `NopeDrawnEnabled` property wrapper (enabled, or disabled while `drawsDisabledDimmed` is off, the lens delay) read by the four styles. New `NopeRowButtonStyle`: plain, but never faded when disabled (`.plain` fades a disabled button). The gallery gains a disabled tile that is on, a disabled Stop and a disabled selected capsule, the drive words while busy, a disabled shutter and two disabled switches, the Increase Contrast samples (`DisabledIncreasedContrastSample`), and a disabled lens `2×`; `5×` stays last.
- **`Sources/NopeUI/CameraStyle.swift`:** `NightModeSwitch.disabledColors(isNightMode:theme:increaseContrast:)`: disabled, the track is filled with the disabled fill and the outline, knob and label take the disabled color, in Night Mode and in a theme; no opacity; the button uses `NopeRowButtonStyle`.
- **`Sources/NopeUI/ExplainedToggle.swift`:** new `NopeRowLabel` / `nopeRowLabel(enabledStyle:)`: a settings row's name in the disabled color while disabled; the explanation keeps the secondary color. Applied in `ExplainedToggle` (both layouts).
- **`Sources/NopeUI/LensRow.swift`, one line:** the plan expected the lenses to need no edit, but they sit in the lens group's control fill (`#333333`), not on black, and a disabled lens measured 2.37:1 there. `NopeIdleFill` gains `.group` (no fill of its own when enabled, exactly `.none`'s look; the dimmed fill when disabled, as the design's table gives a lens), and `LensButton` passes it. No wave 3 group lists `LensRow.swift`.
- **Rows that take a disabled state, one line each:** `FormatsSettingsView.swift` (the format's name and checkmark, and `NopeRowButtonStyle` in place of `.plain`), `IntervalControls.swift` (Start), `BracketControls.swift` (the Type row at accessibility sizes). None of these files is another wave 3 group's; T2's one line in `BracketControls.swift` is elsewhere in the file.
- **`Sources/NopeUI/LensBusy.swift`:** notes only.
- **`Sources/NopeUI/ShutterButton.swift`** (group E's file this wave): ring and disc in the disabled color, no opacity, `ShutterStyle.ringColor(isEnabled:isNightMode:increaseContrast:)`. **A separate last commit**, so it rebases alone after E is merged.
- **Docs:** `docs/design/tokens.md` (three token rows, the palette rows, the per-theme table, the motion note, and a new "Disabled controls" section with the per-control table); `docs/design/ACCESSIBILITY.md` (the rule).

`git grep disabledOpacity` finds nothing outside the plan and design documents.

## Tests

- **Unit, `NopeThemeTests`:** the design's fill, colors and ratios for each provided theme; the floors with margin on B, rows and the dimmed fill in every theme, and the selected look; the constants; custom colors too close end at F; a share of 0.
- **Unit, `DesignTokensTests` / `NopeControlAppearanceTests`:** the token values and Standard equal to its palette; the night values and their ratios under the multiply (3.46, 3.29, 3.42); `resolve` disabled for every kind in normal colors, Night Mode and Increase Contrast; enabled is the default; the lens delay rule; the row label; the drawn switch's disabled colors; the gallery samples.
- **UI, new `DisabledContrastUITests.swift`:** every disabled custom type in the gallery (normal, largest text, Night Mode) and its Increase Contrast sample; the lenses and Switch Camera during a countdown (normal, Night Mode); the Photo Format rows on a device without RAW (normal, Night Mode). Each: not enabled, measured with `MeasuredContrast` against its floor, dimmer than enabled, and only red and black in Night Mode.

## Review (2026-12-05, after merging `int-1.1.0` at `012a5145`)

Groups W, LM and G are merged, so what waited on them is done here; E, O and SE are not.

**Found and fixed**

- **The drive words (`DriveStrip.swift`).** `DriveWordStyle` resolves its own appearance and had taken the 40% opacity from the shared press effect, so with the opacity gone a disabled word was drawn as enabled. It now reads `@NopeDrawnEnabled` and passes `isEnabled:` to `resolve`: one property and one argument, in the style at the end of the file, away from SE's edits (lines 29 to 260). Measured on the camera during a countdown (`testDisabledLensesMeetTheFloorDuringACountdown`).
- **Start (Interval sheet) and Continue (share step) were below the floor.** A `Form` fades a disabled button's name on top of the color it is given: Continue measured 1.79:1 on its row (iPhone 18 Pro Simulator, iOS 27.2) with the disabled color set. Both rows are now a `NopeRowActionButton` (`ExplainedToggle.swift`): the form's own button, unchanged, while it can be used; while it can't, the name in the disabled color with `NopeRowButtonStyle`, which the form doesn't fade. New test `testDisabledContinueMeetsTheFloorBeforeAChoice`.
- **Increase Contrast and the system's rows.** The row pair with Increase Contrast was worked out on the grounds without the setting. The setting changes the system's grounds (light page `#EBEBF0`; dark rows `#242426` in a page, `#363638` in a sheet; resolved from `UIColor` in a unit test), on which `#969696` is 4.08:1 and `#6B6B6B` 4.49:1. The pair is now worked out on those grounds: `#666666` light, `#A1A1A1` dark (`NopeThemePalette.systemRowGrounds(isDark:increaseContrast:)`). `SystemRowGroundsTests` holds the system's colors to the grounds, so a system release that changes them fails a unit test.
- **Pro Tools.** The Exposure Lock and Focus Lock names take `.nopeRowLabel()`.
- **The audit helpers (design 18.1).** First build step, answered: the audit does report disabled text between 3:1 and 4.5:1 ("Contrast nearly passed" on the gallery's disabled tiles and captions, measured 3.42 to 3.94:1), so the filter is measured, not removed. `isDisabledControlContrast` and `isExemptFromContrast` are gone from `NopeAppUITests.swift`, and the `isEnabled` filters from `ButtonGalleryUITests.swift` and `StatusLineUITests.swift`. `isSetAsideByMeasuredContrast` (`MeasuredContrast.swift`), which every audit goes through, sets a finding on a control that isn't enabled aside at 3:1 or more measured, and keeps it below that. `MeasuredContrastTests.testOnlyADisabledControlIsExemptFromContrast` is now `testADisabledControlIsSetAsideOnlyAtItsFloor`. docs/TESTING.md says the same.
- **Symbol links.** Three links did not resolve and failed `scripts/check-docs.sh`: ``View/nopeRowLabel()`` (now ``SwiftUICore/View/nopeRowLabel(enabledStyle:)``), a link from `NopeUI` to `NopeThemePalette` (now code text), and `resolve(...)` without `isEnabled:` in the quiet sample's comment.

**The iPad Settings popover (routed here from `int-1.1.0`)**

- `testAuditBehindIPadSettingsLeavesTheCameraInPlace` passes on this branch with `int-1.1.0` merged (three runs of three). Its failure, "the row left the popover during the audit", is the check that Z3's commits in `int-1.1.0` replaced (`a1d8c8b1`, `bb56feef`); it still fails on branches cut from `edbee091`. The popover's background is not its cause.
- The hand-off below is landed, in two parts, because the first alone was not enough: with the system's grouped background under the content (`CameraScreen.swift`) the page was opaque but the rows stayed a lighter translucent gray, `#4A4A4C`, on which the disabled name measured 2.00:1. The rows are now drawn opaque in the system's own grouped row color in the dark appearance (`NightModeRowBackground` where the new `drawsOpaqueSystemRows` environment value is on; `NopeColor.systemGroupedPage` and `systemGroupedRow`). The dark popover then has the iPhone sheet's grounds and the name measures 3.16:1 (3.15:1 in the light popover). The light popover, night mode and the themes are unchanged. `iPadSettingsPopoverIsOpaque` is removed: `testDisabledPhotoFormatRowsMeetTheFloor` holds the iPad's dark case to 3:1.

**The viewer's audit in Night Mode with a battery reading (routed here from group O)**

- Cause: in O's `PhotoViewer.swift` the viewer's screen carries `.accessibilityAddTraits(.isModal)`, and `.systemBars(...)` is applied outside it in `PhotoViewerCover`, so the viewer's own Night Mode time and battery are a sibling of the modal element. Assistive technologies ignore a modal element's siblings, so the indicator can't be reached and the audit reports its text as "Potentially inaccessible text". It is not a contrast or text style finding, and nothing in `NightStatusIndicator.swift` changes.
- Fix, for O's branch (the file's viewer changes are not in `int-1.1.0`, so it can't be made here): in `PhotoViewerCover`, right after `.systemBars(...)`, add `.accessibilityElement(children: .contain)` and `.accessibilityAddTraits(.isModal)`; in `PhotoViewerScreen`, remove `.accessibilityAddTraits(.isModal)` and its comment (keep `.accessibilityElement(children: .contain)`).
- Checked on a copy of `origin/n110-O` (`06d00fa7`) with `try audit(night)` put back in `testViewerNightModeHidesTheStatusBarAndShowsTheNightStatus`: it failed before the change and passes after it on iPhone and iPad; `testViewerNightModeIsAllRed` and `testViewerOnIPad` pass with it.
- **For O or the integrator:** apply the two edits, restore the audit in that test and delete its "Not audited here" comment.

## For the integrator

- **`scripts/ui-test-shards.txt`:** add the new tests and the renamed one (shared file):
  - `NopeAppUITests/testDisabledButtonTypesMeetTheFloor`
  - `NopeAppUITests/testDisabledLensesMeetTheFloorDuringACountdown`
  - `NopeAppUITests/testDisabledPhotoFormatRowsMeetTheFloor`
  - `NopeAppUITests/testDisabledContinueMeetsTheFloorBeforeAChoice`
  - `MeasuredContrastTests/testOnlyADisabledControlIsExemptFromContrast` becomes `MeasuredContrastTests/testADisabledControlIsSetAsideOnlyAtItsFloor`
- **`llms.txt`:** list this file (`scripts/check-repo.sh` asks for it).
- **`docs/api/`** after the DocC build: the new public `NopeThemePalette` members.
- **`CHANGELOG.md`:** the entry for #142.
- **The full UI run.** The audit helpers no longer drop a contrast finding on a disabled control unmeasured. The tests run for this review are listed under "Tests"; a test outside that list that audits a screen with a disabled control below 3:1 will now fail, and the control is then fixed, not the filter.
- **Device check 27** is the owner's (section 7).

## Still open

- **After group E is merged:** check `ShutterButton.swift` against E's version (the disabled ring and disc). Try Again on a not-saved message (`CaptureFeedback.swift`) already dims through `NopeCapsuleStyle`.
- **After group O is merged:** #140's audit exception (5.4a), if it is still there.
- **States measured in the gallery only, not on the camera yet:** a Q tile that can't be used; Start in the Interval sheet when a series can't start; the bracket type on a lens with one kind; Try Again and the shutter while the camera can't take a photo; the lock switches in Pro Tools with a manual exposure or focus set. All Auto is a system menu item and keeps the system's drawing (design: system surfaces unchanged).

## Owner decision: the dark sheet rows of Standard (option (a), 2026-12-05)

With Standard outside night mode the app keeps the system's rows, on which the design's values fell short (`#6B6B6B` 2.62:1 on a dark sheet row `#2C2C2E`; `#878787` 3.59:1 with Increase Contrast in the light appearance). The owner chose (a): a settings row's name only takes a light and dark pair worked out with the same function on the system's own grounds (light: white, `#F2F2F7`; dark: black, `#1C1C1E`, `#2C2C2E`): light `#878787`, dark `#787878`; with Increase Contrast, on the grounds that setting gives, `#666666` and `#A1A1A1` (see "Review"). `NopeThemePalette.systemRowDisabledLabel(isDark:increaseContrast:)`, `NopeColor.rowDisabledLabel(...)`, read by `NopeRowLabel`. The camera, night mode and the other themes keep the palette's values. `testDisabledPhotoFormatRowsMeetTheFloor` now holds the dark appearance to 3:1.
