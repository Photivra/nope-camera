# Designs for 1.2.0

Status: proposed 2026-12-15 for release 1.2.0, with [docs/plans/1.2.0.md](../plans/1.2.0.md). Not built, and not in the screen counts of [README.md](README.md). The maintainer answered decisions 167 to 173 on 2026-12-15 (plan, section 9); the sections show those answers. All wording is a draft until the Honesty review. The figures in [release-1.2/](release-1.2/) are HTML sketches of layout, states and wording at true point sizes, not pixel-exact screens.

An earlier file with this name described the designs that became the final build of 1.1.0; it is `docs/design/release-1.1-final.md` on branch `plan-1.1.0-final`, and was removed from this branch on 2026-12-15 so that this name describes 1.2.0.

How this was made, and its limits:

- Every open issue of milestone 1.2.0 was read with its comments on 2026-12-15.
- The code was read on `n110f-FC` (1.1.0 build 8) for the files the plan lists. Other facts about the code come from the issues and are confirmed by each group before it builds.
- **Nothing was built, run or measured.** No Simulator picture was taken. Statements about what iOS does are marked as assumptions, with the step that settles them.

Rules every section follows (as in 1.1.0):

- **Shared parts, and a form chosen by need.** Where two cases have the same need they use the same form.
- **Quick Controls (Q) is not changed,** except that its Dim After and theme values show the new choices and names.
- **No setting copies an iOS setting.**
- **Night Mode** stays red on black for everything the app draws.
- **Accessibility is part of each design:** contrast (4.5:1 text, 3:1 marks and controls, 3:1 disabled; the themes 7:1 for text), no clipped or truncated text at any Dynamic Type size, 44-point targets, VoiceOver labels and order, Reduce Motion, Differentiate Without Color, right-to-left layout. Each section lists only what is particular to it.
- **Wording:** U.S. English; "Photivra Nope Camera" in full where the app is named. Nothing describes a feature that is not built and verified.
- **Strings** are numbered from 529 (section 15). "H" marks a string for `Honesty.xcstrings`.

| Section | Issues | What | Figure |
| --- | --- | --- | --- |
| 1 | 281, 291, 274 | New defaults; Interval remembered | none (no new screen) |
| 2 | 266, 267 | "No RAW" kept clear of the edges; a switch to hide it | [lenses.html](release-1.2/lenses.html) |
| 3 | 297, 302, 303 (295 is in 1.1.0; 296 has no case left) | The front camera, one-lens groups, Switch Camera and busy lenses | [lenses.html](release-1.2/lenses.html) |
| 4 | 258 | Close the steady hint | [lenses.html](release-1.2/lenses.html) |
| 5 | 256 | Light Meter: work out the ISO | none (rows listed) |
| 6 | 282, 283, 285 | Three text fixes and the sheet title | none (words only) |
| 7 | 195 | Open Help and Open Quick Start for Siri and Shortcuts | none (no new screen) |
| 8 | 293 | iPad: the shooting mode capsule fits its words | [ipad-modes.html](release-1.2/ipad-modes.html) |
| 9 | 257, 298 | Sixteen themes, one-word names, full-row Custom Colors | [themes.html](release-1.2/themes.html) |
| 10 | 269 | Night Mode through the palette | none (no visible change) |
| 11 | 260 | Longer Dim After times | none (rows listed) |
| 12 | 272 | The clean-view swipe follows the layout | none (mapping table) |
| 13 | 259 | Moving the legend, histogram and readout | [lenses.html](release-1.2/lenses.html), last panel |
| 14 | 254 | Signposts and redrawn comps | none |
| 15 | | Draft strings | |

## 1. New defaults; Interval remembered (issues 281, 291, 274)

No new screen. What a person sees:

- **Look** (Settings › HEIF and JPEG Copies › Look): Flat is checked on a new install and after Factory Defaults. An update from 1.1.0 keeps Standard (decided 2026-12-14). The manual's Look topic names Flat as the default through `{fact:look.default}`.
- **HEIF Compression and JPEG Compression:** one group of three choices, highest first (as section 18 of the 1.1.0 final designs set): Maximum Quality, High, Medium. The System Default group and its row are gone. Maximum Quality is checked on a new install. A person who had System Default sees Maximum Quality checked, and nothing else in Settings changes.
- **Interval:** the Interval card opens with the photo count and spacing used last, also after a relaunch. The camera still opens on Single, never on Interval. A preset or a Shortcut that sets Interval values uses its own.
- **Factory Defaults' confirmation** is unchanged; its list of what is reset already covers these settings.

