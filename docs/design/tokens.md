# Design tokens

Design version: 1.0.0, direction B · Reach (2026-11-17; `viewerFallback` added 2026-11-18). Themes (issue 138, part 1) added for 1.1.0 on 2026-11-28: the "In a theme" column, the new color tokens and "Themes" under Color.

The tokens of the design, as a list for the build. [design-system.html](design-system.html) shows the same tokens drawn. Each name maps one to one to a Swift constant in a new file, `App/NopeUI/DesignTokens.swift`. No view uses a literal spacing, radius, size, color or duration once this file exists; a test or lint check fails on new literals outside the scales (issue 74).

## Spacing: `enum NopeSpace` (`CGFloat`)

| Token | Value | Typical use |
| --- | --- | --- |
| `xxs` | 4 | Symbol-to-text gap in pills; gaps inside the lens group and between the parts of a manual control's line |
| `xs` | 8 | Gap between controls and between tiles; inset of items from the picture edge; pill and capsule gaps |
| `s` | 12 | Inner padding of pills and small capsules; padding of dials |
| `m` | 16 | Screen margin; panel padding; capsule padding |
| `l` | 24 | Section spacing; column-layout gaps |
| `xl` | 32 | Shutter row side margin |
| `xxl` | 48 | Large separations in first run and the message screens |

Replacing 0.3.0 literals: 2 → 4, 6 → 8, 9 → 8, 10 → 12, 20 → 24. Values 0, 4, 8, 12, 16, 24 and 32 keep their value.

Spacings named for one use, outside the scale's table (`NopeSpace.additional`; 1.1.0's final build, [release-1.1-final.md](release-1.1-final.md)): `rowLines` 4 (between a Settings row's title line, its stacked value, its explanation and its notes) and `rowTitleToValue` 16 (the least space between a Settings row's title and its value), both section 4; `panelMargin` 64 (the iPad Settings panel's side margin at accessibility text sizes, section 4); `lensLines` 2 (between "1×" and "No RAW" in a two-line lens item and in the pinch label, section 2; off the 4-point grid on purpose); and, from 1.2.0 (issue #266; the 1.2.0 design, section 2.1), `noRAWInset` 4 (the least space between the "No RAW" text, or its struck "RAW" short form, and the lens item's outline on each side).

Notices (issue 221, [NOTICES.md](NOTICES.md)) use the scale: `m` (16) of padding, `xs` (8) between the mark and the text, `xxs` (4) between the title and the sentence, and `s` (12) between the text and the actions and between the two actions.

## Radii: `enum NopeRadius` (`CGFloat`)

| Token | Value | Use |
| --- | --- | --- |
| `small` | 12 | Tiles, readouts, the thumbnail, hints, the magnifier |
| `large` | 24 | The Q panel, cards, dials, the failure banner, pause messages |
| capsule | `Capsule()` | Buttons, pills, chips, the lens group, drive words |

Replacing 0.3.0 literals: 8 → 12, 10 → 12, 12 → 12, 20 → 24. System sheets, forms, menus and alerts keep the system radii.

Radii named for one use, outside the table (`NopeRadius.additional`): `lensItemTwoLine` 10, continuous corners, the lens item that reads "1×" over "No RAW" ([release-1.1-final.md](release-1.1-final.md), section 2).

## Sizes: `enum NopeSize` (`CGFloat`)

| Token | Value | Use |
| --- | --- | --- |
| `minTarget` | 44 | Smallest hit target of any control |
| `targetGap` | 8 | Smallest gap between two targets |
| `shutter` | 76 | Take Photo (`shutterRing` 4, `shutterDisc` 60, `shutterDiscHeld` 50 while held in Burst) |
| `quick` | 52 | The Q button |
| `thumbnail` | 52 | Last Photo; Close in the Last Photo viewer |
| `viewerFallback` | 160 | Largest side of the thumbnail in the viewer when the preview is released |
| `photoWhileRecording` | 48 | The photo button while a video is recorded: the shutter drawn small (`smallShutterRing` 2.5, `smallShutterDisc` 38) |
| `iconButton` | 44 | Round symbol buttons |
| `capsule` | 36 | Capsule buttons (`capsuleLarge` 44 in the Q foot) |
| `lensItem` | 36 high, 40 wide at least | One lens inside the 44 pt lens group |
| `driveWord` | 32 | Visible height of a drive word; target 44 |
| `pill` | 28 | Pills and warning chips; target 44 |
| `tileMin` | 56 | Minimum tile height |
| `readout` | 44 | Manual controls in the row (48 until 1.3.0; issue #442) |
| `statusRow` | 44 | Status line |
| `lensRow` | 56 | Lens row |
| `driveRow` | 44 | Drive strip |
| `shutterRowMin` | 88 | Shutter row; takes the spare height the row gap leaves (94 on a 402 × 874 pt screen, 114 on 440 × 956) |
| `column` | 104 | Width of the trailing column in the column layout |
| `scrollingPicture` | 280 | Picture height in the scrolling layout (unchanged) |
| `panelMaxWidth` | 372 | Q panel width in the column layout and sideways |
| `focusSquare` | 60 | Focus square (unchanged) |
| `startMark` | 96 | The launch screen's mark and the same mark in the app's first frames ([LAUNCH-SCREEN.md](LAUNCH-SCREEN.md)) |
| `guideOutline` | 1.5 | The outline of the Light Meter's metered area, drawn on the picture (was `quietOutline`, the ring of 1.1.0's quiet Show Controls; renamed when that look was removed, [release-1.1-final.md](release-1.1-final.md), 2C) |
| `edgeFade` | 16 | How far a scrolling row's edge fade reaches into the row ([release-1.1.md](release-1.1.md), 25.2) |
| `modeCardBar` | 4 | Thickness of a running mode card's progress bar ([release-1.1-final.md](release-1.1-final.md), section 7) |

