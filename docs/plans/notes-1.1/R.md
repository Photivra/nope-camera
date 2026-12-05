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

## For the integrator

- **`scripts/ui-test-shards.txt`:** add the three new tests (shared file):
  - `NopeAppUITests/testDisabledButtonTypesMeetTheFloor`
  - `NopeAppUITests/testDisabledLensesMeetTheFloorDuringACountdown`
  - `NopeAppUITests/testDisabledPhotoFormatRowsMeetTheFloor`
- **`docs/api/`** after the DocC build: the new public `NopeThemePalette` members.
- **Device check 27** is the owner's (section 7).

## Waiting for other groups (to do when resumed)

### After group W is merged: the audit helpers

The design (18.1, "The audit helpers") removes the unconditional exemption. Plan:

1. **First build step, to confirm:** run the audit on the button gallery and on Photo Format with the new colors, and record whether the system's audit still reports text between 3:1 and 4.5:1 on a disabled control.
2. **`NopeAppUITests.swift`:** replace `isDisabledControlContrast(_:)` / `isExemptFromContrast(auditType:isEnabled:)` (lines near 366–378, applied at about 299 and 1003) by a measured rule: a contrast finding on a not-enabled element is set aside only when that element, measured there and then with `MeasuredContrast` (as `isSetAsideByMeasuredContrast` does), meets the floor: 3:1, or 4.5:1 with Increase Contrast outside Night Mode (the UI tests can't turn Increase Contrast on, so 3:1 in practice). A finding below the floor fails. If step 1 shows the audit no longer reports such text, remove the filter instead.
3. **`ButtonGalleryUITests.swift`:** `auditContrastOfEnabledControls` drops its `isEnabled != false` filter in the same way, and its doc comment's 40% opacity paragraph goes.
4. **`MeasuredContrastTests.swift`:** `testOnlyADisabledControlIsExemptFromContrast` follows the new rule (a disabled control below the floor is not exempt).
5. **`UITestSupport.swift`:** whatever helper W moved there that carries the exemption.
6. **`StatusLineUITests.swift`:** `auditFormatSheet` sets aside every disabled element's contrast finding (`!element.isEnabled`); the same measured rule. Also #140's exception for O (5.4a) if it is still there.

### After group LM is merged: Pro Tools

- **`ProToolsSheet.swift`:** the Exposure Lock and Focus Lock switch labels take `.nopeRowLabel()`; add their measurement to `DisabledContrastUITests` (a lens that can't lock).

### After group G is merged: the share step

- Continue before a choice (design, section 7) in G's new share views: its label in the disabled color if it is a system row, or nothing if it uses a button style; add it to `DisabledContrastUITests`.

### After group E is merged

- Rebase the last commit (`ShutterButton.swift`) on E's version. Try Again on a not-saved message (`CaptureFeedback.swift`, E's and then O's) already dims through `NopeCapsuleStyle`; add its measurement.

### After group SE is merged: the drive words (blocks merging R)

- **`DriveStrip.swift` does need an edit**, against 5.9's note: its `DriveWordStyle` resolves its own appearance and used the shared press effect for the 40% opacity. With the opacity gone, a disabled drive word on the camera (the words not selected while a series runs) is still disabled, with its trait and hint, but drawn as enabled until this edit. The edit is one line plus a property: `@NopeDrawnEnabled private var isDrawnEnabled` and `isEnabled: isDrawnEnabled` in its `resolve` call. My brief holds `DriveStrip.swift` for SE, so it is not made here: **R should not be merged into `int-1.1.0` before it.** Then measure the drive words on the camera during a series in `DisabledContrastUITests`. `DriveControls.swift` has no opacity of its own.

### States of the list still to measure on the camera

The gallery measures every kind of control. On the camera itself, still to add when resumed: a Q tile that can't be used; Start in the Interval sheet when a series can't start; the bracket type on a lens with one kind (normal and the accessibility-size row); Try Again while the camera can't take a photo; the shutter while the camera can't take a photo. All Auto is a system menu item and keeps the system's drawing (design: system surfaces unchanged).

## Owner decision: the dark sheet rows of Standard (option (a), 2026-12-05)

With Standard outside night mode the app keeps the system's rows, on which the design's values fell short (`#6B6B6B` 2.62:1 on a dark sheet row `#2C2C2E`; `#878787` 3.59:1 with Increase Contrast in the light appearance). The owner chose (a): a settings row's name only takes a light and dark pair worked out with the same function on the system's own grounds (light: white, `#F2F2F7`; dark: black, `#1C1C1E`, `#2C2C2E`): light `#878787` (Increase Contrast `#6B6B6B`), dark `#787878` (`#969696`). `NopeThemePalette.systemRowDisabledLabel(isDark:increaseContrast:)`, `NopeColor.rowDisabledLabel(...)`, read by `NopeRowLabel`. The camera, night mode and the other themes keep the palette's values. `testDisabledPhotoFormatRowsMeetTheFloor` now holds the dark appearance to 3:1.

## Open question for the owner: the iPad Settings popover in the dark appearance

On iPad, Settings opens as a popover. In the dark appearance its rows are the system's gray glass, measured at about `#7F7F7F` to `#8A8A8A` (light appearance: `#F0F0F0`, where `#878787` measures 3.15:1 and passes). On that glass the dark pair's `#787878` measures 1.29:1, and no gray can reach 3:1 next to white text: even the system's enabled white text is about 3.4:1 there. Options:

- (a) **Recommended:** give the Settings popover on iPad an opaque background in the dark appearance (the system's grouped background, `#1C1C1E` with `#2C2C2E` rows, as on iPhone), so the dark pair applies and enabled text gains contrast too. It changes the look of a system surface, and the file is not R's (Settings presentation), so it would be handed over.
- (b) Treat the iPad glass as a system surface outside the floor, and record it.

Until decided, `testDisabledPhotoFormatRowsMeetTheFloor` measures and logs the iPad dark case without holding it to 3:1; every other case is held.