## 2. "No RAW" clear of the edges; a switch to hide it (issues 266, 267)

### 2.1 The inset

- **A token, `NopeSpace.noRAWInset`, 4 points:** the least space between the "No RAW" text's frame and the button's outline on each side, measured to the outline's continuous corner where the text is beside a corner. Chosen by the design lead: the two-line lens item is 36 points high with 8 points each side (`LensTwoLineStyle`), so 4 points keeps both lines inside without changing the 44-point row.
- **Where it applies:** the lens button, upright and sideways; the pinch label; the lens rows at accessibility sizes; the line under a manual control's value; and any other camera button that shows the words (`FormatChip`, `LensBusy` were named by the issue; the group checks each).

### 2.2 The short form: "RAW" struck through

- **Used where "No RAW" can't keep the inset:** sideways, where the label is 36 points wide and today wraps to "No" over "RAW", and at the text sizes where the measured two-line item would fail the inset. Upright at the default sizes, the words stay.
- **Drawn by the app,** not a symbol or a font glyph: the word "RAW" in the label's style, with one straight line from the text frame's lower leading corner to its upper trailing corner, extended 1 point past each end, 1.5 points thick (2 points with Bold Text), in the text's own color, so it has the text's contrast (at least 4.5:1, above the 3:1 the issue asks for). In right-to-left the line mirrors.
- **The name is unchanged:** VoiceOver and Voice Control still say "No RAW"; the Large Content Viewer shows "No RAW" in words. If neither form fits, the item grows or the layout uses the lens rows; text is never clipped.

### 2.3 The switch

- **"Show No RAW on Lens Buttons"** (string 529), a switch, on by default, in Settings › Camera after the lens settings. Footer (string 530, H): "Lens buttons say No RAW on lenses that can't save a RAW file. With this off, the format on the camera still says when a photo won't be RAW."
- **Off:** a lens without RAW is drawn as a one-line capsule like the others. The format status ("Processed: No RAW on This Lens", with its triangle) and the lens button's spoken value are unchanged. Not a Siri or Shortcuts action (a display setting). In presets, Settings search ("no raw", "lens labels") and the lenses topic.
- **Figure:** [lenses.html](release-1.2/lenses.html), panels A and B.

## 3. The front camera, one-lens groups, Switch Camera and busy lenses (issues 297, 302, 303, 296)

**Changed 2026-12-15:** issue 295 (Switch Camera selected while a front lens is in use) moved into a 1.1.0 change. Section 3.4 now describes what 1.1.0 ships, as the starting point; 1.2.0 changes nothing in it, and sections 3.3 and 3.5 say how the label and the busy rule sit beside it. Where 1.1.0 builds it differently from 3.4, 1.1.0's version wins and this section is corrected.

One design for these issues and 1.1.0's issue 295, as the maintainer asked (comment on #297, 2026-12-14). It builds on 1.1.0 build 8 (#294), where a single front camera hides the lens buttons and keeps their place.

### 3.1 The rule