**Space between the camera's rows (issue 116, [finish-1.0.md](finish-1.0.md) section 1).** In the stacked layout the picture keeps its size and place. The spare height (the window inside the safe area less the status line, the whole 4:3 picture, the lens row, the drive strip and `shutterRowMin`) is shared: the gap between the lens row and the drive strip takes the first 2 pt, then a third of the rest, rounded down, at most 24 (`NopeSpace.l`); the shutter row takes the rest, with the shutter centered. On a screen with at least 24 pt of spare height (the 6.5 to 6.9-inch iPhones; 1.3.0, finish-1.0.md, 1.7) the gap takes a quarter of the rest instead, and the space between the picture and the lens row takes another quarter, rounded down, at most 24, on top of its 6 pt. Two rows' targets are always at least `targetGap` apart: where there is less than 2 pt of spare height (where the rows overlay the picture), the lens controls move up by what is missing inside the rows, 4 pt below their top edge, and the rows keep their height; a shutter row too short to center the shutter with 8 pt above it moves its contents down (4 pt at 88). In the column layout Q and Last Photo are `NopeSpace.m` (16) from the shutter when the window is at least 600 pt tall, `NopeSpace.xs` (8) otherwise. `CameraLayout.rowGap(spareHeight:)`, `lensRowTopGap(spareHeight:)`, `lensRowLift(rowGap:)`, `shutterRowTopPadding(shutterRowHeight:)` and `columnShutterGap(columnHeight:)` hold the rule.

**Slide to select (issue 239, [release-1.1-final.md](release-1.1-final.md), section 17; decisions 125 and 126).** Defined beside the gesture in `SelectionSlide.swift` until they move into the table: `slideStart` 10 (how far a finger moves along the lens row or the mode row before a slide starts; a shorter touch is a tap), `slideCancel` 44 (how far across the row the finger may go before the slide is cancelled; also the zone at each end of the scrolling mode row that moves the row), and `SelectionSlide.edgeScrollRate` 120 points a second (how fast the scrolling mode row moves under a finger held in that zone while words lie beyond: constant, with no ramp or easing, the same toward both ends, in right-to-left and with Reduce Motion; it stops when the finger leaves the zone, the row reaches its end, the slide ends or the finger lifts). Estimated from the words' widths in the Mac system font (about 55 to 84 points at 15 and 19 points of text; not measured on iOS), at 120 each mode word stays under a still finger for about half a second.

Sizes outside the table (`NopeSize.additional`) that notices and 1.1.0's final build name: `noticeLineMaxWidth` 480 (a note line on the picture or a dark screen, on its backing; [NOTICES.md](NOTICES.md), form 6).

## Type: `enum NopeFont` (`Font`)

System font, Dynamic Type text styles. Sizes are at the default setting.

| Token | Definition | Size | Use |
| --- | --- | --- | --- |
| `status` | `.subheadline.weight(.semibold)` | 15 | Format status, drive words, capsule labels, card titles |
| `pill` | `.footnote.weight(.semibold)` | 13 | Pills, chips, small capsules, card detail |
| `tileName` | `.caption.weight(.medium)` | 12 | Tile names |
| `tileValue` | `.subheadline.weight(.semibold)` | 15 | Tile values |
| `readoutMode` | `.caption2.weight(.bold)` | 11 | The small text beside a manual control's value: its name, its lock, the shutter's angle |
| `readoutValue` | `.body.monospacedDigit()` | 17 | Manual control values, monospaced so a control is measured with its widest value ([manual-controls-1.3.md](manual-controls-1.3.md)) |
| `readoutValueSet` | `.body.weight(.bold).monospacedDigit()` | 17 | The value of a manual control set by hand |
| `dialBubble` | `.title.weight(.semibold).monospacedDigit()` | 28 | The value over the knob of a manual control's slider while it is held |
| `dialValue` | `.body.weight(.semibold).monospacedDigit()` | 17 | The value on the Exposure dial of full auto |
| `lens` | `.footnote.weight(.semibold).monospacedDigit()` | 13 | Lens labels |
| `q` | `.title3.weight(.bold)` | 20 | The letter Q |
| `countdown` | `.system(size: 96, weight: .bold)` with `@ScaledMetric` | 96 | Countdown |

Forms, sheets, menus and alerts use the system styles unchanged.

## Color: `enum NopeColor` (`Color`)

"In a theme" is the color a theme other than Standard draws (issue 138; [release-1.1.md](release-1.1.md), section 13): **B** is the theme's background, **F** its color for text and buttons, and the other colors are worked out from the two by `NopeThemePalette` in `App/NopeUI/Logic/NopeTheme.swift` (see "Themes" below). With Standard, the default, every token is its definition here, exactly as in 1.0.0. "Fixed" is the same in every theme.