**Changed 2026-12-15 (the maintainer):** 1.1.0 build 8 hid the lens buttons while a single front lens was in use (#294). The maintainer reversed that the same day: while the front camera is in use with no front choice, the lens buttons show the rear lenses with none selected, as 1.1.0 did before build 8 (`CameraSwitch.lensGroup` on `main`). The 1.1.0 change that ships #295 restores it. This section follows that rule; the label of 3.3 is now for a single rear lens only, and issue 296 has no case left (3.6).

The lens group is computed once, after the setting of 3.2 is applied (`CameraSwitch.lensGroup`):

| Lens in use | What the lens buttons' place shows |
| --- | --- |
| A rear lens, and the device has two or more rear lenses | The rear lens buttons, the one in use selected |
| A rear lens, and it is the device's only rear lens | The **lens label** (3.3): the lens's information, not a button |
| A front lens, with a front choice (Front Camera Choices on, two front choices) | The front lens buttons, the one in use selected |
| A front lens, with no front choice (one front camera, or Front Camera Choices off) | The rear lens buttons, **none selected**; a tap changes to that rear lens. With a single rear lens, that one lens as a button, not selected |
| None (before the camera is ready) | Nothing, the place kept |

Switch Camera is shown wherever it is today, and is **selected** (3.4) while a front lens is in use.

| Device | Front Camera Choices | Rear lens in use | Front lens in use |
| --- | --- | --- | --- |
| One front camera | not shown | rear buttons (or the label, one rear lens) | rear buttons, none selected; Switch Camera selected |
| Two front choices (`twoFront`, such as the iPad Air (5th generation)) | off (default) | rear buttons | rear buttons, none selected; Switch Camera selected |
| Two front choices | on | rear buttons | front buttons 0.5× and 1×; Switch Camera selected |

### 3.2 Front Camera Choices (issue 297)

- **Name:** "Front Camera Choices" (string 531), a switch in Settings › Camera, beside the other lens settings. Off by default (the maintainer, 2026-12-14). Off for updates from 1.1.0 too (decision 169, 2026-12-15).
- **Shown only where it changes something:** on a device where `Lens.frontChoices` offers two or more front lenses. Elsewhere the row is not shown (progressive enhancement).
- **Footer** (string 532, H), in two versions:
  - Until device check D3 has recorded how the front 0.5× is made: "Offers the front camera's other choices, such as 0.5×. When this is off, the front camera has one choice." It says what the switch does and nothing about how the choice is made.
  - If D3 shows the 0.5× is made from the same sensor as 1× (for example a crop): "Offers the front camera's other choices, such as 0.5×. They are another view from the same front camera, not a second camera. Off, the front camera has one choice." Only this version says why, so it ships only with D3's evidence (the maintainer's comment of 2026-12-14).
  - Each with Learn More to the two-front-cameras topic.
- **Off:** the front camera has one choice, the main front lens (`Lens.defaultFront`), so while it is in use the lens buttons show the rear lenses with none selected (3.1). Switch Camera goes to the main front lens. A hidden front lens last used is never the target.
- **Turned off while a hidden front lens is in use** (in Settings, or by a preset): the camera changes to the main front lens when Settings closes, as a lens change does, with its haptic. During a countdown or series a preset can't be applied (1.1.0 rule), so this never happens mid-series.
- **iPhone Duo:** the front camera beside each display is a separate camera (`Lens.frontBeside`), not a choice; the setting does not change which one is used. **Assumption:** the Duo's front cameras report no shared magnification, so `frontChoices` offers none there; checked with the `CameraLayoutTests` fakes when built, and on a device with #288.
- **Presets:** saved and restored; the preset summary lists it with the other camera settings. **Search:** "front", "0.5", "selfie". Not a Siri or Shortcuts action.

### 3.3 The lens label (issue 302)

For a device's only rear lens while it is in use (3.1). Since the reversal of 2026-12-15 it is never shown for a front lens.

**Decision 172 (2026-12-15): text on the contrast backing, no capsule.**

- The lens's magnification ("1×"), and "No RAW" under it where the lens has no Bayer RAW (with section 2's rules and the switch of 2.3), drawn in the secondary text style on the backing used over the picture, in exactly the frame the lens group occupies, so nothing around it moves when the label replaces the buttons.
- No capsule and no fill: a capsule reads as a button. No pressed state, no haptic, no slide.
- **VoiceOver:** one static text element, read as the lens's name and magnification, then "No RAW" with its reason where it applies ("Wide, 1×"). No button trait, no hint. **Voice Control:** no tap target. The viewfinder's lens announcement is unchanged. Large Content Viewer: shows the same text.
- **Not a control,** so section 3.5 doesn't apply to it, and it is not excluded from the clean-view swipe (3.6).
- **Figure:** panel C.

### 3.4 Switch Camera selected (issue 295, shipped in 1.1.0)

As designed for issue 295 and built in 1.1.0; listed here because the label and the busy rule depend on it.