| Token | Definition | Mockup value | In a theme | Meaning |
| --- | --- | --- | --- | --- |
| `fact` | `Color.teal` | `#40C8E0` | F | Verified facts only |
| `warning` | `Color.orange` | `#FF9F0A` | Fixed | Warnings only, with a triangle and words |
| `controlFill` | `Color(white: 0.2)` | `#333333` | Button fill | Buttons on the black rows |
| `selectedFill` | `Color.white` | `#FFFFFF` | F | Selected or on; its label is black (B in a theme) |
| `label` | `Color.white` | `#FFFFFF` | F | Text and symbols on the camera |
| `labelSecondary` | `Color(white: 0.69)` | `#AEAEB2` | Secondary text | Secondary text on the camera |
| `stripIdle` | `Color(white: 0.83)` | `#D1D1D6` | Idle words | Unselected drive words |
| `destructive` | `Color.red` | `#FF6961` | Fixed | Stop labels |
| `night` | `Color(red: 1, green: 0, blue: 0)` | `#FF0000` | Fixed | Night mode foreground |
| `nightOutline` | `Color(red: 0.70, green: 0.125, blue: 0.10)` | `#B3201A` | Fixed | Night mode outline of an off control (3.1:1) |
| `peaking` | `Color(red: 1, green: 0.2, blue: 0.85)` | `#FF33D9` | Fixed | Focus peaking only |
| `launchBackground` | `Color(red: 0, green: 0, blue: 0)` | `#000000` | Fixed | The launch screen and the camera's background, in every appearance |
| `mark` | `Color(red: 0.929, green: 0.929, blue: 0.933)` | `#EDEDEE` | Fixed | The launch mark's frame and "n", the icon's color; during the first start in another theme, `label` |
| `markPeriod` | `Color(red: 0.251, green: 0.784, blue: 0.878)` | `#40C8E0` | Fixed | The launch mark's period, the icon's color; not a status. In another theme, `fact`; on the privacy cover, which is black in every theme, the lighter of the theme's two colors |
| `background` | `Color.black` | `#000000` | B | The camera's rows, the viewer, Compare, and panels drawn on black (the guide's figures, the Q list, a badge's backing) |
| `panel` | `Color.black` | `#000000` | Panel | Solid panels over the picture, and the dimming of the backing material |
| `primaryActionFill` | `Color(uiColor: .label)` | `#FFFFFF` dark, `#000000` light | F | The prominent button on first run, the guide and camera access declined; white, as every screen is dark since 1.3.0 |
| `primaryActionLabel` | `Color(uiColor: .systemBackground)` | `#000000` dark, `#FFFFFF` light | B | The words on that button |
| `labelSecondaryLight` | `Color(red: 0x66 / 255, green: 0x66 / 255, blue: 0x6B / 255)` | `#66666B` | Secondary text | Secondary text in the light appearance (5.7:1 on white, 5.0:1 on the iPad Settings popover's `#F0F0F0`) |
| `labelSecondaryDark` | `Color(uiColor: .secondaryLabel)` | `#EBEBF5` at 60% | Secondary text | Secondary text in the dark appearance (6.4:1 on black, 5.9:1 on a `#1C1C1E` row, 5.3:1 on the `#2C2C2E` rows of a dark iPad popover) |
| `disabledLabel` | `Color(white: 0x6B / 255)` | `#6B6B6B` | Disabled | Text and symbols of a disabled control, and the fill of one that is selected (3.94:1 on black, 3.20:1 on a row, 3.46:1 on `disabledFill`) |
| `disabledLabelHighContrast` | `Color(white: 0x87 / 255)` | `#878787` | Disabled, Increase Contrast | `disabledLabel` with Increase Contrast, outside night mode (5.85:1, 4.74:1 and 5.13:1) |
| `disabledFill` | `Color(white: 0x14 / 255)` | `#141414` | Disabled fill | The fill of a disabled control: `controlFill` 0.40 of the way from the background |
| `zebraLight` | `Color(.sRGB, white: 0xF2 / 255)` | `#F2F2F2` | Fixed | The zebras' light stripe, 3 points wide beside `zebraDark`, so the stripes show on bright and on mid-tone areas ([release-1.1-final.md](release-1.1-final.md), 12.2) |
| `zebraDark` | `Color(.sRGB, white: 0x1A / 255)` | `#1A1A1A` | Fixed | The zebras' dark stripe ([release-1.1-final.md](release-1.1-final.md), 12.2) |
| `bandHighlightsClipped` | `Color(.sRGB, red: 1, green: 0x3B / 255, blue: 0x30 / 255)` | `#FF3B30` | Fixed | False color's Highlights clipped band, red (5.9:1 on black; [release-1.1-final.md](release-1.1-final.md), 12.3) |
| `bandNearClipping` | `Color(.sRGB, red: 1, green: 0x95 / 255, blue: 0)` | `#FF9500` | Fixed | False color's Near clipping band, orange (9.6:1 on black) |
| `bandBright` | `Color(.sRGB, red: 1, green: 0xD6 / 255, blue: 0x0A / 255)` | `#FFD60A` | Fixed | False color's Bright band, yellow (14.9:1 on black); the band's content, not a status color |
| `bandMiddleGray` | `Color(.sRGB, red: 0x30 / 255, green: 0xD1 / 255, blue: 0x58 / 255)` | `#30D158` | Fixed | False color's Middle gray band, green (10.4:1 on black) |
| `bandDeepShadows` | `Color(.sRGB, red: 0x0A / 255, green: 0x84 / 255, blue: 1)` | `#0A84FF` | Fixed | False color's Deep shadows band, blue (5.8:1 on black) |
| `bandShadowsClipped` | `Color(.sRGB, red: 0xBF / 255, green: 0x5A / 255, blue: 0xF2 / 255)` | `#BF5AF2` | Fixed | False color's Shadows clipped band, violet (6.0:1 on black) |

Rules: one meaning for each color; never color alone; no yellow as a status color; brand color reaches system controls only through `tint`. Night mode keeps the existing `NightModeStyle` (everything multiplied by pure red); `night` and `nightOutline` are for the custom-drawn parts. Night mode is not affected by any theme: while it is on, the tokens are Standard's.

Colors are written only in `DesignTokens.swift` and `App/NopeUI/Logic/NopeTheme.swift`. `scripts/check-architecture.sh` ("Color literals") fails on a color written anywhere else in `App/NopeUI`: a `Color`, `UIColor`, `CGColor` or `NSColor` initializer, a named system color (`Color.clear` is allowed), a shorthand such as `.white` or `.black`, `#colorLiteral`, or a `NopeRGB` value written by hand. A view that shows a theme in its own colors uses `NopeColor.swatch(_:)`.

The tokens `DesignTokens.swift` adds for the drawing, not in the table: `selectedLabel` (black; B), `selectedLabelSecondary` (`#3A3A3C`; the selected secondary), `hairline` (black; B), `row` and `page` (the system's with Standard; row color and B), `cameraBackground` (`launchBackground` with Standard; B), `pageStyle` (the system's `.background` with Standard; B: the page of every screen and sheet that isn't the camera), `tint` and `primaryStyle`, `tertiaryStyle` (the system's with Standard; F and the secondary text); fixed: `nightOutlineUnderMultiply`, `controlFillNight`, `nightRowUnderMultiply`, `nightBackground`, `nightInk` (white under the multiply), `nightInkDark`, `nightTrackUnderMultiply`, `unmultiplied` (the multiply that changes nothing), `pictureGuide` and `pictureGuideEdge` (white and black: the grid, the level, the focus square, the histogram and the Compare divider, drawn on the picture), `frameGuide` (`#808080`, the frame guide's line; white with Increase Contrast and in Night Mode), `peakingRed` (`#FF3333`), `peakingGreen` (`#33FF33`), `peakingBlue` (`#3385FF`) and `peakingWhite` (white): the other colors of Focus Peaking, beside `peaking`, `pictureEmpty`, `viewfinderPlaceholder`, `privacyCover` (the viewer's and Compare's covers), `hitArea`, the filled marks of release-1.1.md 13.11: `warningFill` (`#FF9F0A`), `stopFill` (`#FF7169`) and `markInk` (black; 10.22:1 and 7.82:1 on the two fills), from `NopeMarkColors` in `NopeTheme.swift`, and the night values of the disabled colors, `nightDisabledLabelUnderMultiply` and `nightDisabledFillUnderMultiply` (see "Disabled controls" below).

**Night mode rows.** In night mode every settings page and sheet (`NopeForm` and `NopeList`) draws its rows in `nightRowUnderMultiply`, `Color(white: 0x1C / 255)`, shown as `#1C0000` under the multiply, on a black page (`#000000`), as the dark appearance does outside a sheet (`#1C1C1E` rows on black). Contrast: the night red `#FF0000` is 5.0:1 on `#1C0000`. The system's sheet rows, `#2C2C2E`, showed as `#2C0000`, 4.74:1, which the iOS 26.5 accessibility audit reported as "Contrast nearly passed"; they are no longer used in night mode. Outside night mode the system's rows and page are unchanged with Standard; another theme draws its row color on B.

### Themes: `NopeTheme` and `NopeThemePalette` (`App/NopeUI/Logic/NopeTheme.swift`)

A theme is two 8-bit sRGB colors, B and F. Standard alone also has an accent, `#40C8E0` (decision 49). The palette function:

| Color | Rule | Standard |
| --- | --- | --- |
| Rows | B stepped 0.30 toward the extreme away from F (black under light text, white under dark text), when that step is at least 1.12:1 from B; otherwise 0.11 toward F | `#1C1C1C` (the system draws `#1C1C1E`) |
| Button fill | 0.50 away, or 0.20 toward F, with the rows' choice | `#333333` |
| Panel | 0.15 away, or 0.06 toward F, with the rows' choice | `#0F0F0F` (not drawn: Standard keeps 1.0.0's black) |
| Secondary text | B mixed 0.69 of the way to F, raised in steps of 0.01 until it is 4.5:1 on B, the rows, the button fill and the backing at its worst (the panel at 90% over white and over black) | `#B0B0B0` |
| Idle words | 0.83 of the way, or the secondary text's share if higher | `#D4D4D4` |
| Selected fill, selected label | F, B | white, black |
| Selected secondary | B mixed 0.23 of the way to F, lowered in steps of 0.01 until it is 4.5:1 on F | `#3B3B3B` (1.0.0 draws `#3A3A3C`) |
| Accent | Standard's accent, otherwise F | `#40C8E0` |
| Separator | The rows mixed 0.12 of the way to F | `#373737` (not drawn: lists use the system's translucent separator in every theme, Standard included; the palette's separator is kept but not drawn) |
| Disabled fill | B mixed 0.40 of the way to the button fill | `#141414` |
| Disabled | B mixed toward F by the smallest share, in steps of 0.01 from 0, that keeps 3.15:1 on B, the rows and the disabled fill; 1.00 (F itself) when no share does | `#6B6B6B` (0.42) |
| Disabled, Increase Contrast | The same with 4.65:1 | `#878787` (0.53) |

Mixing is per sRGB component, rounded to the nearest 8-bit step (a half to the even step). The provided themes, each held to the rule of release-1.1.md 13.4 by `NopeThemeTests` (text 7:1 on B and on rows, 4.5:1 on button fills, secondary text 4.5:1, the selected label 7:1 on its fill):

| Theme | B | F | Text on B | Text on rows | Text on buttons | Secondary share | Secondary on B and rows (least) | Secondary anywhere (least) |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Standard | `#000000` | `#FFFFFF` (accent `#40C8E0`) | 21.00 | 17.04 | 12.63 | 0.69 | 7.86 | 5.83 |
| Hot Pink | `#FF69B4` | `#000000` | 7.93 | 10.47 | 12.79 | 0.69 | 4.94 | 4.61 |
| Green | `#46552C` | `#FFFFFF` | 8.09 | 11.69 | 14.85 | 0.71 | 5.04 | 4.57 |
| Red | `#A3120F` | `#FFFFFF` | 7.92 | 11.81 | 14.99 | 0.71 | 4.54 | 4.54 |
| Blue | `#0B3C8C` | `#FFFFFF` | 10.30 | 13.84 | 16.38 | 0.69 | 5.76 | 5.09 |
| Orange | `#FF8A1F` | `#000000` | 8.91 | 11.41 | 13.54 | 0.69 | 5.29 | 4.86 |
| Purple and Yellow | `#3F2378` | `#FFD60A` | 8.63 | 10.89 | 12.26 | 0.75 | 5.43 | 4.59 |
| White | `#FFFFFF` | `#1C1C1E` | 17.01 | 13.63 | 11.25 | 0.73 | 5.60 | 4.62 |
| Gray | `#4A4A4A` | `#FFFFFF` | 8.86 | 12.45 | 15.33 | 0.69 | 5.24 | 4.62 |

"Secondary anywhere" is the least of secondary text on B, the rows, the button fill and the backing over white and over black (`NopeThemePalette.secondaryGrounds`).

The disabled colors of each provided theme (calculated, not measured; release-1.1.md, 18.1), held by `NopeThemeTests`:

| Theme | Disabled fill | Disabled (share) | On B, rows, disabled fill | Increase Contrast (share) | On B, rows, disabled fill |
| --- | --- | --- | --- | --- | --- |
| Standard | `#141414` | `#6B6B6B` (0.42) | 3.94, 3.20, 3.46 | `#878787` (0.53) | 5.85, 4.74, 5.13 |
| Hot Pink | `#FF87C3` | `#7D3358` (0.51) | 3.19, 4.21, 3.82 | `#54233B` (0.67) | 4.72, 6.23, 5.66 |
| Green | `#384423` | `#9DA58F` (0.47) | 3.16, 4.57, 4.07 | `#C2C7B9` (0.67) | 4.69, 6.77, 6.02 |
| Red | `#830E0C` | `#D69493` (0.55) | 3.21, 4.79, 4.19 | `#E5BDBC` (0.72) | 4.65, 6.94, 6.07 |
| Blue | `#093070` | `#7490BD` (0.43) | 3.17, 4.26, 3.88 | `#9DB1D1` (0.60) | 4.73, 6.35, 5.78 |
| Orange | `#FFA14C` | `#804510` (0.50) | 3.21, 4.11, 3.77 | `#59300B` (0.65) | 4.81, 6.16, 5.64 |
| Purple and Yellow | `#331C60` | `#9F7C41` (0.50) | 3.15, 3.98, 3.68 | `#C29D2D` (0.68) | 4.73, 5.97, 5.53 |
| White | `#EDEDED` | `#808081` (0.56) | 3.95, 3.16, 3.37 | `#656566` (0.68) | 5.82, 4.67, 4.97 |
| Gray | `#3B3B3B` | `#9B9B9B` (0.45) | 3.19, 4.48, 4.03 | `#BCBCBC` (0.63) | 4.67, 6.56, 5.90 |

Custom colors go through the same function and are not checked: they are drawn exactly as chosen on every screen, the Appearance sheet included, and never replaced by black or white (the maintainer's decision of 2026-12-23). A theme other than Standard also sets the light or dark appearance of every screen (light when F is the darker), and the rows and page of `NopeForm` and `NopeList` (their separators are the system's translucent ones in every theme). The theme drawn is observable (`NopeThemeState`): a view that reads a token is drawn again when the theme changes, without a new identity, so an open sheet stays open. **Switches.** With Standard outside night mode a switch is the system's. In night mode it is drawn by `NightModeSwitch`: on is a filled track with a dark knob, off an outlined track with a red knob. In a theme other than Standard it is drawn the same way in the theme's colors (owner's decision): on is a track in F with a knob in B; off is a 1.5 pt outline in the secondary text color with a knob in F.

Only Standard can be chosen until the Appearance setting is built (issue 138, part 2).

## Materials: `enum NopeMaterial`

| Token | Definition | Use |
| --- | --- | --- |
| `backing` | `.ultraThinMaterial` under `panel` (black) at the person's Overlay Opacity, 10% to 100%, 90% by default in every theme and Custom (issue #446; until 1.3.0 80% to 90% by theme, issue #250, decision 138). Solid `panel` with Reduce Transparency, Increase Contrast or in Night Mode (decision 140) | The shared token over the live picture: the dials and the exposure compensation dial, the meter scale, the mode cards and countdown, the drive strip's backed words on iPad and the mode pill, the bracket chip, hints and the pinch label, notices in the note and line forms, the warning chip, the format status and state pills over the picture, the histogram and live readout, the false color legend and zebra line, "Starting the camera" and the dimmed-screen message |
| `solid` | `panel` (black) | Q's panel, which covers both the controls and the picture (issue #264); the notice banner and pause messages (decision 139); the start mark, the accessibility-size controls list and the viewer's "not opened" line |
| `tile` | `Color(.systemGray).opacity(0.3)` over `backing`, fainter below an Overlay Opacity of 90% (0.3 × opacity ÷ 0.9); in a theme other than Standard the theme's `controlFill` at 30% over `backing`, and solid `controlFill` with Reduce Transparency or Increase Contrast. Inside a `solid` background (Q) its backing is the solid panel | The readout tiles and Manual Tools button on the picture, tiles and buttons inside dials, Q's tiles |
| `rowOverlay` | `background` (black) at Overlay Opacity, solid in the same cases as `backing` (issue #250; until 1.1.0 72%, or 95% in a theme other than Standard, and never solid) | Lens row and drive strip where they overlay the picture |
| `photoBacking` | `backing` as before issue #250: `.ultraThinMaterial` under `panel` at 90%, solid with Reduce Transparency or Increase Contrast, translucent in Night Mode | The capsules and the note line over a saved photo in the Last Photo viewer, and the labels in Compare, which issue #250 leaves unchanged |

The small text of the manual controls and the mode cards takes `label`, not `labelSecondary` or `stripIdle`: the meter scale's numbers, and a dial's range and notes (the maintainer's decision of 2026-12-26); a mode card's detail line, the focus track's end labels and the focus dial's hint. It then keeps 7:1 on `backing`, on `tile` and on an open readout in every provided theme, over a white and a black scene; by calculation the least is 7.29:1, in Purple (`OverlayContrastTests`). The meter scale's ticks and the cards' chevrons stay `labelSecondary`.

**Overlay Opacity (issue #446).** One setting, `NopeSettings.overlayOpacity`, for every background over the picture except `solid` and `photoBacking`. The default, 90% (`defaultOverlayOpacity`), is the lowest one value that passes in every built-in theme (`passingDimming(for:)`, below). Below 90% the system material and the tiles' gray fade with the panel (`strength(at:)`), so that at 10% a background is almost gone. Below a theme's passing value text and symbols get a thin edge in the panel's color (`NopeThinEdge`: two shadows of radius 0.6). Buttons that lie on the picture itself, as a wide video's lens row, take the opacity for their fill (`NopeOnPictureFill`). The marks on the picture have a scale each (`PictureMark`, `markStrength`): at 90% a mark is at its lowest strength that keeps 3:1 over every gray by calculation (grid 74%, level 91%, focus square 64%, frame guide 97%; focus peaking has no dark edge and keeps 100%), at 100% at its full one. False color and zebras don't follow it. With Reduce Transparency, Increase Contrast or in Night Mode backgrounds are solid and marks at full strength.

How the passing value was chosen: Standard takes decision 138's 80%. A theme takes the lowest value in steps of 2 below 90% at which its secondary text keeps 4.5:1 with a margin of 0.15 over a white and a black scene by calculation (`OverlayContrastTests`), or keeps 90%. Custom keeps 90%, the value its secondary text is worked out for. Over the live picture, a disabled word without a fill takes `disabledLabelHighContrast` (`#878787` with Standard) outside Night Mode, because `disabledLabel` falls under 3:1 on the backing at 80% over white. `OverlayContrastUITests` measures the backgrounds through the material over the simulated camera's white and black scenes ([TESTING.md](../TESTING.md), "Backgrounds over the live picture").

## Motion: `enum NopeMotion` (`Animation`)

| Token | Definition | Use | Reduce Motion |
| --- | --- | --- | --- |
| `panel` | `.snappy(duration: 0.3)` | Q panel, cards, dials appear | `.easeInOut(duration: 0.2)` opacity only |
| `select` | `.snappy(duration: 0.2)` | Selection fill moving | none; state switches |
| `fade` | `.easeInOut(duration: 0.2)` | Pills, chips, hints, clean view | the same |

Pressed state of every custom button: opacity 0.7 and scale 0.97; opacity only with Reduce Motion.

Disabled fill share, `NopeMotion.disabledFillShare`: 0.40, 1.0.0's disabled opacity kept only as the share of the way from the background to `controlFill` that gives `disabledFill`. No control is drawn at an opacity when disabled (see "Disabled controls").

Busy dimming delay: removed in 1.2.0 (issue #303). The lens controls are disabled at once while the lens can't be changed and keep their look ([lens-while-busy.md](lens-while-busy.md)).

Focus aid linger, `NopeMotion.focusAidLinger`: 3 s, provisional until device check F1 (2 to 5 s). After a tap the focus square and Lock stay this long, then leave together with `fade`. A locked square never fades, and nothing fades while VoiceOver or Switch Control is on, while Lock is pressed or has the keyboard's focus, or in the scrolling layout ([device-feedback-1.0.md](device-feedback-1.0.md), section 5).

## Haptics

All through `sensoryFeedback`. Existing: shutter `.impact`; saved `.impact(weight: .light)`; not saved `.error`; lens change `.selection`; countdown second `.impact(weight: .light)`; level reached `.alignment` (`NopeHaptic.levelReached`, the horizon or the top-down level becoming level; [level-haptic.md](level-haptic.md); the fallback `.impact(flexibility: .rigid, intensity: 0.6)` is built behind `NopeHaptic.levelTap`, one line to switch after the device check); All Auto `.success`. Added: `.selection` when the drive mode or Manual Controls changes; `burstFrame` `.impact(weight: .light, intensity: 0.6)` for each photo of a burst after the first.

## Notices: `NoticeSeverity`

Issue 221 ([release-1.1-final.md](release-1.1-final.md), section 3; [NOTICES.md](NOTICES.md)). Three severities, each with its own symbol, so severity never rests on color. The mark follows the warning mark's rules (`WarningMark`): with Standard the symbol in its color; in another theme the black symbol (`markInk`) on a small square of its fill, 4 pt corner, with a 1 pt outline in `label` under Increase Contrast; in night mode the night red, where the three shapes still differ.

| Severity | Symbol | Color with Standard | Fill in a theme | Said first by VoiceOver |
| --- | --- | --- | --- | --- |
| `information` | `info.circle` | The text color (`label` on the camera, the primary style on a page) | none: the text color in every theme | nothing |
| `warning` | `exclamationmark.triangle.fill` | `warning` | `warningFill` | "Warning" |
| `failure` | `exclamationmark.octagon.fill` | `destructive` | `stopFill` | "Not done" |

A banner's outline is `warningOutline` (1.5 pt) in the severity's color with Standard, or `label` with Increase Contrast and in another theme (where the filled mark carries the severity); night red in night mode. A failure takes VoiceOver focus and pairs with `NopeHaptic.notSaved`, played where the failure is reported; the others are announced once at low priority, or not at all for a chip or a note line. A Settings card is announced by its owner, not by the card (`NoticeCard(announces:)` is `false` by default). See NOTICES.md, "Arrival".

## Button types

| Type | Swift | Notes |
| --- | --- | --- |
| Primary | `ShutterButton` (kept) | Ring and disc; stop square while a series runs; the timer delay as a number on the disc |
| Icon | `NopeIconButtonStyle(size:)` | 44 pt circle; 52 pt for Q; Open Photos in the Last Photo spot is the thumbnail's rounded square (`cornerRadius: NopeRadius.small`), and About Close-Up Focus on the close-up hint takes the tile fill (`idleFill: .tile`) |
| Capsule | `NopeCapsuleStyle(isSelected:role:size:)` | Replaces `SelectableCapsuleStyle`; `role: .destructive` gives the red label; the Controls button in clean view is filled (`prominence: .filled`, below) |
| Tile | `NopeTileStyle(isOn:)` | Q tiles and manual readouts |
| Pill | `NopePillStyle(isSelected:)` | Replaces `pillShape()` |
| Warning chip | `WarningChip` (kept, restyled with tokens) | Amber outline, triangle, words |
| System | `.borderedProminent`, plain rows | Forms and sheets |

A control that has nothing to do because its result is already in place is shown selected (the selected trait, and a check mark or the selected fill), at full contrast; dimming is kept for a control that can't be used now, and is never the only sign. Use the Whole Range in Bracket Settings, Reset on the exposure dial and Auto on a manual dial follow it ([device-feedback-1.0.md](device-feedback-1.0.md), decision 7).

States for every custom type: normal, pressed, selected, disabled (the disabled color on `disabledFill`, below; never an opacity), night mode (on filled red with black label; off outlined in `nightOutline`), Increase Contrast (outline added to every unselected control), Button Shapes (already shapes; no change), and the largest text sizes (the label wraps or the Large Content Viewer shows it).

**Filled button (issue 231, [release-1.1-final.md](release-1.1-final.md) section 2C).** `NopeCapsuleStyle(size: NopeSize.capsuleLarge, labelPadding: NopeSpace.s, prominence: .filled)`, used by the Controls button in clean view: a capsule that reads "Controls", with no symbol, in Last Photo's place. It is 44 pt high (`capsuleLarge`) with 12 pt (`NopeSpace.s`) on each side of the word in `NopeFont.status`, on one line and never truncated: 85 pt wide at the default text size, 74 pt at XS and 106 pt at XXXL. The word grows with Dynamic Type up to XXXL; larger sizes show it in the Large Content Viewer, because the side of the row beside the shutter has no room for more. While the iPhone is sideways the capsule turns upright with the other symbols and the cap is Large, so its 85 pt length stays inside the 88 pt row. VoiceOver reads it as "Show Controls" (a button, not selected), which contains the visible word; Voice Control answers to "Controls" and "Show Controls".

`NopeControlAppearance.prominent(isNightMode:increaseContrast:)` gives the look, and `resolve(prominence: .filled)` returns it in every enabled state that isn't selected; a selected control is the selected look whatever its prominence, and pressed is the shared press effect. The gray, `NopeColor.prominentFill` (`Color(white: 0x95 / 255)`), is the darkest gray that keeps 7:1 with black (`#949494` is 6.92:1), the floor of a selected control's label on its fill (release-1.1.md, 13.4). It replaced the white disc with the eye that issue 231 first drew, which itself replaced 1.1.0's quiet prominence (issue 120).

| State | Fill | Label | Outline | Fill on the row; label on the fill |
| --- | --- | --- | --- | --- |
| Normal (Standard) | `prominentFill` (`#959595`) | `selectedLabel` (black) | none | 7.01:1; 7.01:1 |
| Increase Contrast | `selectedFill` (white) | `selectedLabel` (black) | none | 21:1; 21:1 |
| Night mode, with or without Increase Contrast | white under the multiply (`#FF0000`) | black | none | 5.25:1; 5.25:1 |
| Another theme | `selectedFill` (F) | `selectedLabel` (B) | none | the theme's pair: 7.92:1 (Red) to 17.01:1 (White) |

Night mode keeps the red: under the multiply `#959595` falls to 2.28:1. A theme keeps its own two colors: against the bar of most themes `#959595` is under 3:1 (1.13:1 in Hot Pink). In every provided theme the fill is held to 3:1 against the background and the rows and the label to 7:1 on the fill, by calculation in `NopeControlAppearanceTests` and measured on screen in `CleanViewContrastUITests`; night mode draws with Standard in every theme. A custom theme takes the person's two colors, as every filled button does. Disabled does not occur (the button is shown only when it can act); if it did, it would keep the disabled look.

## Disabled controls

Issue 142, decision 51 ([release-1.1.md](release-1.1.md), 18.1; figure [disabled-contrast.svg](release-1.1/disabled-contrast.svg)). A disabled control is never drawn at an opacity. Its text and symbols take one disabled color, which keeps at least **3:1** against whatever is directly behind it (the background, a row of a settings page, or its own dimmed fill), in normal colors and in night mode; with Increase Contrast, outside night mode, at least **4.5:1**. The values are worked out with a margin of 0.15 above each floor (3.15:1 and 4.65:1), so a measurement from a screenshot, which reads a little lower after anti-aliasing, still passes. A disabled control keeps the not-enabled trait and its reason in words where there is one (a caption such as "No RAW", a footer, a VoiceOver hint): never color alone.

| Token | Standard | Night mode, as shown | In a theme |
| --- | --- | --- | --- |
| `disabledLabel` | `#6B6B6B`: 3.94:1 on black, 3.20:1 on a row, 3.46:1 on the dimmed fill | `#C80000` (`nightDisabledLabelUnderMultiply`, `Color(white: 0xC8 / 255)` under the red multiply): 3.46:1 on black, 3.29:1 on a night row, 3.42:1 on the night dimmed fill | The palette's disabled color |
| `disabledLabelHighContrast` | `#878787`: 5.85:1, 4.74:1 and 5.13:1 | `#C80000`, unchanged: in red on black there is no room for both a higher floor and a visible difference from enabled | The palette's Increase Contrast disabled color |
| `disabledFill` | `#141414`: `controlFill` 0.40 of the way from the background | `#080000` (`nightDisabledFillUnderMultiply`, `Color(white: 0x08 / 255)`): the night fill `#140000`, the same share | The palette's disabled fill |

Each kind of control, disabled (`NopeControlAppearance.disabled`; with Increase Contrast every `disabledLabel` below is `disabledLabelHighContrast`):

| Control | Fill | Text and symbols | Outline |
| --- | --- | --- | --- |
| A capsule, an icon button, a lens, a Q tile, a pill, not selected | `disabledFill` | `disabledLabel` | None; with Increase Contrast, 1 pt in the disabled color |
| The same, selected or on | `disabledLabel` | The background color (`selectedLabel`): the same ratio, 3.94:1 in Standard | As above |
| Words without a fill (a drive word that is not selected) | None | `disabledLabel` | None |
| A caption under a control ("No RAW") | None | `disabledLabel` | None |
| The shutter | None | Ring and disc in `disabledLabel` | None |
| A destructive button (Stop) that cannot be used | `disabledFill` | `disabledLabel`, not red | As the first row |
| Night Mode's own switch (`NightModeSwitch`), and the switch a theme draws | Track in the disabled fill | Label, knob and track outline in the disabled color | The track's outline |
| A row of a settings page or sheet that the system draws | The row, unchanged | The name in the row disabled color below (`nopeRowLabel()`); the explanation under it keeps the secondary color, because it is the reason. The system's switch, menu arrows and chevron keep the system's disabled drawing; a row the app draws as a button uses `NopeRowButtonStyle`, which, unlike `.plain`, doesn't fade a disabled row | None |

**Settings rows with Standard** (owner decision on #142, option (a)). Since 1.3.0 every screen with Standard is dark (the maintainer's decision of 2026-12-29), so only the dark values below are drawn; the light ones stay as the record of the rule. With Standard outside night mode the app keeps the system's rows, which are not the design's `#1C1C1C`: white and `#F2F2F7` in the light appearance, and black, `#1C1C1E` and `#2C2C2E` (a sheet's rows) in the dark one. On those, `#6B6B6B` measures 2.62:1 on a dark sheet row and `#878787` 3.59:1 in the light appearance with Increase Contrast, below the floors. So a disabled row's name, and only that, takes a light and dark pair worked out the same way on the system's own grounds (`NopeColor.rowDisabledLabel`, from `NopeThemePalette.systemRowDisabledLabel`): the page's background mixed toward the text color by the smallest share that keeps 3.15:1, or 4.65:1, on every ground of that appearance. Increase Contrast changes the system's grounds as well (the light page is `#EBEBF0`; the dark rows are `#242426` in a page and `#363638` in a sheet), so its pair is worked out on those: `#969696`, the value on the grounds without the setting, measures 4.08:1 on `#363638`. A unit test resolves the system's colors and holds them to these grounds (`SystemRowGroundsTests`).

| Appearance | Name | With Increase Contrast |
| --- | --- | --- |
| Light | `#878787`: 3.59:1 on white, 3.22:1 on `#F2F2F7` | `#666666`: 5.74:1 on white, 4.83:1 on `#EBEBF0` |
| Dark | `#787878`: 4.76:1 on black, 3.85:1 on `#1C1C1E`, 3.16:1 on `#2C2C2E` | `#A1A1A1`: 8.13:1 on black, 6.00:1 on `#242426`, 4.67:1 on `#363638` |

In night mode and in every other theme, rows are drawn by the app and their names take the camera's disabled color above.

On iPad, in the dark appearance, Settings is a popover whose rows were the system's gray glass (about `#7F7F7F` to `#8A8A8A` over the camera). No gray reaches 3:1 there (even the system's white text is about 3.4:1), so the popover is opaque in the dark appearance (owner decision, option (a)), with the system's grouped colors as on iPhone: the grouped background under the content (`CameraScreen`), and the rows in the system's grouped row color, `#2C2C2E`, drawn opaque (`NightModeRowBackground`, where `drawsOpaqueSystemRows` is on). With the background alone the rows stayed a lighter translucent gray (`#4A4A4C` measured on the iPad Air 11-inch (M4) Simulator, iOS 27.2), on which the name measured 2.00:1. The light appearance is unchanged.

Nothing else about a disabled control changes: its trait, its reason, and its size and place. The lens controls are the exception: while the lens can't be changed they are disabled but keep their normal look ([lens-while-busy.md](lens-while-busy.md), issue #303). Never disabled: warnings and the filled chips, Show Controls, and the theme tiles. The UI tests measure every disabled state (`DisabledContrastUITests`) against these floors.