- **While a front lens is in use,** Switch Camera takes the selected look of a lens button: the white fill with the symbol in the selected foreground (`NopeCapsuleStyle(isSelected: true)`'s colors on the round button). On a rear lens it returns to its normal look.
- **Contrast:** the symbol on white is the selected lens's pair (black on white, 21:1); the white circle against the dark row and the backing over the picture is at least 3:1 in every theme. In Night Mode it takes Night Mode's selected look (the lens buttons' selected red, with the night ink symbol), measured at 3:1. With Increase Contrast, the existing outline of selected controls.
- **VoiceOver:** the selected trait while a front lens is in use, and the value "Front camera" (string 533, added in 1.1.0 with its own number there); Voice Control name unchanged ("Switch Camera").
- **Pressed and disabled:** pressed as today; disabled (busy) keeps the look (3.5).
- **Figure:** panel C and D.

### 3.5 No dimming while busy (issue 303)

- During a photo, bracket, countdown, burst, interval series, astro run or comparison, the lens buttons, lens rows, Switch Camera and the close-up hint's switch button **keep their look** and ignore taps (the maintainer, 2026-12-15). Switch Camera stays white while a front lens is in use.
- They are still reported as unavailable: `.disabled`, so VoiceOver reads "dimmed"; during a series the hint "The camera is taking photos. Try again when it's done." stays. Voice Control, Switch Control and Full Keyboard Access can't activate them.
- **Only the shutter shows progress.** Its in-progress look is unchanged from 1.1.0 and is checked in every theme, Night Mode, Increase Contrast and both layouts (the maintainer's design check).
- `docs/design/lens-while-busy.md` records the exception: a control that looks enabled but ignores a tap, for the length of a capture, with the reason.

### 3.6 The clean-view swipe (issue 296)

- **No case left after 2026-12-15.** Issue 296 was about the place of the lens buttons hidden on a single front camera, which still blocked the swipe. With the buttons shown again (3.1), nothing is hidden there. Recommended: close issue 296 once the 1.1.0 change ships, after checking on that build that a swipe from the lens row does what it did in 1.1.0. The label of 3.3 is not a control and is not excluded from the swipe.

## 4. Close the steady hint (issue 258)

- **A close button** on "Hold it steady or use a tripod.", the one `NoticeHint` already draws for the close-up hint (`dismiss:`): the `xmark` symbol, a 44-point target, the VoiceOver label "Close Hint" (string 534) and the Voice Control name "Close". In Night Mode it is red on black like the hint.
- **How long it lasts (decision 170, 2026-12-15):** until the shutter is fast enough again. The next time the shutter is too slow to hold, the hint returns. This is the close-up hint's rule (it returns when the lens changes).
- **Show Steady Hint** in Settings › Screen is unchanged: off, the hint never shows. Closing the hint does not change the switch.
- **Other hints:** the close-up hint already has the button; the viewer's preview hint is a note in a sheet, not over the picture, and keeps no button.
- **Figure:** panel E.

## 5. Light Meter: work out the ISO (issue 256)

As designed on 2026-12-09 and answered that day (`docs/plans/1.3.0-developer-base.md`, section 5.9). In short:

- **Calculate** has three segments: Shutter, Aperture, ISO. With ISO worked out, the Film or Sensor ISO row is hidden and the group begins with Calculate; Aperture and Shutter are the two given values.
- **The result:** "ISO 400", the nearest third of a stop in 25 to 6400, with "Nearest third of a stop. Exact: ISO 387." under it. Outside 25 to 6400 the exact value alone ("ISO 12", "ISO 25,600"); below ISO 1, one decimal place.
- **VoiceOver:** one element, "ISO, 400. Nearest third of a stop. Exact: ISO 387."
- **At the accessibility sizes,** if "Aperture" would be clipped in three segments on a 375-point screen, Calculate becomes a menu row; the UI test at the largest size decides.
- **Strings:** 535 to 538 (they were 518 to 521 in the 2026-12-09 plan).

## 6. Three text fixes and the sheet title (issues 282, 283, 285)

- **Live Activity** (string 539, H, replacing the 1.1.0 string at `SettingsScreen.swift:534`): "Shows a series' progress on the Lock Screen, and in the Dynamic Island on iPhones that have one, when you leave Photivra Nope Camera. Counts only; the app sends nothing." One wording, true on every device: iOS offers no API that reports a Dynamic Island (plan, R2), and a list of models would go stale.
- **Manual** (no interface string): `shoot-raw.md`, "The RAW file is one frame, never several frames merged into one."; `unprocessed.md`, "It is one frame, never several frames merged into one." The `proraw` keyword stays.
- **The sheet title** (What's in This Photo, and every sheet with "?" and Done): the title is centered in the bar on every iPhone size. It is set as the bar's principal item, so the two trailing buttons no longer push it toward the leading edge. **Assumption:** a principal toolbar item stays centered when the trailing items fit beside it; the 402-point UI test confirms it. Where the title and the buttons don't fit together (the largest text sizes), the title wraps to two lines and stays centered; it is never truncated. "?" and Done keep their 44-point targets and places (design 19 of the 1.1.0 final designs).

## 7. Open Help and Open Quick Start (issue 195)

- **Two actions:** "Open Help" and "Open Quick Start" (strings 540 and 541), each opening the app on Help's home page or on Quick Start, through the Assistant Access check, reading no photo and changing no setting.
- **Phrases** follow the existing App Shortcuts phrases' pattern for the app's name (design 10 of the 1.1.0 final designs): for example "Open Help in Photivra Nope Camera" (strings 542 and 543).
- **Not on the Lock Screen camera:** Help is not shown there, so neither action is offered while the device is locked.
- The manual's Siri and Shortcuts topic lists both.

## 8. iPad: the shooting mode capsule fits its words (issue 293)

**Decision 173 (2026-12-15): centered under the mode card.**

- The capsule behind Single, Timer, Burst and Interval ends `NopeSpace.xs` past the first and last words' own shapes, plus the capsule's padding, and is centered in the stack. It is never wider than the stack; when the words need more, the existing fit rules apply (padding tightens, then the row scrolls).
- The mode card above keeps its width. The two no longer share their edges, which section 7 of the 1.1.0 final designs set; that note is marked superseded.
- With fewer modes shown (down to Single alone), the capsule shrinks with them and stays centered. Right-to-left, Night Mode, both orientations and every text size as today.
- **Figure:** [ipad-modes.html](release-1.2/ipad-modes.html).

## 9. Sixteen themes, one-word names, full-row Custom Colors (issues 257, 298)

### 9.1 The themes and their names

The seven dark themes are as computed on 2026-12-09 (`docs/plans/1.3.0-developer-base.md`, 5.10): white text (Dark Purple keeps yellow), each "toward" step, every text ratio above 7:1 and secondary text above 4.5:1. Names by decision 167 (2026-12-15) and issue 298 (2026-12-14):

| Order | Name | Identifier | Background | Text |
| --- | --- | --- | --- | --- |
| 1 | Standard | `standard` | `#000000` | white |
| 2 | White | `white` | (as 1.1.0) | (as 1.1.0) |
| 3 | Pink (was Hot Pink) | `hotPink` | `#FF69B4` | black |
| 4 | Dark Pink | `darkHotPink` | `#33051E` | white |
| 5 | Green | `green` | `#46552C` | white |
| 6 | Dark Green | `darkGreen` | `#141A0A` | white |
| 7 | Red | `red` | `#A3120F` | white |
| 8 | Dark Red | `darkRed` | `#2E0504` | white |
| 9 | Blue | `blue` | `#0B3C8C` | white |
| 10 | Dark Blue | `darkBlue` | `#031330` | white |
| 11 | Orange | `orange` | `#FF8A1F` | black |
| 12 | Dark Orange | `darkOrange` | `#331A02` | white |
| 13 | Purple (was Purple and Yellow) | `purpleAndYellow` | `#3F2378` | `#FFD60A` |
| 14 | Dark Purple | `darkPurpleAndYellow` | `#150A2B` | `#FFD60A` |
| 15 | Gray | `gray` | `#4A4A4A` | white |
| 16 | Dark Gray | `darkGray` | `#1A1A1A` | white |
| — | Custom | `custom` | the person's | the person's |

- **Identifiers keep the old names** (`hotPink`, `purpleAndYellow`) so stored settings, presets and Shortcuts load with no migration; the new identifiers follow them. A stored theme is its identifier; an unknown one (a 1.2.0 theme read by an older build) is the compatibility case of 5.10 of the 2026-12-09 plan, which group TH traces first.
- **Names** (strings 544 to 552): "Pink", "Purple", and the seven "Dark" names. Each translator comment says what the theme looks like ("Dark Purple: a near-black violet background with yellow text").
- **Dark Purple's rows** come out muted brown-violet (`#2F2027`) under the "toward" rule; the figure shows it, and the maintainer looks at it on a phone before it ships.
- **The grid:** eight rows of two, each dark theme beside its original, then Custom. A two-line name ("Dark Purple" may wrap at large sizes) makes its row as tall as the longer tile. At accessibility sizes the grid is one column (to confirm in the build).
- **Figure:** [themes.html](release-1.2/themes.html).

### 9.2 Custom Colors rows

- Each row ("Background", "Text and Buttons") is one control across the full width and height: the system `ColorPicker` with the row as its label, so a tap anywhere on the row opens the picker. The swatch stays at the trailing end. **Assumption:** `ColorPicker`'s whole label is its tap target in a `List` row; if the build shows only the swatch opens it, the row becomes a button that presents the picker.
- **VoiceOver:** one element per row, the label as its name and the color as its value; Full Keyboard Access focuses the row.

## 10. Night Mode through the palette (issue 269)

No visible change: Night Mode looks exactly as in 1.1.0. The design is the list of palette roles, each with one Night value (red on black), which group NM confirms against 1.1.0's colors before it builds:

- The theme roles: background, text levels (primary, secondary, tertiary, disabled), rows, fills, panels, separators, tint.
- The roles a theme doesn't set today: warnings, the false-color legend, zebras, the histogram, success and status marks, the selected fill and its foreground.
- The red multiply stays only on images: the viewfinder and photo thumbnails.
- System-drawn parts (menus, alerts, the keyboard, the system switch) keep their 1.1.0 handling.

## 11. Longer Dim After times (issue 260)

With decision 168 (a), 2026-12-15: Keep Screen On keeps the camera live until the screen dims.

- **What 1.1.0 does (read in the code, not measured):** Keep Screen On is used only while the camera runs (`KeepScreenOnConditions.isCameraRunning`), and the idle pause stops the camera after 180 seconds without activity (`IdlePause.period`) whatever Keep Screen On says (design 37.2 of 1.1.0). So when nothing is touched, the camera pauses at 3 minutes and Keep Screen On ends, and Dim After's 5 minutes is never reached. Device check D4 confirms it on a phone.
- **Choices,** in the picker and in Q, in this order: 1 Minute, 2 Minutes, 5 Minutes, 15 Minutes, 30 Minutes, 45 Minutes, 1 Hour, Never (strings 553 to 556 for the new four; the formatting is the system's duration style, as the existing values). The default stays 2 minutes.
- **The rule while Keep Screen On is on, the camera screen is in front and Low Power Mode is off:**
  1. The idle pause waits for the Dim After time instead of 3 minutes. The picture stays live and bright.
  2. At the Dim After time, the screen dims to 10% and the camera pauses, together. The paused message shows on the dimmed screen; a touch brightens the screen and resumes the camera, and does nothing else.
  3. The phone's Auto-Lock applies again at the limit, which rises from 30 minutes to **1 hour** after the last touch or photo, so that every Dim After value comes before it. With Never, the camera stays live and bright until the limit.
- **Unchanged:** with Keep Screen On off, the idle pause is 3 minutes. In Low Power Mode the screen dims after 30 seconds and the idle pause is 3 minutes, whatever Dim After says. Battery Low and heat end Keep Screen On as today. A series keeps its own rules.
- **Keep Screen On's explanation** (string 557, H, replacing 1.1.0's): "While the camera is showing, the screen stays on, and the camera stays live until the screen dims. After 1 hour without a touch, the phone's Auto-Lock applies again. Uses more battery. Not used while Battery Low shows." Any statement of how much battery is used waits for D4.
- **Compatibility:** a stored value an older build doesn't know falls back to 2 minutes (the default); group DA confirms that `NopeSettings` already falls back rather than resetting other settings.

## 12. The clean-view swipe follows the layout (issue 272)

| Layout | Controls are | Hides the controls | Shows them |
| --- | --- | --- | --- |
| Stacked, upright (iPhone portrait) | below the picture | swipe down | swipe up |
| Column (iPhone landscape, iPad) | on one side | swipe toward that side | swipe away from it |

- **The side is where the controls are on screen,** not the device's orientation: turned the other way, or in right-to-left, the side follows the layout.
- **In the column layout the vertical swipe keeps working too,** so a person who learned it in 1.1.0 isn't stopped. A swipe counts by its larger component.
- The excluded areas (the shutter, the lens buttons while shown) stay excluded. Hide Controls and Show Controls in Q remain the equivalents.
- The manual's clean-view topic and the Guide describe the gesture as "toward the controls".

## 13. Moving the legend, histogram and readout (issue 259)

Decision 171 (b), 2026-12-15: each overlay goes where it is dropped.

- **Moving by touch:** touch and hold the overlay (0.4 s, the system's long-press time) until it lifts, then drag; it stays where it is released. A tap on the picture still focuses and places the spot; a drag that does not start on an overlay is not a move. With Reduce Motion, no lift animation.
- **Where it may stay:** inside the picture, at least `NopeSpace.s` from its edges, not over a control, menu or another overlay (the 1.1.0 no-overlap rule). Released over one of those, it moves to the nearest position that is free, along the shortest path. The overlay never leaves the picture while dragged.
- **Stored relative to the picture,** not in points: the overlay's center as a fraction of the picture's width and height, measured from the leading and top edges, for each layout (stacked upright, stacked sideways, column). So a change of window size (split view, rotation within a layout, another iPad size) keeps it in the same relative place, and right-to-left mirrors it. After a size change, the rule above is applied again, so it is never left over a control.
- **Moving without dragging:** each overlay has the VoiceOver actions "Move Up", "Move Down", "Move Leading", "Move Trailing" (each a tenth of the picture) and "Move to Original Place" (strings 558 to 562), which Voice Control ("Move Histogram Up") and Switch Control use too. VoiceOver announces where it ended, as "top leading", "center" or the like (string 563, one template).
- **Reset All Settings** returns them to today's places. **Presets** store and restore them; a preset saved before 1.2.0 holds no places and leaves them as they are.
- **Clean view and Night Mode:** the overlays keep their places; nothing else changes.
- **Figure:** [lenses.html](release-1.2/lenses.html), panel F.

## 14. Signposts and redrawn comps (issue 254)

No screen. The three signposts are in the plan (3.16). The comps are redrawn last: each figure in `docs/design/` that shows a screen is compared with a 1.2.0 Simulator picture and redrawn, or marked superseded.

## 15. Draft strings

| # | Table | Text | Comment for translators |
| --- | --- | --- | --- |
| 529 | Localizable | Show No RAW on Lens Buttons | Switch in Settings › Camera: shows or hides the No RAW label on camera buttons for lenses that can't save RAW. |
| 530 | H | Lens buttons say No RAW on lenses that can't save a RAW file. With this off, the format on the camera still says when a photo won't be RAW. | Footer of the switch above. Must not claim more than the English. |
| 531 | Localizable | Front Camera Choices | Switch in Settings › Camera: offers the front camera's extra choices, such as 0.5×. |
| 532 | H | (two versions, section 3.2) | Footer of Front Camera Choices. The longer version ships only with the device check's evidence. |
| 533 | — | (moved to 1.1.0 with issue 295) | |
| 534 | Localizable | Close Hint | VoiceOver label of the close button on a camera hint. |
| 535–538 | Localizable | (Light Meter, section 5) | As 518 to 521 of the 2026-12-09 plan. |
| 539 | H | Shows a series' progress on the Lock Screen, and in the Dynamic Island on iPhones that have one, when you leave Photivra Nope Camera. Counts only; the app sends nothing. | Explains the Live Activity switch. Keep "Photivra Nope Camera" unchanged. |
| 540 | Localizable | Open Help | Siri and Shortcuts action: opens the app's Help. |
| 541 | Localizable | Open Quick Start | Siri and Shortcuts action: opens Quick Start, the short introduction. |
| 542–543 | Localizable | (phrases, section 7) | App Shortcuts phrases for 540 and 541. |
| 544 | Localizable | Pink | Theme name (was Hot Pink): a hot pink background with black text. |
| 545 | Localizable | Purple | Theme name (was Purple and Yellow): a deep purple background with yellow text. |
| 546–552 | Localizable | Dark Pink, Dark Green, Dark Red, Dark Blue, Dark Orange, Dark Purple, Dark Gray | Theme names: a near-black background in the hue named, with white text (yellow for Dark Purple). |
| 553–556 | Localizable | 15 Minutes, 30 Minutes, 45 Minutes, 1 Hour | Dim After choices, if the system's duration format is not used for them. |
| 557 | H | (Keep Screen On, section 11) | Replaces the 1.1.0 explanation. Must not claim more than the English. |
| 558–562 | Localizable | Move Up; Move Down; Move Leading; Move Trailing; Move to Original Place | VoiceOver actions that move a viewfinder overlay (the histogram, the false-color legend, the readout) by a tenth of the picture, or back to where the app puts it. |
| 563 | Localizable | Moved to %@ | VoiceOver announcement after a move; the value is a place in the picture such as \"top leading\" or \"center\". |
