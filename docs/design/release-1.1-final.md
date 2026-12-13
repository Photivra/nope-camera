# Designs for 1.1.0, final build

**Updated 2026-12-08: this is now part of release 1.1.0.** The owner moved every open 1.2.0 issue into 1.1.0 (issue 252); there is no separate 1.2.0 release. This file was `release-1.2.md` and its figures `release-1.2/`; they are renamed `release-1.1-final.md` and `release-1.1-final/` because `release-1.1.md` and `release-1.1/` already name the designs of the first part of 1.1.0 (branch `plan-1.1.0`). Sections 1 to 14 are as written on 2026-12-07 and still say "1.2.0" in places: read it as "the final build of 1.1.0". **Sections 15 to 28 were added on 2026-12-08** for the issues filed after the plan (issue 253): 234, 237 to 239, 241 to 245 and 247 to 250. They were written against `int-1.1.0` at `05b38c4a`. **Their decisions, 121 to 145, were answered by the owner on 2026-12-08** (plan, 9.6): (a) for each, except 136, where the owner decided that issues 245 and 248 are built and ship in 1.1.0. The sections show option (a), so they stand as drawn. **The owner approved every screen design and figure as drafted the same day.** Issue 240 was closed as merged into issue 220 and is covered by section 4.

**Added 2026-12-11: sections 33 to 38, for issues 261 to 265,** written against `int-1.1.0` at `89c0422b` with the maintainer's decisions of 2026-12-11 on those issues. Decisions 146 to 149 (plan, 9.7) were answered (a) by the maintainer on 2026-12-11; the sections show option (a) of each. Section 36 changes section 25 (Q's panel is solid), section 35 changes section 6.3 (the words when a preview was let go), and section 37 changes section 8 (the delay and the speed are kept). Nothing here was built, run or measured.

**Two sections change Quick Controls (Q): 22 and 23.** The owner decided on 2026-12-08 that both are built and ship in 1.1.0 (decision 136). Every other section leaves Q's tiles and behavior as they are. Section 36 (2026-12-11) makes Q's panel solid and changes nothing else in Q.

**Corrections to earlier sections, from the review of 2026-12-08** (plan, section 13): in section 2B the tile and the sheet are named "Manual Tools", not "Pro Tools" (section 16); in section 2C `NopeSize.quietOutline` is not removed, because the Light Meter's outline uses it, and it is renamed `NopeSize.guideOutline`; in sections 5A and 5B "1.1" as an earlier version means the 1.1.0 test builds, since 1.1.0 was not released, and decision 143 (a) replaces decision 120: Shutter Sound is on for everyone on first launch, and a stored choice is kept (the note at the start of section 5B); where a section says the "?" or Done of a sheet is unchanged, section 19 now applies.

Status: proposed 2026-12-07 for release 1.2.0. Not built, and not in the screen counts of [README.md](README.md). **The owner answered decisions 90 to 103 on 2026-12-07** ([docs/plans/1.1.0-final.md](../plans/1.1.0-final.md), section 9), and this document is in step with the answers: issue 202 moved to milestone 1.3.0 (section 11), issue 208 moved to the backlog (section 13, kept for a later plan), and issue 207 is built without a research gate (section 12). Seven choices by the design lead that a person would see were put to the owner as decisions 104 to 110 and answered (a) the same day (plan, 9.1); this document shows those options. All wording is a draft until the Honesty review. The figures are HTML and SVG files in [release-1.1-final/](release-1.1-final/); they are sketches of layout, states and wording at true point sizes, not pixel-exact screens. The full screen set (`screens/`) is redrawn when each design is accepted and built.

How this was made, and its limits:

- Every open issue of milestone 1.2.0 was read with its comments on 2026-12-07: issues 202, 207, 208 and 217 to 228. Issues 229, 230 and 231 joined the milestone later the same day and are sections 2A, 2B and 2C; issues 232 and 233 followed and are sections 5A and 5B. Issue 206 (milestone 1.3.0) was read because issue 202 belongs to it.
- The code was read on `int-1.1.0` at `4051f9d8`, which holds 1.1.0 as far as it is built. File names and line numbers are from that commit. Two fixes are still to land there (a capture failure and a movement in Save Preset); neither changes a file's role in this design.
- **Nothing was built, run or measured.** No Simulator picture was taken: the machine was running test suites. The "Before" figures are redrawn from the code and from the issues' descriptions. Sizes of text are estimated from the system's type sizes and are confirmed when each part is built.
- Statements about what iOS, a file format or another app does are marked as assumptions, each with the research step that settles it (plan, section 4).
- An earlier document with this file's name, on branch `plan-1.1.0`, described issue 83 (protection for high-risk use), which is now in milestone 1.3.0. It was renamed there to `release-1.3.md` on 2026-12-07 (decision 91).

Rules every section follows:

- **Shared parts, and a few forms chosen by need.** A form is chosen by what the person needs at that moment, not to make every case look alike. Where two cases have the same need they use the same form; where the needs differ, the forms differ and share their parts (type styles, marks, spacing, button styles, reading order).
- **Quick Controls (Q) is not changed, except by sections 22 and 23,** which the owner decided to include in 1.1.0 (decision 136). Section 36 (added 2026-12-11, the maintainer's decision on issue 264) changes Q's background only. No other section adds, removes, reorders or edits a tile, and nothing else new opens from Q.
- **No setting copies an iOS setting.**
- **Night Mode** stays red on black for everything the app draws. A section says so where a new part needs more than the camera's night filter.
- **Accessibility is part of each design:** contrast (4.5:1 text, 3:1 marks and controls, 3:1 disabled), no clipped or truncated text at any Dynamic Type size, 44-point targets, VoiceOver labels and order, Reduce Motion, Differentiate Without Color, right-to-left layout. Each section lists only what is particular to it.
- **Wording:** U.S. English. The app is "Photivra Nope Camera" on first use in a passage and "the app" after it; "nope." appears only where an existing interface string is quoted. Nothing describes a feature that is not built and verified; zebras and false color are described in the store text, the site and the manual only after their device check has passed (section 12).
- **Strings** are numbered from 400, leaving 330 to 399 for 1.1.0. "H" marks a string for `Honesty.xcstrings`. Every string has its translator comment. English only.

| Section | Issue | What | Figure |
| --- | --- | --- | --- |
| 1 | 218 | App icon: the "n" centered in the frame | [icon-centering.svg](release-1.1-final/icon-centering.svg) |
| 2 | 219 | Lens button: "1×" with "No RAW" | [lens-button.html](release-1.1-final/lens-button.html) |
| 2A | 229 | Manual readout row: fixed tile widths (added 2026-12-07) | [readout-row.html](release-1.1-final/readout-row.html) |
| 2B | 230 | Manual row: Pro Tools in one tap; All Auto inside Pro Tools (added 2026-12-07) | [pro-tools.html](release-1.1-final/pro-tools.html) |
| 2C | 231 | Clean view: the eye button, filled (added 2026-12-07) | [eye-button.html](release-1.1-final/eye-button.html) |
| 3 | 221 | Notices and error messages: shared parts, six forms | [notices.html](release-1.1-final/notices.html) |
| 4 | 220 | Settings: one structure for every choice row | [settings-rows.html](release-1.1-final/settings-rows.html) |
| 5 | 228 | About without the How to Use nope. row | [settings-rows.html](release-1.1-final/settings-rows.html) |
| 5A | 232 | Shutter Sound: the On text names Silent Mode (added 2026-12-07) | none (words only) |
| 5B | 233 | Shutter Sound: on by default for new installs (added 2026-12-07) | none (no new screen) |
| 6 | 222, 217 | Last Photo viewer: one layout system | [viewer.html](release-1.1-final/viewer.html) |
| 7 | 224 | Running cards for shooting modes | [mode-cards.html](release-1.1-final/mode-cards.html) |
| 8 | 225 | Timer and Burst options on the card | [mode-cards.html](release-1.1-final/mode-cards.html) |
| 9 | 226 | Watch remote: one row structure | [watch-rows.html](release-1.1-final/watch-rows.html) |
| 10 | 227 | The full name in Siri answers, Shortcuts, the Live Activity and the control | none (words only) |
| 11 | 202 | Reusable modules as a Swift package: moved to milestone 1.3.0 | none (no screen) |
| 12 | 207 | Zebras and false color | [exposure-aids.html](release-1.1-final/exposure-aids.html) |
| 13 | 208 | Clip-on and anamorphic lenses: moved to the backlog, not in 1.2.0 | [clip-on-lens.html](release-1.1-final/clip-on-lens.html) |
| 15 | 237 | Quick Start, and a last slide that opens Help (added 2026-12-08) | [quick-start.html](release-1.1-final/quick-start.html) |
| 16 | 238 | Pro Tools becomes Manual Tools (added 2026-12-08) | [help-button.html](release-1.1-final/help-button.html) |
| 17 | 239 | Lens row and shooting modes: slide to select (added 2026-12-08) | [row-drag.html](release-1.1-final/row-drag.html) |
| 18 | 241 | Quality menus: highest first (added 2026-12-08) | [quality-menus.html](release-1.1-final/quality-menus.html) |
| 19 | 242 | The Help "?" button, and one top bar for sheets (added 2026-12-08) | [help-button.html](release-1.1-final/help-button.html) |
| 20 | 243 | Light Meter: tap the picture to place the spot (added 2026-12-08) | [light-meter.html](release-1.1-final/light-meter.html) |
| 21 | 244 | Light Meter: no For Another Camera heading (added 2026-12-08) | [light-meter.html](release-1.1-final/light-meter.html) |
| 22 | 245 | Q: a Light Meter tile (added 2026-12-08; in 1.1.0 by decision 136) | [quick-menu.html](release-1.1-final/quick-menu.html) |
| 23 | 248 | Q: more space above Hide Controls and Settings (added 2026-12-08; in 1.1.0 by decision 136) | [quick-menu.html](release-1.1-final/quick-menu.html) |
| 24 | 247 | Manual Controls start with every control on Auto (added 2026-12-08) | none (no new screen) |
| 25 | 250 | Backgrounds over the live picture (added 2026-12-08) | [overlay-backgrounds.html](release-1.1-final/overlay-backgrounds.html) |
| 26 | 249 | One command to build and view the site (added 2026-12-08) | none (a command-line tool) |
| 27 | 234 | Tap targets of 44 points (added 2026-12-08) | [light-meter.html](release-1.1-final/light-meter.html) |
| 14 | | Every draft string of 2026-12-07 | |
| 29 | none | Apple Watch: the result when part of a bracket was saved (a bug found in the build; added 2026-12-08) | none (one row, in the row of section 9) |
| 30 | none | Compare: which side is saved, under the controls (a bug found in the build; added 2026-12-10) | none (built; measured frames in the section) |
| 31 | none | Compare: the divider's track takes the dials' tint (a bug found in the build; added 2026-12-10) | none (one tint) |
| 32 | 207 | Zebras and false color: the Help topic, search keywords and store line (added 2026-12-10) | none (words only) |
| 28 | | The draft strings added on 2026-12-08 (500 to 516) | |
| 33 | 261 | Settings: every switch on its title's first line (a bug; added 2026-12-11) | none (one rule; measured in tests) |
| 34 | 262 | Manual Tools: Exposure Mode's row as tall as its neighbors (a bug; added 2026-12-11) | none |
| 35 | 263 | What Last Photo opens; the viewer's words when the full photo is gone (added 2026-12-11) | none (one Settings row; words) |
| 36 | 264 | Q's panel stays solid (changes section 25; added 2026-12-11) | none |
| 37 | 265 | Timer and Burst remembered, and saved in presets (changes section 8; added 2026-12-11) | none |
| 38 | | The draft strings added on 2026-12-11 (517 to 527) | |

## 1. App icon: the "n" centered in the frame (issue 218)

**Need.** The mark should sit in the middle of its frame at every size it is drawn. Today the "n" is 16 units high of center on the 1024-unit canvas.

**Design.** The geometry of the issue, unchanged: on the 128-unit grid of `icon.html` the "n" and the period move down 2 units (stem `M48 78V42`, arch `M48 59A17 17 0 0 1 82 59V78`, period `cy 74`). On the 1024-unit canvas the "n" spans y 304 to 656 (center 480, the frame's center) and the period's center is y 592. Horizontal positions, stroke widths, colors and the frame do not change.

**Where it is drawn.** `docs/design/icon.html` is the source. From it: `App/NopeApp/AppIcon.icon` and `App/NopeWatch/AppIcon.icon` (`n.svg`, `period.svg`; `icon.json` only if it holds an offset), `site/assets/icon.svg`, `site/assets/apple-touch-icon.png`, `site/assets/favicon.ico`, `docs/design/launch-mark.svg` if it repeats the geometry, and the store's icon at the next store update. They are regenerated from the source geometry by one script, not edited one by one (plan, group IC).

**States to check.** Each rendered size (app, watch, Settings, Spotlight, notification, the site's favicon and touch icon), in the default, dark and tinted appearances. At the smallest sizes a 2-unit move is under a pixel; the check there is that nothing else moved.

**Accessibility.** No change: the icon carries no text and its contrast is unchanged.

**Out of scope.** Any other change to the mark, its colors or the wordmark.

## 2. Lens button: "1×" with "No RAW" (issue 219)

**Need.** Before choosing a lens, a person must be able to read that it cannot save RAW. The two lines must read as one button, in a row that cannot grow past 44 points.

**What exists.** `LensButton` (`LensRow.swift`) stacks "1×" (`NopeFont.lens`, footnote semibold, 13 points) and "No RAW" (`NopeFont.readoutMode`, caption 2 bold, 11 points) with no space between them inside the one-line capsule: 36 points high, 4 points of side padding.

**Design: the two-line lens item.** Only a lens without RAW uses it; other lenses keep the capsule.

- Shape: a rounded rectangle with 10-point continuous corners (new token `NopeRadius.lensItemTwoLine`), so the second line is not in a capsule's curve. Selected: the same white fill and dark text as the capsule. Not selected: no fill of its own, as today.
- Height 36 points, unchanged. Line one at a fixed 15-point line height, line two at 13, 2 points between them (new `NopeSpace.lensLines`), which leaves 3 points above and below.
- Side padding 8 points (`NopeSpace.xs`). Minimum width stays 40.
- **iPhone sideways.** Each button is turned upright, so its width becomes the row's thickness and may not pass 44 points. "No RAW" is about 43 points wide (estimated), so sideways the item is 36 points wide and the string wraps at its space into "No" over "RAW" (one string; the width does the wrapping). The item grows along the row to about 48 points instead. The group stays 44 points thick.
- The pinch label (`LensPinchLabel`) gets the same 2 points between its lines. The rows of the scrolling layout (`LensRows`) already give each line its own row and do not change.
- The wording "No RAW" does not change.

**Accessibility.** VoiceOver is unchanged (the lens's name, the magnification as value, the reason as hint). The Large Content Viewer shows both lines. Contrast is unchanged. At accessibility text sizes the scrolling layout is used, not this item.

**Out of scope.** The lens row's order, the pinch gesture, and any mark for other lens limits.

## 2A. Manual readout row: fixed tile widths (issue 229)

Added 2026-12-07, when the owner put issue 229 in the milestone. Decisions 111 and 112 were answered (a) by the owner the same day (plan, 9.2): compact forms in one row where the widest values do not fit, and widths from the widest values across every rear lens.

**Need.** While framing in changing light with settings on A, the row of readouts must hold still. A tile that moves makes its neighbor's value harder to read and puts a different control under the thumb.

**What exists.** `ReadoutRowLayout` (`ManualControlsView.swift`) gives the six readouts equal widths, and a readout whose current value needs more than its share takes what it needs while the others share the rest. So "ISO 64" becoming "ISO 1,250" widens one tile and narrows five. When the values do not fit, the row gives up side inset (8 to 4 points), then draws a value at 85% or moves "ISO" above its number, then takes two rows of four. Each of those steps also follows the current values. The values' font does not use monospaced digits everywhere.

**Design.**

- **Each tile is measured with its setting's widest value, not its current one.** New `SlotValue.widestText(for:in:)` gives, for each control, the widest text the tile can show on this device: the longest of the formatted ends of the control's range (for example "ISO 12,800", "1/16000" or "30 s", "10,000 K", "−2.0"), the fixed value where the control is fixed ("ƒ1.78"), "n/a" and the dash. The layout reads the width of that text; the tile draws the current value centered in it.
- **Monospaced digits** in every readout value (`NopeFont.readout` with `monospacedDigit()`), so "1/111" and "1/888" are the same width and the widest value can be found from the number of digits.
- **The ranges of every rear lens of the device are used, not only the lens in use** (decision 112), so changing lens does not move the row either. The front camera, which has its own layout state, uses its own.
- **The arrangement is chosen once.** The layout's existing steps stay, in the same order, but they are decided from the widest values: equal widths when every widest value fits its share; otherwise the wider tiles take their widest width and the rest share equally; then the smaller inset; then the compact forms; then two rows. Whatever step is reached is kept for every value (decision 111). The row's total width and its 4-point gaps do not change.
- **When widths are worked out again:** the text size changes, the row's available width changes (rotation, an iPad window), or the device's capabilities are published. Never when a value changes, when a setting moves between A and manual, or when a dial opens.
- **The A badge and the selected tile** do not change a tile's width: the badge is inside the measured tile, and the open tile changes only its fill.
- **Accessibility text sizes** keep the existing list (`testManualReadoutListAtTheLargestTextSize`): one full-width row per control, where widths already do not depend on values.
- More stays 44 points wide. The meter scale under the row is unchanged.

**States.** Every setting on A in changing light; one or more set by hand; a control that is fixed or not available on a lens; Astro (which sets a high ISO); iPhone upright and sideways; iPad; Night Mode; a 375-point-wide iPhone, where the compact forms are most likely.

**Accessibility.** VoiceOver, the adjustable action, Voice Control names and the Large Content Viewer are unchanged. Values are never truncated: the widest value is the measure, so every real value fits. Contrast is unchanged. The audits for clipped text and contrast run in each state above.

**Out of scope.** The order of the tiles, their values' formats, the dials, and the drive strip.

## 2B. Manual row: Pro Tools in one tap; All Auto inside Pro Tools (issue 230)

Added 2026-12-07, when the owner put issue 230 in the milestone. Decisions 113 to 116 were answered (a) by the owner the same day (plan, 9.3): the name "Set All Controls to Auto", first in Pro Tools in its own group, the sliders symbol named "Pro Tools", and Pro Tools closes after the tap.

**Need.** Pro Tools is opened often and should take one tap. Putting every control back on Auto is used less often, must not be hit by accident, and must say exactly what it does.

**What exists.** The row's last tile (`ManualOptionsMenu`, the ellipsis, named "More Manual Controls") opens a menu: All Auto, Pro Tools. All Auto returns every manual control to Auto, turns off both locks and sets Metering back to its default; Manual Controls stay on. It is disabled when every control is already automatic; it gives the `allAuto` haptic and the announcement "All controls on Auto". Each readout has a VoiceOver action "All Auto".

**Design.**

- **The last tile opens Pro Tools directly.** No menu. Same size (44 points wide, the readout's height) and place, so section 2A's widths do not change.
  - **Symbol** (decision 115): the sliders symbol (`slider.horizontal.3`), which the menu's Pro Tools item had. An ellipsis promises a menu of more things; the tile now opens one thing and shows it.
  - **Name**: "Pro Tools" (the existing string) for VoiceOver, Voice Control and the Large Content Viewer; hint "Opens Pro Tools." (string 494). Voice Control also accepts "More", the old short name, as an input label for this release.
  - The test identifier becomes `manualRowProTools`; UI tests find the tile by it, not by its name.
- **The control in Pro Tools.**
  - **Name** (decision 113): "Set All Controls to Auto" (string 492).
  - **Place** (decision 114): the first group of the sheet, alone, above Exposure Mode. It stays two taps from the camera, as today, with no scrolling at any text size.
  - **Footer**: "Every manual control goes back to Auto, both locks turn off and Metering goes back to its default. Manual Controls stay on." (string 493). It states everything the action does today; nothing about the action changes.
  - **Form**: a plain button row in the tint color, as Done is; not destructive, because nothing is lost that one dial turn does not bring back.
  - **Disabled** when every control is already automatic, at the disabled contrast, with the footer "Every manual control is on Auto." (string 495) in place of 493.
  - **After a tap** (decision 116): the controls are set, the sheet closes so that the readouts are in view, and the haptic and the announcement "All controls on Auto" are given as today. An open dial closes, as today.
- **The VoiceOver action on each readout** stays, so that no one has to leave the row: it is renamed to the control's name, "Set All Controls to Auto", and is offered only when it would do something, as today. The other actions ("Switch to Auto", "Switch to Manual") are unchanged.
- **The Lock Screen camera and iPad** use the same row and sheet. Where the row's readouts are not shown but the last tile is (`CameraLayout.swift` describes such a column), the tile behaves the same; group RT confirms that case in code.

**Help, the guide and search.**

- `manual/en-US/manual-controls.md`: the readouts list ends with **Pro Tools**, not with a menu; "to put every control back on Auto" becomes: open Pro Tools, then **Set All Controls to Auto**. Its index keeps "All Auto" as a "see" entry pointing to the new name, so a search for the old name still finds it.
- `manual/en-US/pro-tools.md`: a first entry for the control, with what it resets; the sentence about locks and Metering names the control by its new name.
- `manual/en-US/voiceover.md`: the action's new name.
- The names are `{ui:...}` tokens, so they follow the catalog. The pictures of the Manual row and of Pro Tools are retaken.
- The guide (How to Use nope.) does not name All Auto today; its Manual page's picture of the row is retaken.
- Settings search has no entry for All Auto or Pro Tools today, because neither is in Settings; none is added. Help's search finds "All Auto" and "reset" through the index entries above.
- `docs/design/SETTING-SCOPE.md`, `navigation.md`, `level-haptic.md` and `tokens.md` name All Auto; each gets the new name and path.

**States.** Controls all on Auto (row disabled); one or more set by hand; a lock on; a dial open when the tile is tapped (it closes, and Pro Tools opens); a series running (the readouts and the tile are hidden, as today); Astro; iPhone upright and sideways; iPad; the largest text size (the scrolling layout's list gets a full-width "Pro Tools" row in the tile's place); Night Mode.

**Accessibility.** One tap fewer for everyone, and one swipe fewer for VoiceOver. The tile keeps a 44-point target. The disabled row meets 3:1. The sheet's reading order: title, Set All Controls to Auto, its footer, then the rest as today. Voice Control: "Tap Pro Tools", then "Tap Set All Controls to Auto".

**Out of scope.** What the action resets; the rest of Pro Tools; any change to Q.

## 2C. Clean view: the eye button, filled (issue 231)

Added 2026-12-07, when the owner put issue 231 in the milestone. Decisions 117 and 118 were answered (a) by the owner the same day (plan, 9.4): a full light disc with a black eye, and in Night Mode a filled red disc with a black eye.

**Need.** In clean view the eye button is the only way back to the controls that is on screen. It must read as a button at a glance, on the dark row under the picture.

**What exists.** `ShowControlsButton` (`CameraReadyView.swift`) uses `NopeIconButtonStyle` with the quiet prominence, made for 1.1.0 (issue 120): no fill, a 1.5-point ring and the eye in `NopeColor.quietControl` (a 46% gray, 4.62:1 on black); red in Night Mode; brighter with Increase Contrast. This issue reverses that choice.

**Design.**

- **Filled.** The disc is filled with the label color and the eye is drawn in the background color: white with a black eye in Standard, a dark disc with a light eye on a theme with a light background. This is the look a filled (selected) icon button already has, so no new color is added.
- **A new prominence, `filled`,** takes the place of `quiet` in `NopeControlProminence`. It uses the selected button's fill and symbol colors without the selected trait: the button is not a switch that is on. `quiet`, `NopeColor.quietControl` and `NopeSize.quietOutline` have no other use and are removed with their gallery samples and tests.
- **Size, place and target do not change:** 52 points (`NopeSize.thumbnail`) at Last Photo's place, upright when the iPhone is sideways, in the column on iPad. The eye stays `eye` at the title 3 size.
- **Night Mode** (decision 118): the disc in the red Night Mode gives filled buttons, the eye black. Nothing white is drawn.
- **Pressed, focused, Increase Contrast, Reduce Transparency:** as the filled icon button already behaves. No ring is added in any of them; the fill is the strongest contrast available.
- **Disabled** does not occur: the button is shown only when it can act.
- The swipe and the tap that also bring the controls back, and the button's hiding during the first-run guide card, do not change.

**Accessibility.** The name stays "Show Controls" for VoiceOver and Voice Control, a button, not selected. Disc against row and eye against disc are far above 3:1 in every provided theme (calculated: 21:1 in Standard, about 5:1 in Night Mode) and are measured in `CleanViewContrastUITests` and `AppearanceMeasuredUITests`. Custom themes take the person's two colors, as every filled button does.

**Pictures.** Everything that shows clean view is retaken: the guide's page on hiding the controls, the Help topic on clean view, `docs/design/screens/` for clean view, and any store screenshot that shows it. The 1.1.0 figures of the quiet button (`release-1.1/eye-button.svg`, `clean-view.html`) are marked superseded by this section when the 1.1.0 documents are next edited.

**Out of scope.** The eye symbol, the button's place, what clean view hides, and any other quiet control (there is none).

## 3. Notices and error messages (issue 221)

**Need.** A person should see at a glance what happened, what it means for the next photo, and what to do first. The app's notices should look like one family without forcing one shape on cases with different needs (the maintainer's comment of 2026-12-06).

### 3.1 The inventory

Every notice and error the app shows today, grouped by the need it answers. "Blocks" means no photo can be taken until it clears.

| Need | Cases today | Blocks | Must act | Stays | Where |
| --- | --- | --- | --- | --- | --- |
| A. A condition that lasts and may matter for coming photos | The five warning chips: Not Signed, Storage Low or Full, Battery Low, Light Unavailable, Location On (`WarningChip`); the "Processed" marker on the format chip; "Highlights clipped", "Shadows clipped" | No (Storage Full says the next photo will not fit) | No | While the condition lasts | Camera, top of the picture |
| B. Something happened to a photo and the person should know | Ten "not saved" and "not taken" messages, "N of M photos were not saved", "Bracket stopped" (`FailureBanner`); "Photos couldn't be opened." (`CameraPhotosNotOpenedBanner`); the viewer's "Photo Not Saved" chip | No | Sometimes (Try Again, Open Settings) | Until dismissed or the next photo saves | Camera, over the picture; viewer |
| C. Advice for this moment | Steady hint, Compare hint, Close-Up suggestion, the viewer's zoom hint, the Siri or Shortcuts line (`AssistantNoticeHint`), the assistant card | No | No (Close-Up and the assistant card offer one action) | Until the moment passes, or dismissed | Camera and viewer, over the picture |
| D. The camera cannot take a photo | Seven session messages (in use elsewhere, too hot, paused, could not start…), Camera Access Is Off, No Camera Available, Nothing to Compare | Yes | Sometimes | Until the condition clears | In the picture's place, or the whole screen |
| E. A lasting problem with a setting, needing an action | The Lock Screen camera has not received the settings (four sentences) | No | Yes (Try Again) | Until it clears | Settings |
| F. A limit or a result that belongs to one control | Interval and Astro storage estimates, the bracket frame limit, "not used now" notes, "Unlock to change.", "At least one format is required.", location access notes, the preset result and name problems, the share failure, the "no longer holds this photo's file" line, the Light Meter's out-of-range line, "Mail didn't open." | No | No | With its control | Settings, sheets, viewer |
| G. What the remote camera is doing | The watch's status line (8 plain, 6 warning), the last result | n/a | Sometimes, on the phone | While true | Watch |
| H. A question before something that cannot be undone | Delete a preset; share files that include their location | n/a | Yes | Until answered | System dialog |

### 3.2 The shared parts

New file `Sources/NopeUI/Notices.swift`. Every form below is built only from these.

- **Severity** (`NoticeSeverity`): three, each with one symbol and one color token. Three shapes, so severity never rests on color.
  - *Information*: `info.circle`, the label color. Nothing went wrong.
  - *Warning*: `exclamationmark.triangle.fill`, `NopeColor.warning`. Something may go wrong, or a limit applies. This is today's mark.
  - *Failure*: `exclamationmark.octagon.fill`, `NopeColor.destructive`. Something did not happen or was not kept. New (decision 92 (a), decided).
  - The mark is drawn by the existing `WarningMark` rules, extended to the three: in the Standard theme the symbol in its color; in other themes the dark symbol on a small filled square of the mark color; in Night Mode red, where the three shapes still differ.
- **Text**: a *title* that says what happened (`NopeFont.status`, subheadline semibold, title case, no period) and an optional *sentence* that says what it means or what to do (subheadline; footnote inside a Settings row). A form that has room for only one line uses the sentence alone.
- **Actions** (`NoticeActions`): at most two. The *primary* action first, a compact capsule (`NopeCapsuleStyle(isCompact: true)`, 36 points in a 44-point target). *Learn More* second: `LearnMoreLink`, underlined, in the sentence's size. Side by side with 12 points between them; one per line when they do not fit. *Dismiss*, where the case allows it, is the round close button at the top trailing corner, never in the action row.
- **Spacing**: 16 points of padding (`NopeSpace.m`); 8 between mark and text; 4 between title and sentence; 12 between text and actions. Text and actions share one leading edge, after the mark.
- **Reading order** for VoiceOver: the severity word ("Warning" or "Not done"; nothing for information), title, sentence, primary action, Learn More, Dismiss. A new notice is announced once, at low priority, except a failure, which takes focus as `FailureBanner` does today.
- **Haptics** are unchanged: `NopeHaptic.notSaved` for a failure; none for the others.

### 3.3 The forms

| Form | For need | Built as | Changes from today |
| --- | --- | --- | --- |
| 1. Status chip | A | `NoticeChip` (today's `WarningChip`) | Place and size unchanged. Its pop-over uses the shared title, sentence and Learn More. |
| 2. Camera banner | B | `NoticeBanner` | Mark, title and sentence in one text column; Dismiss top trailing; actions in one row under the text. Failure severity for a photo that was not saved or not taken; warning for "Photos couldn't be opened." Solid backing, large radius, outline in the severity color, as today. |
| 3. Hint | C | `NoticeHint` (today's `HintLabel`) | Unchanged: one line on the backing with the hint's own symbol, no severity mark, no title. A hint with an action puts the shared action row under its sentence; Dismiss is the shared close button. |
| 4. Blocking state | D | `StatusMessageView`, `SessionStatusView` | Layout unchanged. Symbols come from the shared set where they are severity marks; the primary button stays the large prominent one, because here it is the screen's one action. |
| 5. Notice card | E | `NoticeCard` | The first group of the Settings list, with the grouped row's fill, radius and inset and the standard gap to the next group; no outline. It scrolls with the list (decision 101 (a), decided). Title, sentence, then Try Again and Learn More in one row. |
| 6. Note line | F | `NoticeLine` | Footnote text at the row's or sheet's text width, with a severity mark only when something is limited or failed. On a picture or a dark screen the same line sits on the backing, at most 480 points wide. |
| Watch status | G | `StatusLineView` (watch) | Unchanged in form. It uses the same three symbols and color tokens. |
| System dialog | H | `confirmationDialog` | Unchanged. |

The viewer's "Photo Not Saved" chip becomes a camera banner without actions (it is need B, not A). "Highlights clipped" and "Shadows clipped" stay lines of the live aids panel, with the warning mark.

### 3.4 Wording that changes

The banner now has a title, so sentences that began with one are split. The facts stated do not change. All are Honesty strings and go to the Honesty review (strings 400 to 415).

| Today | Title | Sentence |
| --- | --- | --- |
| No photo was taken: the camera is paused. | No Photo Taken | The camera is paused. |
| The photo wasn't taken. Try again. | No Photo Taken | Try again. |
| No photo was taken: the camera sent a blank picture. | No Photo Taken | The camera sent a blank picture. |
| Not saved: the photo couldn't be developed. Try again. | Photo Not Saved | It couldn't be developed. Try again. |
| Not saved: Photivra Nope Camera couldn't confirm that the photo holds only the details you chose. | Photo Not Saved | Photivra Nope Camera couldn't confirm that the photo holds only the details you chose. |
| Not saved: nope. isn't allowed to add photos. You can allow it in the Settings app. | Photo Not Saved | Photivra Nope Camera isn't allowed to add photos. You can allow it in the Settings app. |
| Not saved: the photo library couldn't add the photo. Try again. | Photo Not Saved | The photo library couldn't add it. Try again. |
| No photos were taken: the camera wasn't ready for the bracket. Try again. | No Photos Taken | The camera wasn't ready for the bracket. Try again. |
| Not saved: this version of the app can't save photos. | Photo Not Saved | This version of the app can't save photos. |
| 2 of 3 photos were not saved: (reason) | 2 of 3 Photos Not Saved | (the reason, as a sentence) |
| Photos couldn't be opened. | Photos Couldn't Be Opened | (none) |
| The Lock Screen camera hasn't received this change. It is still using your earlier settings. | Lock Screen Camera Not Updated | It hasn't received this change and is still using your earlier settings. |
| The Lock Screen camera hasn't received your settings. It is using its first-launch settings. | Lock Screen Camera Not Updated | It hasn't received your settings and is using its first-launch settings. |
| The Lock Screen camera can't receive these settings: together they are too large for iOS to pass on. It is still using your earlier settings. | Lock Screen Camera Not Updated | These settings are too large for iOS to pass on. It is still using your earlier settings. |
| (the same, first-launch) | Lock Screen Camera Not Updated | These settings are too large for iOS to pass on. It is using its first-launch settings. |

Every other notice keeps its words.

### 3.5 States and sizes

- Banner: full width of the picture less 16 points each side; height by content, with no height limit on the camera. At accessibility text sizes the camera always uses the scrolling layout, where the banner sits above the picture, not over it, takes the height it needs with its actions one per line, and scrolls with the page. A height limit with the words scrolling inside it (maxHeight) is only for a place with a fixed limit, the Debug gallery.
- Card: full row width; never taller than half the page before its sentence scrolls (today's rule, kept). In landscape at the largest text size the card may take up to the whole window height: its stacked actions and one touch target of words are taller than half the page, and it scrolls with the list.
- Try Again while it runs: the label is "Trying…" and the button is disabled, in place, with no change of width.
- Light and dark, the themes, Night Mode, Increase Contrast (the outline and the mark's square go to the label color), right-to-left (the mark leads, Dismiss trails).

### 3.6 Accessibility

- Contrast of each mark and of the banner's outline against its backing is measured in `AppearanceMeasuredUITests` for the Standard theme, each provided theme and Night Mode: 3:1 for marks, 4.5:1 for text.
- The failure color on the solid backing is calculated at about 7:1; it is measured when built.
- Nothing disappears on a timer except a hint whose moment has passed, and a hint is announced before it goes (today's rule).
- Voice Control names match the visible words: "Try Again", "Learn More", "Dismiss".

### 3.7 The spec

`docs/design/NOTICES.md` is written by the group that builds the parts (plan, group NF): the inventory above kept current, the forms, the tokens, and the rule for choosing a form for a new notice: find the need in the inventory's first column; if none fits, the need is described and a form proposed before anything is built.

**Out of scope.** New notices; the wording of any notice not listed in 3.4; the Live Activity's layout.

## 4. Settings: one structure for every choice row (issue 220)

**Need.** A person reading down a Settings page should find each row's current value in the same place and know from the mark what a tap does.

**Design.** The row spec of the issue's section 4, taken as written, with these additions.

- **Components.** `SettingsValueRow` stays the one layout. `SettingsChoiceRow` (today's `SettingsMenuRow`, extended) opens a menu or pushes a page and is used by every row in the issue's table: Dim After, Pinch, HEIF Compression, HEIF Bit Depth, JPEG Compression, Color Space, Copy Size, Paired with RAW, Photo Size (one per lens), and Interval's Start Delay. `SettingsChoiceGroup` is the one helper for a list of choices with a checkmark; it always hides the picker's label.
- **Menu or page.** A menu for up to five short choices that need no explanation of their own; a page with a choice group otherwise. Paired with RAW, Photo Size and Start Delay stay pages. In Night Mode a row whose menu would open as a bright system menu keeps a page for that reason; the spec lists them.
- **The row stays drawn while its menu is open.** The row is drawn as an ordinary view, and a clear `Menu` covers it as the target, so the system has no label to move. The menu must open within the row's trailing half. This is tried first as a half-day spike (plan, step S1); if the system cannot place the menu there, the fallback is a system button with a menu (`UIButton`, `showsMenuAsPrimaryAction`) under the same row.
- **One mark** (`SettingsRowMark`): How to Use nope., the Accessibility page's Shutter Sound row and About's page rows use it, so every forward mark is footnote semibold, tertiary, on the title's first line.
- **A one-word title wider than its line** ("Accessibility" at the largest size on a narrow iPhone): the title takes the row's full width and the mark moves to the trailing edge of the row's last line. Tightening is allowed before that. A word is hyphenated only when it is wider than the whole row, which is recorded as an exception with its size and device.
- **Details in Each Photo** at the default size: the summary "All Optional Removed" becomes "Required Only" (string 420), so that title and value fit on one line of a 402-point screen. The other summaries are unchanged. (Honesty review: it must not say more than the longer text.)
- **The guide's Next button**: each layout candidate keeps Next on one line (`fixedSize` on the label), so the stacked layouts are used when it does not fit.
- **iPhone, landscape, accessibility sizes**: the search field scrolls away with the list (`.navigationBarDrawer(displayMode: .automatic)`) when the height is compact.
- **iPad, accessibility sizes**: the Settings panel uses the page sizing, the window's size less 64 points on each side, in place of the fixed 470 × 700 points.
- **Tokens**: `NopeSpace.rowTitleToValue` (16), `NopeSpace.rowLines` (4) and the mark's style, so rows do not repeat literals.
- The "Text clipped" audit exception of issue 141 (Dim After and Live Activity rows) is checked again and removed.

**States.** At rest; menu open; stacked; disabled (the value and mark at the disabled contrast of issue 142); with one or two notes; right-to-left; Night Mode; iPhone at 375 points wide, which the issue's audit did not cover and the tests add.

**Accessibility.** One VoiceOver element per row: title, value, then the notes; the trait is a button with the hint "Opens the choices." for a menu (string 421) and none extra for a page. The UI tests of the issue's section 5 are taken as written (plan, group SR).

**Out of scope.** The order of settings, their wording other than string 420, and any new setting.

## 5. About without the How to Use nope. row (issue 228)

**Design.** The row is removed from About. About's first group is Version, Built from Commit and the copyright line. `SettingsID.aboutHowToUse` is removed; searching "How to Use" lands on the Settings › More row, which is the only search entry (it already was: the About row was excluded from search). The manual's About topic drops the row's name.

**Accessibility.** The audit coverage table loses one row; nothing else changes.

## 5A. Shutter Sound: the On text names Silent Mode (issue 232)

Added 2026-12-07, when the owner put issue 232 in the milestone. The wording is the owner's; there is no decision to make.

**Need.** A person who turns Shutter Sound on and hears nothing should learn why from the setting itself. With the switch on, iOS does not play its shutter sound while the device is in Silent Mode (observed on an iPhone 16 Pro Max with the 1.1.0 test build; the issue). The text under the switch says the sound plays for each photo and does not mention this.

**What exists.** `ShutterSoundSettingRow.swift` shows "On: iOS plays its shutter sound for each photo." under the switch while it is on (1.1.0, string 3b, in `Honesty.xcstrings`). The manual's topic `shutter-sound.md` quotes it.

**Design.**

- **The On text** becomes string 496: "On: iOS plays its shutter sound for each photo, except when your iPhone is in Silent Mode." On iPad it says "your iPad", as a device variant of the same catalog entry, which is how the app's other strings name the device. "Silent Mode" is capitalized as iOS writes it.
- **Nothing else on the row changes:** the Off text, the switch, the row's place and the Accessibility page's row and value.
- **Where iOS always plays the sound,** there is no row (section 5B), so the On text is never shown there. Silent Mode does not mute the sound on those devices.
- **The Honesty entry** The Shutter Sound is reworded with issue 233 (section 5B, string 497) and names Silent Mode there.
- **The manual's topic:** the On choice quotes string 496; "Good to know" gains "With Shutter Sound on, Silent Mode still mutes the sound, except where iOS always plays it."; "silent mode" joins the keywords, and the index gains "Silent Mode, and the shutter sound".

**States.** Switch on (the new text); switch off (unchanged). The text is longer by about half a line; it wraps under the switch at every text size, as the Off text does.

**Accessibility.** VoiceOver reads the new sentence as the switch's explanation, as it reads the old one. No layout, target or contrast changes.

**Out of scope.** Detecting Silent Mode, showing its state in the app, and any sound of the app's own.

## 5B. Shutter Sound: on by default for new installs (issue 233)

**Changed 2026-12-08 by decision 143 (a), which replaces decision 120. Where this section differs from this note, the note holds.** 1.1.0 was never released, so no one has a version in which Shutter Sound was off by default. Shutter Sound is therefore **on for everyone on the first launch of 1.1.0**, a new install or an update from 1.0, and a stored choice is kept. In 1.0 iOS played the sound, so nothing a person hears changes with the update.

- **Updates:** on, unless the person has stored a choice. Nothing tells an update from a new install, and nothing is settled or written at launch: a missing value reads as on.
- **States:** a fresh install (on); an update from 1.0 (on); a store with off stored (off) or on stored (on); after Factory Defaults (on); where iOS always plays the sound (no row).
- **The manual's topic** says "It is on unless you turn it off.", with no sentence about updates. What's New says the same.
- **Test builds of 1.1.0** that never stored a choice go from off to on.
- "Need", below, spoke of a person who "already uses the app, and has it silent": no released version could be set silent, so that case is only a stored Off, which is kept.

Added 2026-12-07, when the owner put issue 233 in the milestone (decided the same day). Decisions 119 and 120 were answered (a) by the owner the same day (plan, 9.5).

**Need.** A person who installs a camera app expects it to sound as the built-in Camera app does: the shutter sound plays, and Silent Mode mutes it. A person who already uses the app, and has it silent, must not find it making a sound after an update.

**What exists.** In 1.1.0 Shutter Sound is off for everyone (issue 128, decided 2026-11-21): a missing value reads as off, Factory Defaults sets off, and presets do not hold the setting.

**Design.**

- **New installs:** Shutter Sound is on. The switch, its place in Settings › Camera and its two explanations stay; the On text is string 496.
- **Updates:** the switch stays as it was, Off included, also for a person who never touched it. An update never turns the sound on. Updating from 1.0 directly follows the same rule and gives off (decision 120).
- **Factory Defaults** turns Shutter Sound on, and its Undo puts back what it was.
- **Presets** do not hold Shutter Sound, and applying one leaves it as it is, as in 1.1.0. No saved preset changes.
- **Where iOS always plays the sound, the row is hidden** (the owner's addition to the issue, 2026-12-07). Settings › Camera has no Shutter Sound row, the Accessibility page has none, and Settings search does not list it: a row that cannot be changed is not a setting. This replaces 1.1.0's "Shutter Sound: Always On" row and its sentence. The Camera group keeps its other rows, so no empty group or gap is left.
- **The Honesty entry there** is string 498: "The shutter sound belongs to iOS. On this iPhone, iOS always plays it for each photo, so Photivra Nope Camera has no Shutter Sound setting here." ("this iPad" on iPad.) It names no country or region. Search by "sound", "silent" or "mute" still finds the entry.
- **Help there:** the topic's section on where iOS always plays the sound says that Settings has no Shutter Sound row on such a device and why. A Help link to the setting opens Settings › Camera.
- **The Lock Screen camera** follows the same value, also when it opens before the app does.
- **The Honesty entry** The Shutter Sound becomes string 497: "The shutter sound belongs to iOS. While Shutter Sound is on, iOS plays it for each photo unless Silent Mode is on. While it is off, Photivra Nope Camera asks for silence. In some countries and regions iOS always plays it."
- **The manual's topic:** "It is on when you install the app. If you updated from an earlier version, it stays as it was, Off included." Factory Defaults "turns it on". The Presets topic's line says the same.
- **No notice, card or prompt** tells a person about the default. What's New states it.

**States.** Fresh install (on); update with off, with on, and with nothing chosen (off); after Factory Defaults (on); where iOS always plays the sound (no row; the Honesty entry with string 498).

**Accessibility.** No information depends on hearing the sound: each photo is still confirmed on screen, by a haptic and by VoiceOver. The Accessibility page's Shutter Sound row shows the value as before, and is absent where iOS always plays the sound, so VoiceOver meets no row that does nothing. The "Hearing" rule of AGENTS.md is written for the off default; its new text is decision 119 (a), applied when group SS is built.

**What this supersedes in the 1.1.0 documents** (on branch `plan-1.1.0`; they stay true for 1.1.0 and are marked when next edited): `release-1.1.md`, section 2 ("the setting is off by default"; the Lock Screen camera "with no snapshot: off, the default"; "Factory Defaults sets it to off"; the Always On row of 2.2 and the Accessibility row's Always On value of 2.4), and `docs/plans/1.1.0.md`, 3.3 and decision 82, for 1.2.0 and later.

**Out of scope.** A sound of the app's own, a volume control, detecting Silent Mode, and storing Shutter Sound in presets.

## 6. Last Photo viewer (issues 222, 217)

**Need.** Look at the photo as large as the screen allows; read what was saved (formats, signing, lens, time) in one place; do one of three things (see every detail, share, open in Photos); and get back to the camera with the thumb, from the spot that opened the viewer.

**What exists.** Three arrangements (`CameraLayout.arrangement`): stacked (iPhone upright), column (iPad, and iPhone sideways) and scrolling (accessibility text sizes). Stacked draws text pills that wrap; column draws round buttons; facts are in three places; a note is drawn in the 104-point column on iPad.

### 6.1 Three parts

The same three parts in every arrangement, from the same components.

1. **The photo area**: everything the other two parts do not use. The photo is fitted inside it. Notes about the photo are drawn here, never among the actions.
2. **The facts block** (`ViewerFacts`): line one, the formats and the signing status ("RAW + HEIF · Signed"), in `NopeFont.status`; line two, position, lens and time ("3 of 5 · 1× · 11:10 PM"), in `NopeFont.pill`, secondary, monospaced digits. The signing status keeps its mark (the seal for Signed, the warning mark when signing failed, none when signing is off) and "Processed" keeps its warning mark. **The block is the Photo Details button**: it ends in "Details" with the forward mark (string 430), and opens "What's in This Photo". There is no separate Photo Details button.
3. **The actions** (`ViewerActions`): Share…, Open in Photos, and Close. Share… and Open in Photos are one component (`ViewerActionButton`): a 44-point round button with its name under it in `NopeFont.tileName`, two lines allowed. Order is fixed: Share…, Open in Photos. Close is the 52-point round close button at the place Last Photo has on the camera (decision 93 (a), decided).

### 6.2 The arrangements

- **Row** (iPhone upright; a window that is compact in width and taller than wide): photo area; under it the facts block as one full-width row, at least 44 points high, 16 points of side padding; under that the action bar in the shutter row's place, at least 88 points high: Close leading, then Share… and Open in Photos trailing in cells of equal width (96 points at the default size; the cells widen with the text). The status row above the photo is gone, so the photo gains at least 44 points of height.
- **Column** (iPad in either orientation and in any window that is regular in both size classes or wider than tall; iPhone sideways): photo area leading; the column trailing, at the camera column's width. In the column, top to bottom as one group: the facts block with one fact per line, the two actions, then Close at Last Photo's height, 20 points apart. Nothing is placed above the group. If the column is too short, the facts and actions scroll and Close stays.
- **Scrolling** (accessibility text sizes): the photo, then the facts as a Photo Details row (the Settings value row of section 4: title, forward mark, the facts as its detail lines), then one full-width button for Share… and one for Open in Photos, then Close. As today, with the facts row replacing the separate lines and button.
- **When a fourth action is ever added**, or when two cells cannot show both names in two lines each, the last action moves into a More menu at the end of the bar. With today's two actions this does not happen at any size below the accessibility sizes (estimated; the UI tests check it at the largest of them and with double-length text).

### 6.3 States

| State | Photo area | Facts | Actions |
| --- | --- | --- | --- |
| Photo with a preview | The photo; pinch, double tap and pan as today | Both lines | All enabled |
| Zoomed past the preview | The hint "A screen-size preview, not the full photo." (notices, form 3) on the photo's lower edge | Same | Same |
| Preview Not Kept (changed by section 35.4: "Saved in Photos" and one sentence), No Preview, the Lock Screen version | One centered group, at most 480 points wide: thumbnail or symbol, title, sentence, then any note line | Same | Share… dimmed in place when the file is no longer held; its reason is the note line and the button's hint |
| File no longer held, preview kept | The note line (notices, form 6) on the backing at the photo's lower edge, at most 480 points wide | Same | Share… dimmed |
| "Photos couldn't be opened." | A banner without actions at the photo's top edge (notices, form 2) | Same | Same |
| Photo Not Saved | The same banner form; a tap closes the viewer, as today | Hidden | Close only |
| A new photo was taken | "New Photo →" on the photo's lower edge, as today | Same | Same |
| Bracket frame | The bracket chip at the photo's top leading corner, as today | Same | Same |
| Controls hidden (single tap) | The photo alone | Hidden | Hidden; Close returns with a tap |
| Photo Details open on iPad | As today: the viewer's facts and actions are hidden behind the sheet | | |

Gestures, paging, the swipe down to close, the privacy cover, keyboard keys and Night Mode are unchanged.

### 6.4 Accessibility

- VoiceOver order: the photo ("Photo 3 of 5"; its value keeps the save message and any no-preview or zoom sentence), the facts ("Photo Details", value "RAW + HEIF, Signed, 1×, 11:10 PM", hint "Shows what's in this photo."), Share…, Open in Photos, Close. The formats, lens and time move from the photo's value to the facts, so they are read once.
- Every name is shown in full at every size; no pill row wraps unevenly. Targets are 44 points or more with 8 points between them.
- The facts block on a photo-free background needs no backing; in the column over a bright window edge it sits on the screen's own black, never on the photo.
- The round buttons keep their outline in Night Mode and with Increase Contrast.
- UI tests of the issue are taken as written, with the audit for clipped text, contrast and hit regions in each arrangement (plan, group VW).

**Out of scope.** The contents of Photo Details, the share flow, Compare, and any new action.

## 7. Running cards for shooting modes (issue 224)

**Need.** While a series runs a person glances for three things: how far along it is, what happens next and when, and how to stop it. Stopping must be easy to hit and hard to mistake.

**What each mode must show** is in the table of [mode-cards.html](release-1.1-final/mode-cards.html), built from today's strings. The need differs by mode in two ways only: whether a total is known (a bar) and whether stopping loses nothing (Cancel) or ends a series (Stop). Focus bracket keeps its focus track in the bar's place, because it shows position as well as progress.

**Design: one anatomy** (`ModeCard`, `DriveControls.swift`).

- **Padding** 16 points on every side (`NopeSpace.m`); corner radius and backing unchanged (`NopeRadius.large`, `ModeCardBackground`).
- **Text column**: status (`NopeFont.status`, monospaced digits), 2 points, detail (`NopeFont.pill`, secondary). Lines wrap; nothing is truncated.
- **Stop**: one place, trailing, centered on the text column; one style in every mode: 44 points high, at least 88 wide, the stop fill with the dark mark ink (`NopeControlAppearance.stopFilled`, which exists), the `stop.fill` symbol and the word "Stop" (string 440). VoiceOver and Voice Control keep each mode's own name ("Stop Burst", "Stop Frames", "Stop Bracket", "Stop Interval"), with "Stop" as an input label (decision 96 (a), decided).
- **Cancel** (a countdown that has taken no photo): the same place and size, the neutral capsule, the word "Cancel" (existing strings).
- **Progress**: a 4-point bar (new `NopeSize.modeCardBar`), the width of the card's content, 12 points under the text, drawn only where a total is known. Hidden from VoiceOver, as today; the status line says the same thing.
- **Width and place**: the card has the mode switch's leading and trailing edges in every arrangement (the picture's width less 8 points each side on iPhone; at most 480 points on iPad). 12 points (`NopeSpace.s`) separate card and switch.
- **While a series runs, where the switch is over the picture** (iPad and the column arrangement), the switch is set aside: it cannot change the mode then, and the running card takes its place, 8 points above the picture's lower edge. It returns when the series ends, with a crossfade (none with Reduce Motion). Under the picture on iPhone the switch stays in its row, dimmed, as today.
- **The shutter's reach**: the card never enters the shutter row or the column; in the column arrangement it stays inside the picture's width.
- **Accessibility text sizes**: the text takes the card's full width, the bar is under it, and Stop is a full-width button under the bar (64 points high, the scrolling layout's row button).

**The Live Activity and the watch** use the same status sentences in the same order (status, then detail, then signing). Their wording already matches the cards'; only the app's name in them changes (section 10).

**Accessibility.**

- VoiceOver order: status, detail, Stop. The card is a container; the status element has the "updates frequently" trait and is not announced on a timer. Announcements stay at today's rate: the start, a countdown's seconds, a focus bracket's frames at low priority, "Each photo takes longer than the interval" once, and the end sentence.
- Stop's dark text on the stop fill is calculated at about 8:1; the fill against the backing at over 3:1. Both are measured when built, in every theme and Night Mode (in Night Mode Stop is the filled red control with the stop square; shape, not color, marks it).
- UI tests as the issue lists them, with a check in each mode that Stop stops the series (plan, group MC).

**Out of scope.** What the modes do, their end sentences, the Live Activity's layout.

## 8. Timer and Burst options on the card (issue 225)

**Need.** One way to see and change what the shutter will do, for every mode.

**The convention.** Selecting a mode shows its card. The card says what the shutter will do; a tap on it, or a second tap on the mode's word, opens the mode's options; the running card replaces it while the mode runs. Single has no card: it has nothing to say or set.

**Timer.**

- Idle card (`SettingsCard`): "Photo after 3 seconds" (string 441) over "Press the shutter to start." (442), with the forward mark. VoiceOver: "Timer Settings" (443), value "Photo after 3 seconds".
- It opens the **Self-Timer** sheet (444): one choice group headed "Delay" (445) with "3 seconds" and "10 seconds" (existing), and the footer "The delay goes back to 3 seconds when the app is opened again." (446), which states today's behavior. Half height on iPhone, a form sheet on iPad, full height at accessibility text sizes. Choosing a delay does not close the sheet; Done does.
- Values and defaults are unchanged: 3 seconds, for the session.
- The mode word still reads "Timer, 3 seconds" to VoiceOver; its hint becomes "Opens its settings.", as Interval's.

**Burst.**

- The idle card keeps its lines ("Fast burst" or "Slow burst: up to 2 a second"; "Hold the shutter. A tap takes one photo.") and Start Burst.
- Where the lens offers more than one speed, the card gains the forward mark and opens the **Burst** sheet (447): a choice group headed "Speed" (448) with "Fast", "As fast as the camera is ready", and "Slow", "Up to 2 photos a second" (existing strings). Start Burst stays its own button on the card; the rest of the card is the target that opens the sheet.
- With one speed there is no mark and no sheet.

No mode keeps a pop-up menu (decision 95 (a), decided).

**Accessibility.** The sheets are standard lists; each choice is a button with the selected trait. At the largest text size the card's lines wrap and the forward mark stays on the first line. Tests: each delay and each speed chosen through the card, on iPhone and iPad, at the default and largest sizes, with a check that the shutter uses the value (plan, group MC).

**Out of scope.** New delays or speeds; storing the delay. (Changed 2026-12-11 by issue 265, section 37: the delay and the speed are stored, and string 446 is removed.)

## 9. Watch remote: one row structure (issue 226)

**Need.** On a small screen each row must read in one glance: what it is, its current value, and whether it opens something. Rows and the main button must look like parts of one screen.

**Design** (`App/NopeWatch/`, new `WatchRow`).

- **The row**: a rounded rectangle with 16-point corners and the control fill, the full width of the main button, with the same leading and trailing edges; 12 points of side padding, 8 above and below, at least 44 points high. A capsule is kept for the main button only: it holds one line, and the row holds two or three.
- **Grid**: the icon in a fixed column; the title beside it (`headline`); the forward mark at the trailing edge of the first line, where the row opens something; each secondary line (`footnote`, secondary) under the title's text, not under the icon, left-aligned when it wraps.
- **Delay**: timer icon, "Delay", then the value ("Off", "3 seconds", "10 seconds").
- **Last photo, Last burst**: the result's icon, the title, then the age ("Just now"), then the result ("Saved and signed"). Three lines, the same left edge.
- **Spacing**: 8 points between status line, main button and rows (4 in the compact fit, as decided for 1.1.0). The scroll view has 8 points of padding under its last row, so nothing is cut by the screen's edge.
- The bottom toolbar's delay item and result chip, where they are shown in place of the rows, do not change.
- Every state of the screen (connecting, ready, burst ready, countdown, burst, saving, out of reach, the camera problems) uses the same rows; a disabled row keeps its layout and takes the disabled contrast.
- The warning lines use the shared severity symbols and colors (section 3).

**Accessibility.** VoiceOver is unchanged: "Delay, Off"; "Last photo, just now, Saved and signed". Always On keeps the outline treatment the main button has. Tests: the Delay and Last photo or Last burst rows in the connecting and ready states at the default and largest text sizes, checking that each value's frame is inside the row's inset frame and that rows and main button share edges. CI runs 46 mm watches; the 40 mm check is added as a Simulator run on the Mac and a line in the device checks (plan, section 8).

**Out of scope.** What the remote can do; the delay list; the result sheet.

## 10. The full name in Siri answers, Shortcuts, the Live Activity and the control (issue 227)

**Need.** The app is named the same way wherever its words appear, and a spoken or tightly placed sentence stays short.

**The rule, by place.**

- **Siri and Shortcuts answers** (spoken and shown): "Photivra Nope Camera" at the first mention in the answer, "the app" after it.
- **Shortcuts action descriptions**: the same. The path "nope. › Settings › Privacy" becomes "the app's Settings › Privacy".
- **Live Activity lines** (little room, and iOS shows the app's icon beside them): "the app".
- **The control**: its name stays "Open nope." (decision 100 (a), decided); its description uses the full name.
- Unchanged, as in 1.1.0: the Home Screen name, the permission prompts and the quoted Siri phrases.

**The strings.** Translator comments keep their meaning and gain "Use the app's full name; do not shorten it" or "'the app' is Photivra Nope Camera" as fits.

`App/Shared/Honesty.xcstrings`:

| Today | 1.2.0 |
| --- | --- |
| Not every photo is signed. Open nope. for details. | Not every photo is signed. Open the app for details. |
| Not signed. Open nope. for details. | Not signed. Open the app for details. |
| Open nope. to do this. Nothing changed. | Open Photivra Nope Camera to do this. Nothing changed. |
| Assistant Access is off. You can turn it on in nope. › Settings › Privacy. | Assistant Access is off. You can turn it on in Photivra Nope Camera, in Settings › Privacy. |
| Timer started, %lld seconds. nope. shows the result. | Timer started, %lld seconds. Photivra Nope Camera shows the result. |
| Unlock this device to use nope.'s actions. Nothing changed. | Unlock this device to use Photivra Nope Camera's actions. Nothing changed. |
| You can change this in nope. › Settings › Privacy. | You can change this in Photivra Nope Camera, in Settings › Privacy. |
| Open nope. to check. Photos already saved are in Photos. | Open the app to check. Photos already saved are in Photos. |
| nope. didn't finish taking the photo in time. Open nope. to see whether it was saved. | Photivra Nope Camera didn't finish taking the photo in time. Open the app to see whether it was saved. |
| Paused: %lld of %lld photos taken, %lld missed. Open nope. to continue. | Paused: %lld of %lld photos taken, %lld missed. Open the app to continue. |
| Paused: %lld photos taken, %lld missed · %@ left. Open nope. to continue. | Paused: %lld photos taken, %lld missed · %@ left. Open the app to continue. |

`App/Shared/Localizable.xcstrings`:

| Today | 1.2.0 |
| --- | --- |
| %lld of %lld photos saved. nope. shows why the others weren't. | %lld of %lld photos saved. Photivra Nope Camera shows why the others weren't. |
| As Set in nope. | As Set in the App |
| “%@” applied, but some settings couldn't be applied as saved. Presets in nope. shows which, and can undo it. | “%@” applied, but some settings couldn't be applied as saved. Presets in Photivra Nope Camera shows which, and can undo it. |
| A photo wasn't saved. Open nope. for details. | A photo wasn't saved. Open the app for details. |
| Camera access is off for nope. You can turn it on in the Settings app. | Camera access is off for Photivra Nope Camera. You can turn it on in the Settings app. |
| Factory Defaults applied, but some settings couldn't be applied as saved. Presets in nope. shows which, and can undo it. | Factory Defaults applied, but some settings couldn't be applied as saved. Presets in Photivra Nope Camera shows which, and can undo it. |
| nope. is already taking a photo. | Photivra Nope Camera is already taking a photo. |
| nope. is busy. The lens didn't change. | Photivra Nope Camera is busy. The lens didn't change. |
| nope. is still doing an earlier request. Nothing changed. | Photivra Nope Camera is still doing an earlier request. Nothing changed. |
| Open nope. | Open nope. (unchanged; decision 100 (a)) |
| Open nope. to allow camera access. | Open Photivra Nope Camera to allow camera access. |
| Opens the nope. camera. | Opens Photivra Nope Camera. |
| Paused: %lld of %lld frames. Open nope. to continue. | Paused: %lld of %lld frames. Open the app to continue. |
| Paused: %lld of %lld photos taken. Open nope. to continue. | Paused: %lld of %lld photos taken. Open the app to continue. |
| Saving paused. Open nope. to finish. | Saving paused. Open the app to finish. |
| The photo wasn't saved. nope. shows why. | The photo wasn't saved. Photivra Nope Camera shows why. |
| This device has no camera nope. can use. | This device has no camera Photivra Nope Camera can use. |
| Turns nope.'s night mode on or off: every nope. screen in red on black. | Turns night mode on or off in Photivra Nope Camera: every screen of the app in red on black. |
| Paused: %lld photos taken · %@ left. Open nope. to continue. | Paused: %lld photos taken · %@ left. Open the app to continue. |
| Opens nope.'s Settings at Assistant Access, where you choose which assistants and Shortcuts can use nope. It changes nothing. | Opens Photivra Nope Camera's Settings at Assistant Access, where you choose which assistants and Shortcuts can use the app. It changes nothing. |
| Stops nope.'s interval shooting, astro frames or focus bracket. Every photo already taken is saved. | Stops interval shooting, astro frames or a focus bracket in Photivra Nope Camera. Every photo already taken is saved. |

The fourteen Shortcuts action descriptions that end "Needs Assistant Access, in nope. › Settings › Privacy." follow one pattern: "nope." at the first mention becomes "Photivra Nope Camera", a later "nope." or "nope.'s" becomes "the app" or "the app's", and the ending becomes "Needs Assistant Access, in the app's Settings › Privacy." For example: "Opens Photivra Nope Camera and takes a photo with the current settings, after an optional delay. Needs Assistant Access, in the app's Settings › Privacy."; "Opens Photivra Nope Camera and turns on the steady light. It turns off when the app closes. Needs Assistant Access, in the app's Settings › Privacy."; "Turns off the steady light in Photivra Nope Camera. Needs Assistant Access, in the app's Settings › Privacy."; "Turns on or off whether faces the camera detects steer the autofocus and auto exposure of Photivra Nope Camera. Needs Assistant Access, in the app's Settings › Privacy." Group NM writes all fourteen and lists them for the Honesty review.

**Checks.** `scripts/localization_check.py` applies the name rule to `App/Shared/` with three exceptions: the control's name, the quoted Siri phrases and the permission prompts.

**Accessibility.** Siri speaks "Photivra Nope Camera" (the pronunciation is in About since 1.1.0). The longest Live Activity line gets shorter, not longer, so no layout changes; `LiveActivityUITests` checks the lines at the largest text size.

**Out of scope.** The Home Screen name; the Siri phrases; the manual, which already uses the full name.

## 11. Reusable modules as a Swift package (issue 202)

**Moved to milestone 1.3.0 with issue 206 (decision 90 (a), the owner, 2026-12-07). 1.2.0 changes nothing in the package.** The rest of this section is kept for the 1.3.0 plan. There is no screen.

Facts that shape the choice: the five modules are already products of the package at the repository's root, and the app uses it as a local package. Release tags are `vMAJOR.MINOR.PATCH`, which Swift Package Manager reads as package versions, so an outside project can already resolve the package at an app release. No document says which symbols are a supported interface or how they may change. Several modules contain the app's own name: the software name written into each photo (`MetadataPlan.swift:19`), the name in each signature (`ClaimGenerator.swift`, `SelfIssuedCertificate.swift`), the feedback address and the source link. Issue 206, part 2, moves those into one configuration.

- **Option (b), not chosen, a preview before issue 206:** `docs/PACKAGE.md` says what can be used today and on what terms: the package's version is the app's version; before issue 206 is done nothing is promised to stay the same between releases; `NopeCore` and `NopeDevelop` (the DNG preview writer, the metadata allowlist and its verifier) are the modules an outside project can use as they are; `NopeSigning` and `NopeUI` carry this app's name and are not yet for outside use; the license is GPL-3.0-only, and the name and marks are not licensed with the code (TRADEMARKS.md). A small consumer package under `Tools/PackageConsumer/` is built in CI against the package so that a break is seen. A license review of every file and dependency in the two modules is recorded in `THIRD_PARTY.md`. No interface is renamed or made public for it.

## 12. Zebras and false color (issue 207)

**Built in 1.2.0 without a research gate (the owner, 2026-12-07).** The aids must be useful at the rate and resolution the battery rules allow; that is measured on a phone inside the build and at the device check (plan, 3.10 and section 8). Until the device check has passed, nothing in the store text, the site or the manual mentions them.

**Need.** While framing, see where the preview is at or near clipping (zebras), or read the brightness of every part of the frame at once (false color), without looking away to the histogram.

**What exists.** The histogram and the clipping warnings are computed from `LumaFrame`: the preview's brightness on about 160 × 120 cells, at most four times a second (twice in Low Power Mode or serious heat; resting at critical heat). It is the processed preview's brightness, not the RAW data, and the panel says "Preview". Focus peaking is drawn from the same frame as one rectangle per cell.

### 12.1 One measurement

Both aids read the same `LumaFrame` as the histogram, so they agree with it by construction: the zebra level "Clipping" uses `Histogram.highlightThreshold` (252 of 255), and the false-color bands "Highlights clipped" and "Shadows clipped" use the histogram's two thresholds.

**Each cell is classified by comparing its own brightness with the thresholds, on every path that draws it.** No lookup table indexed by a channel's value is built or used, in the analysis or in the drawing. New `NopeCore/ExposureBands.swift`: `ExposureBand`, `ExposureBand.band(forLuma:)` (comparisons only), `ZebraLevel` and `ZebraLevel.includes(_:)`.

### 12.2 Zebras

- **Level** (`ZebraLevel`): Clipping (default), 95%, 90%, 80%, 70%: the share of the preview's full brightness at or above which stripes are drawn (242, 230, 204 and 179 of 255 for the four percentages).
- **Drawing**: diagonal stripes, a light and a dark stripe each 3 points wide (tokens `NopeColor.zebraLight`, `zebraDark`), so they show on bright and on mid-tone areas. They do not move: no timer runs, and nothing depends on Reduce Motion. Drawn as one shape made of the cells at or above the level, filled with the stripe pattern, under focus peaking and above the picture.
- **The live aids panel** gains one line, "Zebras: Clipping" or "Zebras: 90%" (strings 462, 463), so the level in use is on screen.

### 12.3 False color

- **Bands** (`ExposureBand`), by the preview's brightness as a share of full scale:

| Band | Range | Color token | Pattern (Night Mode, Differentiate Without Color) |
| --- | --- | --- | --- |
| Highlights clipped | 252 to 255 | `bandHighlightsClipped` (red) | solid |
| Near clipping | 95% to under clipping | `bandNearClipping` (orange) | dense diagonal stripes |
| Bright | 78% to under 95% | `bandBright` (yellow) | wide diagonal stripes |
| Middle gray | 42% to 50% | `bandMiddleGray` (green) | dots |
| Deep shadows | above clipping to 10% | `bandDeepShadows` (blue) | level lines |
| Shadows clipped | 0 to 3 | `bandShadowsClipped` (violet) | crosshatch |

  The ranges are the design's own; they are tuned in the build against a gray card and a step chart, and the legend shows whatever ships.
- **Drawing** (decision 97 (a), decided): the live view is covered by a brightness map made from the cells: gray at the cell's brightness outside the bands, the band's color inside one. The map is a small image scaled to the picture with smoothing. The live picture is not altered; it is covered on screen. Focus peaking, the grid, the level and the focus point stay on top. Zebras are not drawn while false color is on.
- **Legend**: a panel on the picture's edge opposite the histogram: six swatches with their names, brightest first, and "Preview · other areas in gray" (string 470). At accessibility text sizes, where the live aids panel is not drawn over the picture, the legend is a full-width block under the picture in the scrolling layout, so it is readable at every size.
- **Night Mode**: the camera's night filter makes every band red, so each band also has a pattern, drawn at screen resolution inside the band's area. The same patterns are drawn with Differentiate Without Color. In Night Mode the areas outside the bands are plain dark red by brightness.

### 12.4 Where they are turned on

Settings › Viewfinder Overlays › Live Aids, and the Pro Tools sheet, which shows the same rows (`LiveAidToggles`): a Zebras switch, a Zebra Level menu row (section 4's choice row), a False Color switch. All off by default. No Q tile, no control on the camera screen, no new Siri action (the other live aids have none either). The settings are stored like every other setting and travel in presets; nothing about their use is written to any file.

The Honesty note under Live Aids gains: "Live aids measure the preview on the screen, not the RAW file. They change nothing in a saved photo." (string 471, H).

### 12.5 States

Off; zebras on with nothing at the level (no stripes; the panel line still shows the level); false color on; both switches on (false color is drawn, zebras are not); Low Power Mode or heat (slower updates, as every aid); critical heat or the camera paused (the aids rest, and the map is removed rather than left stale); clean view (zebras and false color follow focus peaking's rule; the legend is hidden with the other panels); right-to-left (the legend and the histogram swap sides).

### 12.6 Accessibility

- The legend is one VoiceOver element: "False color", value: each band present with its share of the picture, brightest first ("Highlights clipped, 4 percent. Bright, 20 percent. Middle gray, 35 percent."), or "No band is present." (strings 472 to 474). Shares are counted from the same cells. It is read on focus and never announced on a timer.
- Zebras add to the histogram's spoken summary nothing new at the Clipping level (it already says "Highlights clipped"); at another level the panel's line is read: "Zebras at 90 percent: 12 percent of the picture." (string 464). The histogram's own summary is unchanged and neither aid replaces it.
- Legend text on the backing meets 4.5:1 and each swatch 3:1 against the backing, measured in each theme and Night Mode.
- Color is the content of false color, so it is never the only carrier: the legend's order and names, the patterns, and the spoken shares carry the same information.

**Out of scope.** A shadow zebra; a waveform; custom bands; any reading of the RAW data before capture; recording which aid was on.

## 13. Clip-on and anamorphic lenses (issue 208)

**Not in 1.2.0.** The owner moved issue 208 to the backlog, with no milestone, on 2026-12-07. This section, its figure and strings 480 to 491 are kept as written for the plan that picks it up; nothing here is built, and decisions 98, 99 and 102 are moot until then. As first written: built only if research step R2 is a go (plan, section 4): the pixel-shape tag must be written into a valid DNG that every tested app still opens, and the feature must be checked on a phone with a real anamorphic clip-on lens. Until then nothing in the store text, the site or the manual mentions it, and the wording below is a draft that names no other app.

**Need.** A person who puts a lens in front of the phone's lens wants the photo to say so, and, with an anamorphic lens, wants to frame an undistorted picture and get a file that opens at the right shape, with the RAW data exactly as the sensor recorded it.

### 13.1 The setting

Settings › Camera › **Clip-On Lens** (a page row; value "None", "Clip-On Lens", "Anamorphic 1.33×" or "Anamorphic 1.55×"). The page:

- A choice group: **None** (default); **Clip-On Lens** ("No squeeze. Only the name is recorded."); **Anamorphic 1.33×**; **Anamorphic 1.55×**.
- **Used On**: a menu row listing the device's rear lenses by their buttons' text ("0.5×", "1×", "5×"). The clip-on lens applies only while that built-in lens is in use; default, the lens in use when the clip-on lens is turned on.
- **Name**: an optional text of up to 40 characters, letters, digits, spaces and common punctuation. It is recorded only when Lens Make and Model is on in Details in Each Photo.
- A footer that says what is and is not done (string 486, H).

The setting is stored, travels in presets and reaches the Lock Screen camera with the other settings. A Siri and Shortcuts action "Set Clip-On Lens" (None, Clip-On Lens, Anamorphic 1.33×, Anamorphic 1.55×) goes through Assistant Access, because every user action has one.

### 13.2 What the files record

- **RAW (DNG).** The sensor data is not resampled, cropped or stretched. For an anamorphic lens the file records the pixel shape in the DNG tag `DefaultScale` (two rationals: 1.33 or 1.55 along the sensor's long side, 1 along the short side), which the DNG specification defines for images whose pixels are not square. Whether the system's DNG writer accepts the tag, or the app adds it with tested byte-level code as it adds the preview's entry today, is R2's first question.
- **The lens.** With Lens Make and Model on, the lens model keeps the system's text and gains " + " and the clip-on lens: "… + Anamorphic 1.33×", or "… + " and the name when one is given, followed by the squeeze (decision 98). With that switch off, no lens text is written; `DefaultScale` is still written, because a file needs it to open at the right shape.
- **The allowlist** (`docs/PRIVACY.md`) gains `DefaultScale` as a locked field (its only allowed values are 1/1 and the two squeezes, on the long side) and the rule for the lens model's added text. The read-back check rejects any other value.
- **HEIF and JPEG copies** are developed copies and are made desqueezed, at full width along the long side, in the same resampling step as Copy Size (decision 99). The Honesty text says so.
- **A lens that cannot save RAW** ("No RAW"): its photo is processed by the phone before the app receives it and is saved as received, squeezed, with the lens recorded. The page says so when Used On is such a lens (string 487, H). The app does not re-encode it.
- **The embedded preview** in the DNG and the signature are R2 questions: whether readers expect the preview squeezed like the RAW data, and that the tag is written before the file is signed.
- Lens corrections for clip-on lenses are not made or recorded.

### 13.3 The camera

- **The picture** is drawn desqueezed: its long side is 1.33 or 1.55 times as long in proportion (4:3 becomes about 16:9 or 2.07:1), fitted in the same area. Only the on-screen layer is scaled; the capture is not touched. The assumption that the squeeze is along the sensor's long side is checked in R2 with the lens mounted as its maker intends.
- **Everything placed on the picture** (grid, level, focus point and focus lock, peaking, zebras and false color, the magnifier) uses the picture's unit coordinates and follows the desqueezed frame.
- **A state pill** names the clip-on lens for as long as it applies: "Anamorphic 1.33×", or the name. A tap opens the Clip-On Lens page. It uses the existing pill row; when the built-in lens in use is not the Used On lens, the pill is not shown and nothing is recorded.
- **VoiceOver**: the viewfinder's lens announcement adds "with clip-on lens Anamorphic 1.33×" (string 488).
- **The viewer** draws the preview desqueezed, as the camera did. **Photo Details**, Lens section: "Clip-On Lens" and, for an anamorphic lens, "Pixel Shape", "1.33 : 1", with "Recorded in the RAW file. Its pixels are not resampled." (strings 489 to 491).

### 13.4 States

None; a plain clip-on lens (name only); anamorphic on the Used On lens; another built-in lens in use (not applied, no pill); the Used On lens removed from the list on another device through a preset (the setting falls back to None and the preset's result says which setting could not be applied, as presets do today); a No RAW lens; Lens Make and Model off; the Lock Screen camera (applies the setting; shows the pill); burst, bracket, interval and astro (every file of the series is recorded the same way); iPad; iPhone sideways; accessibility text sizes (the pill becomes a row of the scrolling layout, as the other pills do).

### 13.5 Accessibility

- The page is standard rows; the Name field has a label and its character limit is announced when reached.
- The desqueezed picture is smaller in one direction; controls and targets do not change size.
- The pill meets the pill contrast rules; it has text, not only a symbol.

**Out of scope.** Lens corrections; other squeeze factors; detecting a lens; desqueezing a processed (No RAW) photo; video.

## 14. Draft strings

Drafts for the Honesty review. "H" marks strings for `Honesty.xcstrings`. Durations, counts and percentages come from the system's formatters. Strings 480 to 491 belong to issue 208 and are not in 1.2.0.

| # | Where | Text | Translator comment | H |
| --- | --- | --- | --- | --- |
| 400 | Camera banner, title | No Photo Taken | Title of the banner shown over the camera when pressing the shutter took no photo. | H |
| 401 | Camera banner, title | No Photos Taken | Title of the banner when a bracket took no photos. | H |
| 402 | Camera banner, title | Photo Not Saved | Title of the banner when a photo was taken but could not be saved. | H |
| 403 | Camera banner, title | %1$lld of %2$lld Photos Not Saved | Title of the banner when some waiting photos could not be saved: how many were not saved, of how many. Never implies the others were lost. Plural variants in the catalog. | H |
| 404 | Banner sentence | The camera is paused. | Sentence under "No Photo Taken". | H |
| 405 | Banner sentence | Try again. | Sentence under "No Photo Taken" when taking the photo failed. | H |
| 406 | Banner sentence | The camera sent a blank picture. | Sentence under "No Photo Taken": the app discarded a completely blank picture. | H |
| 407 | Banner sentence | It couldn't be developed. Try again. | Sentence under "Photo Not Saved": the RAW photo could not be turned into a copy. | H |
| 408 | Banner sentence | The photo library couldn't add it. Try again. | Sentence under "Photo Not Saved". | H |
| 409 | Banner sentence | Photivra Nope Camera isn't allowed to add photos. You can allow it in the Settings app. | Sentence under "Photo Not Saved". Use the app's full name. | H |
| 410 | Banner sentence | The camera wasn't ready for the bracket. Try again. | Sentence under "No Photos Taken". | H |
| 411 | Banner, title | Photos Couldn't Be Opened | Title of the banner when the Photos app did not open. Photos is the name of the iOS app. | |
| 412 | Settings notice, title | Lock Screen Camera Not Updated | Title of the notice at the top of Settings while the Lock Screen camera has not received the settings. Lock Screen is the name of an iOS feature. | H |
| 413 | Settings notice, sentence | It hasn't received this change and is still using your earlier settings. | Under "Lock Screen Camera Not Updated". Must not claim more than the English. | H |
| 414 | Settings notice, sentence | It hasn't received your settings and is using its first-launch settings. | As 413, when it has no copy it can use. | H |
| 415 | Settings notice, sentence | These settings are too large for iOS to pass on. It is still using your earlier settings. | As 413, when nothing was sent. A second variant ends "It is using its first-launch settings." | H |
| 416 | Notices, VoiceOver | Not done. %@ | VoiceOver label of a failure notice: the words "Not done", then the title. | |
| 420 | Settings, Details in Each Photo, value | Required Only | Row value: the master switch is on and no optional details are saved. Replaces "All Optional Removed"; must not say more than it. | H |
| 421 | Settings, VoiceOver hint | Opens the choices. | Hint of a Settings row that opens a menu of choices. | |
| 430 | Viewer, facts block | Details | Short word at the end of the viewer's facts line; with the forward mark it opens Photo Details. | |
| 431 | Viewer, VoiceOver hint | Shows what's in this photo. | Hint of the facts block, which opens the "What's in This Photo" sheet. | |
| 440 | Mode card, button | Stop | The one button on a running shooting-mode card. Ends the series; photos already taken are kept. | |
| 441 | Timer card, title | Photo after %@ | What the shutter will do with Timer selected; the placeholder is a duration such as "3 seconds". | |
| 442 | Timer card, detail | Press the shutter to start. | Under "Photo after 3 seconds". | |
| 443 | Timer card, VoiceOver name | Timer Settings | Name of the Timer card's button. | |
| 444 | Sheet title | Self-Timer | Title of the sheet with the timer's delay. | |
| 445 | Sheet, section | Delay | Header of the delay choices. | |
| 446 | Sheet, footer | The delay goes back to 3 seconds when the app is opened again. | States that the chosen delay is kept only until the app closes. | |
| 447 | Sheet title | Burst | Title of the sheet with the burst speed. | |
| 448 | Sheet, section | Speed | Header of the burst speed choices. | |
| 449 | Mode card, VoiceOver | Stop Interval | VoiceOver and Voice Control name of Stop while an interval series runs. | |
| 460 | Settings, switch | Zebras | Live aid: stripes over bright parts of the preview. | |
| 461 | Settings, row | Zebra Level | The brightness at or above which the stripes are drawn. Choices: "Clipping", and percentages from the system's formatter. | |
| 462 | Live aids panel | Zebras: Clipping | The level in use, on the camera. | |
| 463 | Live aids panel | Zebras: %@ | As 462 with a percentage. | |
| 464 | VoiceOver | Zebras at %1$@: %2$@ of the picture. | Spoken value of the zebra line: the level and the share of the picture at or above it. | |
| 465 | Settings, note | Stripes over the parts of the preview at or above the Zebra Level. | Under the Zebras switch. | |
| 466 | Settings, switch | False Color | Live aid: the preview's brightness shown as colors. | |
| 467 | Settings, note | Shows the preview's brightness as colors, with a legend. | Under the False Color switch. | |
| 468 | Legend | Highlights clipped · Near clipping · Bright · Middle gray · Deep shadows · Shadows clipped | Six strings, one per band; "Highlights clipped" and "Shadows clipped" are the histogram's existing strings. | |
| 470 | Legend | Preview · other areas in gray | Last line of the legend: the map measures the preview, and brightness outside the bands is gray. In Night Mode, 470b. | H |
| 470b | Legend, Night Mode | Preview · other areas plain | Last line of the legend in Night Mode, where every band is red and has its own pattern: the map measures the preview, and brightness outside the bands is shown plain, without a pattern. Must not claim more than the English. | H |
| 471 | Settings, Live Aids footer | Live aids measure the preview on the screen, not the RAW file. They change nothing in a saved photo. | Honesty note. Must not claim more than the English. | H |
| 472 | VoiceOver | False color | Label of the legend. | |
| 473 | VoiceOver | %1$@, %2$@. | One band and its share of the picture, in the legend's spoken value. | |
| 474 | VoiceOver | No band is present. | The legend's spoken value when no part of the picture is in a band. | |
| 480 | Settings row and page title | Clip-On Lens | A lens the person attaches in front of the phone's lens. | |
| 481 | Choices | None · Clip-On Lens · Anamorphic %@ | The page's choices; the placeholder is the squeeze, "1.33×" or "1.55×". | |
| 482 | Choice note | No squeeze. Only the name is recorded. | Under the "Clip-On Lens" choice. | H |
| 483 | Row | Used On | The built-in lens the clip-on lens covers. | |
| 484 | Row note | The built-in lens the clip-on lens covers. Other lenses are not changed. | Under Used On. | |
| 485 | Row and its note | Name · Recorded with the lens model when Lens Make and Model is on in Details in Each Photo. | Optional name of the clip-on lens. | H |
| 486 | Page footer | With an anamorphic lens, the RAW file's pixels are saved as the sensor recorded them. The file records the pixel shape, so apps that read it show the photo at its full width. HEIF and JPEG copies are made at full width. | Honesty text. Final wording follows R2: it names only what was verified. | H |
| 487 | Page note | This lens can't save RAW. Its photos are saved as the phone made them, not at full width. | Shown when Used On is a lens without RAW. | H |
| 488 | VoiceOver | with clip-on lens %@ | Added to the viewfinder's lens announcement, in a whole-sentence variant per lens. | |
| 489 | Photo Details | Clip-On Lens | Row title in the Lens section. | |
| 490 | Photo Details | Pixel Shape | Row title: the recorded width-to-height shape of one pixel, such as "1.33 : 1". | |
| 491 | Photo Details, note | Recorded in the RAW file. Its pixels are not resampled. | Under Pixel Shape. | H |
| 492 | Pro Tools, button; VoiceOver action on each readout | Set All Controls to Auto | Returns every manual control to automatic in one tap. Replaces "All Auto". Auto is the app's word for a control the camera sets. | |
| 493 | Pro Tools, footer | Every manual control goes back to Auto, both locks turn off and Metering goes back to its default. Manual Controls stay on. | Under "Set All Controls to Auto". Manual Controls is the name of a setting. | |
| 494 | Manual row, VoiceOver hint | Opens Pro Tools. | Hint of the last tile of the manual controls row. | |
| 495 | Pro Tools, footer | Every manual control is on Auto. | Under "Set All Controls to Auto" while it is disabled because there is nothing to set. | |
| 496 | Settings › Camera, under Shutter Sound while it is on | On: iOS plays its shutter sound for each photo, except when your iPhone is in Silent Mode. | Explains the Shutter Sound switch while it is on. Replaces "On: iOS plays its shutter sound for each photo." The sound is iOS's own; the app plays none. Silent Mode is the iOS name. Device variant: `ipad` says "your iPad". Must not claim more than the English. Wording approved by the owner (issue 232). | H |
| 497 | Honesty, under The Shutter Sound | The shutter sound belongs to iOS. While Shutter Sound is on, iOS plays it for each photo unless Silent Mode is on. While it is off, Photivra Nope Camera asks for silence. In some countries and regions iOS always plays it. | Replaces the 1.1.0 statement, which was written for the off default (issue 233). Photivra Nope Camera is the app's full name; keep it unchanged. Shutter Sound is the name of the app's switch; Silent Mode is the iOS name. Name no country or region. Must not claim more than the English: the app asks; iOS decides. | H |
| 498 | Honesty, under The Shutter Sound, where iOS always plays the sound | The shutter sound belongs to iOS. On this iPhone, iOS always plays it for each photo, so Photivra Nope Camera has no Shutter Sound setting here. | Shown in place of string 497 on a device where iOS doesn't allow the shutter sound to be turned off; Settings has no Shutter Sound row there (issue 233). Device variant: `ipad` says "this iPad". Name no country or region. Must not claim more than the English. | H |

## 15. Quick Start, and a last slide that opens Help (issue 237)

Added 2026-12-08. Decisions 121 to 123 were answered (a) by the owner on 2026-12-08; this section shows those options. Figure: [quick-start.html](release-1.1-final/quick-start.html).

**Need.** The guide is a short tour, and its name should say so. A person who finishes it should see one clear way to the full Help.

**What exists** (`GuideView.swift` at `05b38c4a`). The guide has eight pages (`GuidePage`), titled "How to Use nope." (`GuideText.title`); the camera's first-run card reads "How to use nope." (`GuideText.cardTitle`). The last page, Q and Settings, carries a text link, More in Help, drawn only where Help is offered and its file can be read (`link(offersHelp:)`); it closes the guide and opens Settings at Help's home. The same title names the row in Settings › More, the row at the foot of Help's home (second line "The quick tour") and About's row, which section 5 removes.

**Design.**

- **The name is "Quick Start"** (string 500) in every place that shows the guide's name: the guide's title, the camera's card (the same two words; title case and sentence case are the same here), the row in Settings › More, the row at the foot of Help's home, Settings search, VoiceOver and Voice Control names, the manual and the store text. The name no longer holds "nope.", so no string of the guide's name needs the name rule's exception.
- **"How to Use" stays findable.** Settings search keeps "how to use", "guide" and "tour" as keywords of the Quick Start row. The manual's index keeps "How to Use nope." as a "see" entry that points to Quick Start, beside "Guide, the short tour".
- **A ninth page, More in Help** (`GuidePage.moreInHelp`):
  - a small picture of Help's home (the search field and three rows), drawn like the other pages' figures (`GuideFigure`) and hidden from VoiceOver;
  - the title "More in Help" (string 501) and the text "Help explains every control and setting. Search it, browse by task, or look up a word in the A to Z." (string 502);
  - **one filled button, "Open Help"** (string 503), full width, at the foot of the page above the controls. It closes the guide and opens Help's home: from the camera through Settings, as the link does today; from Settings in place (decision 122);
  - Done stays in its place and closes the guide; on this page it is drawn as an outline so that the page has one primary action (decision 121). Back and "9 of 9" are as on every page.
- **Page 8 loses its link.** Its text is unchanged.
- **Where Help is not offered or its file can't be read**, the ninth page is left out and the guide has eight pages, numbered "of 8", as the link is left out today. No page ever shows a button that does nothing.
- **The second line of the row on Help's home** becomes "A short tour of the camera" (string 504), because "The quick tour" would repeat the new name (decision 123).
- **The card on the camera** keeps Open and Dismiss. It is not shown again to a person who dismissed it or opened the guide before; nothing stored changes.

**States.** Opened from the camera's card, from Settings › More and from Help's home; Help offered or not; iPhone upright and sideways (the guide's existing sideways layout); iPad form sheet; the largest text size (the page scrolls, the picture goes first when space is short, the button wraps and is never truncated, the controls stack as today); Night Mode (the button filled red with black words, Done a red outline); right-to-left.

**Accessibility.** VoiceOver reads title, text, Open Help, Back, the page number, Done; the page-change announcement names the new page as the others do. Open Help has the hint "Closes the guide and opens Help." (string 505). Voice Control: "Tap Open Help". The filled button uses the existing filled capsule style, whose contrast is already measured in each theme and Night Mode; the outline Done uses the existing outline style at 3:1 or more. Targets are 44 points or more.

**Pictures and documents.** The manual's `take-a-photo.md` (its `#guide` section and index line), `about-and-licenses.md` (the row is gone, section 5), `get-help.md`; the pictures of the guide; `docs/design/screens/guide-*` are redrawn when built; the store text where it names the guide.

**Out of scope.** The first eight pages' words and pictures; when the card is offered; Help itself.

## 16. Pro Tools becomes Manual Tools (issue 238)

Added 2026-12-08. Decision 124 was answered (a) by the owner on 2026-12-08; this section shows that option. Figure: [help-button.html](release-1.1-final/help-button.html) shows the sheet with its new title.

**Design.**

- **Every visible "Pro Tools" becomes "Manual Tools"** (string 506): the sheet's title; the name of the readout row's last tile for VoiceOver, Voice Control and the Large Content Viewer (section 2B planned "Pro Tools"; it is built as "Manual Tools" from the start, by the same group); the hint "Opens Manual Tools." (string 507, in place of 494); the full-width row of the scrolling layout; Help topics, their index and pictures; the guide where it names the sheet; the store text. Strings 492, 493 and 495 do not name the sheet and are unchanged.
- **"Pro Tools" stays findable**: a keyword of the Help topic and a "see" entry in its index pointing to Manual Tools. Voice Control accepts "Pro Tools" and "More" as input labels of the tile for this release. Settings search has no entry, as today: the sheet is not in Settings.
- **Names under the surface follow** (decision 124): the Help topic is `manual-tools` (its page on the site is `/help/manual-tools/`; Help has not been published under the old address, because 1.1.0 is not released), the help map's `sheet.manualTools`, the test identifiers (`manualRowManualTools`, and one prefix, `manualTools.`, for the sheet's rows, which also settles "Pro Tools accessibility identifiers" of issue 236), and the type and file (`ManualToolsSheet.swift`). Catalog comments that say "Pro Tools" are corrected.
- **Two names stand close together**: Manual Controls (the switch that shows the readout row) and Manual Tools (the sheet of modes, metering, locks and aids). Help's two topics each begin by saying which is which.

**Accessibility.** No change beyond the names. The audit coverage table's rows are renamed.

**Out of scope.** What the sheet holds (sections 2B and 12 add to it).

## 17. Lens row and shooting modes: slide to select (issue 239)

Added 2026-12-08. Decisions 125 and 126 were answered (a) by the owner on 2026-12-08; this section shows those options. Figure: [row-drag.html](release-1.1-final/row-drag.html).

**Need.** Changing lens or mode with the thumb already on the row, without lifting and aiming again. Tapping stays exactly as it is.

**What exists.** `LensButtons` (`LensRow.swift`) is a row of buttons with the lens haptic on change; `DriveStrip` (`DriveStrip.swift`) shows the mode words in a row when they fit and in a sideways scroll view when they do not (`ViewThatFits`, `driveStripScroll`). While the lens can't be changed the other lenses are disabled ([lens-while-busy.md](lens-while-busy.md)); while the drive is busy the other words are.

**Design: one rule for both rows.**

- **Touch an item and slide along the row.** After the finger has moved 10 points along the row's direction, an outline (the selected shape, 2 points, label color, no fill) follows the finger to the item under it, with one selection tick each time it moves to another item (`sensoryFeedback(.selection)`). The item in use keeps its fill until the end.
- **Nothing changes while sliding; the change happens on lift** (decision 125). Lifting on an item selects it: one lens change or one mode change, with the haptic and the VoiceOver announcement a tap gives. A lens change takes time, and a mode change brings a card; neither should run past under a moving finger.
- **Cancel:** sliding more than 44 points away from the row, across its direction, removes the outline; lifting there changes nothing. Sliding back before lifting resumes.
- **Lifting on the item already in use** changes nothing, and does not open that mode's options (a tap on the selected word still does, section 8).
- **The mode row where the words do not all fit** (decision 126): a slide selects there too. While the finger is within 44 points of an end of the row and more words lie beyond it, the row moves under the finger at a steady rate to bring them in, and the outline follows. A slide no longer scrolls the row freely; a tap on a partly visible word still selects it and brings it into view, as today.
- **The lens row** covers the lens items only. Manual Controls, Switch Camera and Q at the row's ends are not part of the slide, and a finger passing over them selects nothing. With the iPhone sideways and in the column on iPad the row is vertical and the slide runs along it.
- **Busy:** while the lens can't be changed, or the drive is busy, a slide on that row does nothing: no outline and no tick. A slide that is under way when the row becomes busy is dropped. While a series runs the running card has taken the mode row's part (section 7) and nothing is added to it.
- **The scrolling layout** (accessibility text sizes) has full-width rows that scroll; no slide is added there.
- **The Lock Screen camera** uses the same rows and gets the same behavior. **Q's tiles** are not part of this.
- **Edges of the screen:** the rows keep their 8-point inset, and the slide starts only on an item, so the system's edge gestures are not taken over. Where a row is drawn over the picture (the smallest iPhones, iPad), a slide that starts on an item belongs to the row and not to the picture's gestures (focus tap, clean view swipe).

**Accessibility.** The slide is an extra; nothing depends on it. VoiceOver, Switch Control, Full Keyboard Access and Voice Control keep today's elements, names and actions, and a slide is not offered to them as a separate action. The outline is 3:1 or more against the row in every theme and in Night Mode (red), measured with the row's other marks. With Reduce Motion the outline moves without animation and the row's own movement under the finger is unchanged (it is direct manipulation). No information is carried by the tick alone: the outline shows the same thing.

**States.** Three or more lenses; two lenses; one lens (no slide); a lens with "No RAW" (section 2; selectable as today); every mode shown or some hidden in Shooting Modes; row fits or scrolls; upright, sideways, iPad, Lock Screen camera; Night Mode; right-to-left (the modes' order mirrors, the slide follows the finger).

**Out of scope.** The pinch between lenses; the order of lenses and modes; a slide on Q.

## 18. Quality menus: highest first (issue 241)

Added 2026-12-08. Decision 127 was answered (a) by the owner on 2026-12-08; this section shows that option. Figure: [quality-menus.html](release-1.1-final/quality-menus.html).

**The inventory**, from the code at `05b38c4a`. Every menu, picker or quick control that offers levels of quality or size:

| Where | Choices today, in order | Change |
| --- | --- | --- |
| HEIF and JPEG Copies › HEIF Bit Depth | 8-bit, 10-bit | 10-bit, 8-bit |
| HEIF and JPEG Copies › HEIF Compression, JPEG Compression | System Default, Maximum Quality, High Quality, Medium Quality | Maximum Quality, High Quality, Medium Quality; then System Default, set apart (decision 127) |
| HEIF and JPEG Copies › Color Space | Display P3, sRGB | none |
| HEIF and JPEG Copies › Copy Size | Full Size, Half Size, Quarter Size | none |
| Settings › Photo Size, per lens | smallest to largest | largest to smallest |
| Formats | RAW, HEIF, JPEG (switches) | none |
| Formats › Paired with RAW | HEIF, JPEG | none (a choice of format, not of level) |

No quick control in Q, the camera or Manual Tools offers a level of quality or size: HEIF and JPEG Look, Fast Shutter, Burst's speed and the Zebra Level of section 12 are choices of kind, and keep their orders. The Siri and Shortcuts parameters for these settings keep their orders and values.

**Design.**

- **Only the order shown changes.** The stored values, the defaults (HEIF Compression: System Default; JPEG Compression: Maximum Quality; HEIF Bit Depth: 10-bit; Photo Size: the smallest), and the enumerations in `NopeCore` are unchanged. The order is a list in the view, or a `displayOrder` beside the enumeration, not a reordering of its cases. `Lens.photoSizeChoices` stays smallest first, because `PhotoSizeSettingsView` and the shortcut read its first item as the default.
- **System Default** (decision 127) is last, after a divider (a second section of the menu or choice group). The app passes no quality for it, the encoder chooses, and Apple does not publish what it chooses, so the app can't place it on the scale without claiming something it has not measured. Its name is unchanged. It remains HEIF's default.
- Where section 4 turns these rows into choice rows, the same order is used in the menu and in the page.

**Accessibility.** VoiceOver reads the choices in the new order; the divider is a section break. Nothing else changes.

**Tests.** UI tests that pick a choice by position pick it by name. A unit test pins each display order and that it holds every case exactly once.

## 19. The Help "?" button, and one top bar for sheets (issue 242)

Added 2026-12-08. Decisions 128 and 129 were answered (a) by the owner on 2026-12-08; this section shows those options. Figure: [help-button.html](release-1.1-final/help-button.html).

**What exists** (`HelpLink.swift`). The "?" is a system bar item (`HelpToolbarItem`, `.primaryAction`) holding `HelpButton`, the symbol `questionmark.circle` in the tint (the night ink in Night Mode, where the glass behind it is left out). It is on every Settings page with a topic and on nine sheets and pages. Done is in the top bar as the system check mark (`DoneButton`) on Format Details, Photo Details, Presets, Appearance, Compare, Help and Settings, and is a row at the foot of the list on Pro Tools, Bracket, and Interval and Astro, with the comment that the accessibility audit can't measure a glass bar button's contrast. Light Meter is a pushed page: back and "?".

**The report is not reproduced here.** The low contrast and the "?" sitting above the title's line were seen on the owner's phone in the dark appearance. The group first reproduces both in the Simulator and records what causes them (the tint on dark glass; the bar's layout in a sheet with a form) before changing anything.

**Design.**

- **The mark** (decision 129): the plain `questionmark`, not `questionmark.circle`, because the glass is already a circle; in the label color of the screen it is on (`NopeColor.label` on the camera's dark sheets; the theme's text color on Settings pages; the night ink in Night Mode), not in the tint; at the weight and size the system gives the back mark, so that back and "?" are a pair.
- **Contrast:** the mark has 3:1 or more against the pixels directly around it, in light, dark, each provided theme and Night Mode, with and without Increase Contrast. Custom colors are the person's choice and are not checked, as elsewhere.
- **Position:** the mark's vertical center is the title's vertical center, within 1 point, on every page and sheet.
- **Done** (decision 128): on every sheet, Done is the check mark in the top bar, on the trailing side after the "?"; the Done rows at the foot of Manual Tools, Bracket, and Interval and Astro are removed. Close and Escape behave as today. A pushed page shows back on the leading side and "?", then the sheet's Done, on the trailing side.
- **Targets:** "?", Done, back and close are each 44 by 44 points or more. This also fixes Appearance's Done, which is 36 by 36 today (issue 234).
- **Every top-corner button is checked together:** back, close (the guide's and the viewer's), "?" and Done, on every screen that has one.

**How it is measured.** The accessibility audit can't read a glass bar button, so a new UI test measures instead: it takes the screen, reads the mark's color and the color around it inside the button's frame, and works out the ratio, as `AppearanceMeasuredUITests` does for the themes. It runs on one Settings page, one camera sheet and one pushed page, in light, dark, two provided themes and Night Mode, on iPhone and iPad; and it compares each mark's frame with the title's. A low-contrast "?" then fails a test.

**Accessibility.** Names are unchanged: "Help: " and the topic's title, hint "Opens Help at this topic.", Voice Control "Help"; "Done". VoiceOver order in a sheet's bar: title, Help, Done. The Large Content Viewer covers both.

**Out of scope.** Where Help opens, the Learn More links, which pages have a "?".

## 20. Light Meter: tap the picture to place the spot (issue 243)

Added 2026-12-08. Decisions 130 to 132 were answered (a) by the owner on 2026-12-08; this section shows those options. Figure: [light-meter.html](release-1.1-final/light-meter.html).

**What exists.** The metering choices are Center, Spot and Whole Frame (`MeteringMode`). Spot asks the camera for the smallest exposure region the lens allows, centered (`MeteringRegion.region(for:minimumWidth:minimumHeight:)`). A tap on the camera's picture already sets a point that autofocus and auto exposure follow (`DeviceControls.PointOfInterest`, with separate `focuses` and `exposes`); where auto exposure follows it, it replaces the metering region, with the default-size region, and it is cleared when the scene changes unless locked. The Light Meter's picture (`LightMeterSheet.picture`) outlines the metered area (`MeteredAreaOutline`), takes no taps and is hidden from VoiceOver.

**Design** (decision 130, following the owner's note on issue 253).

- **One point, not a second one.** In Spot, the point a person taps is metered with the small square: on the camera's picture and on the Light Meter's picture alike. In Center, a tap on the camera's picture keeps the default-size area, as today. No separate "spot position" is added to the settings.
- **A tap on the Light Meter's picture, in Spot,** moves the square to the tapped point; the reading, For This Photo and the worked-out values follow as they follow any change of the reading. The tap moves exposure metering only: focus is not moved from the Light Meter (`focuses: false`).
- **Under the picture, in Spot only,** one line: "Tap the picture to move the spot." (string 508).
- **In Center and Whole Frame** a tap on the Light Meter's picture does nothing, and the line is not shown.
- **How long it stays** (decision 131): until the next tap; while the Light Meter is open it is not cleared when the scene changes, so a person can place the spot and then point the phone. It goes back to the middle when Metering changes, when the lens changes, and when the Light Meter closes.
- **Hold** (decision 132): while a reading is held, the picture takes no taps and the line is hidden; the square stays where the held reading was taken. Resume, then tap.
- **Edges:** the square's center is limited so that the whole square is inside the picture, and the region sent to the camera is limited the same way, so the drawing and the measurement agree. The drawn square shows where, not how large, as today.
- **Where it is offered:** where the lens offers Spot (an exposure region) and an exposure point. Elsewhere Spot is not in the list, as today.
- **A shutter or ISO set by hand:** the camera still meters, and the meter's offset is read at the spot, so For This Photo works from the tapped point. With an exposure lock on, the reading is the locked one and the picture takes no taps, as with Hold.

**Accessibility.**

- In Spot the picture becomes one adjustable element, "Metering Spot" (string 509), whose value is the place: one of nine, "Top left", "Top", "Top right", "Left", "Center", "Right", "Bottom left", "Bottom", "Bottom right" (strings 510). Swiping up or down moves the square through the nine places in reading order. A point placed by touch is spoken as the nearest of the nine. The picture's content stays undescribed, as the viewfinder's is.
- After a move, VoiceOver speaks the reading once it has settled ("EV 11.2"), at low priority, not on a timer.
- Voice Control: the element is named "Metering Spot"; "increment" and "decrement" move it, and the system's grid taps any point.
- Switch Control and Full Keyboard Access reach it as an adjustable element (arrow keys move it).
- The square is white with a dark edge on any scene, as today; in Night Mode it takes the night ink. The line under the picture is footnote text at secondary contrast (4.5:1 or more), at every text size, never truncated.
- In Center and Whole Frame the picture stays hidden from assistive technologies, as today.

**States.** Center, Spot, Whole Frame; Spot at the middle, after a tap, at an edge and at a corner; held; exposure locked; the camera not running (the page's existing message; no picture); iPhone upright and sideways; iPad; Night Mode; the largest text size; right-to-left (the picture is laid out left to right in every language, as today; the nine names are positions in the picture, not reading directions).

**Help.** `light-meter.md`: the Spot paragraph, a step "tap the picture", a note on Hold, and the picture. Index: "Spot, moving it".

**Out of scope.** The metering choices; the size of the spot; a spot on the camera screen that outlasts a scene change.

## 21. Light Meter: no For Another Camera heading (issue 244)

Added 2026-12-08. No decision. Figure: [light-meter.html](release-1.1-final/light-meter.html).

**Design.** The heading text is removed from the Light Meter (`anotherCameraSection`). The group's rows are unchanged and in the same order: Film or Sensor ISO, Calculate, the value chosen by hand (Aperture or Shutter), the worked-out value, and the line "Nearest third of a stop. Exact: …".

- **Order and spacing.** The group keeps its place, after the reading (and after For This Photo when that is shown), with the standard space between groups. Its first row, "Film or Sensor ISO", says what the group is for.
- **VoiceOver.** The rows are read as today. The heading is no longer a stop for the Headings rotor; For This Photo and What This Measures remain headings. No hidden heading is added: what VoiceOver reads matches what is drawn. The worked-out value's label does not depend on the heading; the group checks that it reads as a full phrase ("Shutter, 1/125 second") and adds the control's name to its label if it reads as a bare number today.
- **Voice Control.** Names are the visible row titles, unchanged.
- **Catalog.** The heading's string is removed; translator comments that say "Light Meter page, For Another Camera:" are reworded to "the group for another camera".
- **Help.** `light-meter.md`'s section keeps its anchor (`#another`) and takes a plain title of its own, "Work out settings for another camera", which no longer quotes a heading in the app.

**Tests and pictures.** `LightMeterUITests` finds the group by its rows' identifiers (`lightMeterISO`, `lightMeterCalculate`, `lightMeterResult`), not by the heading; the page's picture is retaken.

## 22. Q: a Light Meter tile (issue 245)

Added 2026-12-08. **This changes Quick Controls (Q). The owner decided on 2026-12-08 that it is built and ships in 1.1.0** (decision 136; plan, 5.6). Decisions 133 and 134 were answered (a) the same day; this section shows those options. Figure: [quick-menu.html](release-1.1-final/quick-menu.html).

**What exists.** Q's tiles are a fixed list (`QuickControls.builders`), each shown only where it applies; Appearance is last. The Light Meter opens only from the Light Meter row of Manual Tools, which opens from the Manual readout row, so it can't be reached while Manual Controls are off. The camera's reading is kept only while Manual Controls are on (`ManualControlsModel.reading`).

**Design.**

- **One fixed tile, "Light Meter"** (the existing string), a button: it closes Q and opens the Light Meter as a sheet over the camera, the same page Manual Tools pushes. Q's rules are unchanged: tiles are fixed, a tile opens a control or a sheet and edits nothing in place, and Q opens from its button.
- **Place** (decision 134): after Night Mode and before Compare, with the tiles that open their own screens. Appearance stays last.
- **Symbol:** a gauge with a needle (`gauge.with.needle`; the group confirms the name in SF Symbols before use). Not a metering-pattern symbol, which would be read as the Metering setting.
- **Value:** none under its name, as Appearance has none (`showsValueInTile` false); a live number in Q would be a new always-changing readout. VoiceOver reads "Light Meter", a button, with the hint "Opens the Light Meter." (string 511).
- **When it is shown** (decision 133): on every lens that reports exposure readings, with Manual Controls on or off. For that, the camera's reading is kept while the Light Meter is open in full auto as well. In full auto the page shows the picture, the reading, Hold, the values for another camera and What This Measures; Metering is not shown there (full auto meters at the center) and neither is For This Photo.
- **Where it is not shown:** in the Lock Screen camera if the page can't be presented there (the group confirms; the Appearance tile's rule is the model), and on a camera that reports no readings.
- **The sheet from Q** has its own top bar: the title, "?" and Done (section 19). Closing it returns to the camera with Q closed, as Appearance does.
- **Count:** the fullest menu is 15 tiles in full auto and 14 with Manual Controls on, so it stays at most five rows of three.

**Accessibility.** The tile is a 44-point-or-taller button with the tiles' measured contrast. At the largest text sizes it is a row of Q's list in the same place. Voice Control: "Tap Light Meter". The tile heights stay equal (`QuickMenuUITests`, issue 167), measured with the new tile present.

**Help.** `quick-menu.md` (the tile list and its picture) and `light-meter.md` ("Open it": from Q, or from Manual Tools).

**Out of scope.** Any other change to Q; editing, reordering or pinning tiles.

## 23. Q: more space above Hide Controls and Settings (issue 248)

Added 2026-12-08. **This changes Quick Controls (Q) and ships in 1.1.0 with section 22, by the owner's decision of 2026-12-08** (decision 136). Decision 135 was answered (a) the same day; this section shows that option. Figure: [quick-menu.html](release-1.1-final/quick-menu.html).

**What exists.** `QuickPanel.content` stacks the tiles and the foot with `NopeSpace.xs` (8 points), the same gap the tiles have between them.

**Design.**

- **16 points** (`NopeSpace.m`, an existing token) between the last row of tiles and the foot; the tiles keep 8 between them. Nothing else moves.
- **The list layout** (the largest text sizes): Hide Controls and Settings become a group of their own under the tiles' group, with the same 16 points between the groups.
- **Fit:** the panel is 8 points taller. It must still be shown without scrolling wherever it is today: iPhone at 375 points wide, upright and sideways, and iPad, at the default text size, with the fullest set of tiles including section 22's. If one of those would start to scroll, the group stops and says so; it does not shrink tiles to make room.
- **iPhone held sideways** (owner decisions of 2026-12-12, after the Simulator showed the panel 424 points across a 402-point window, scrolling with the foot off screen): the foot sits beside the tiles, not under them, on the tiles' trailing side, 16 points from them and level with the last row: Hide Controls above Settings, 8 points apart, each a 44-point round button that shows its symbol only and keeps its name for VoiceOver and Voice Control, with the Large Content Viewer. This is one look on every iPhone: a worded column (about 162 points) made the panel about 541 points long on a 402-point iPhone, which left the turned status and pills about 90 points while Q was open, so the Light pill was dropped and a pill overlapped the panel. The panel's padding is 12 points (`NopeSpace.s`) in this form, so five rows of tiles fit across a 375-point-wide iPhone; the tiles keep their size and their rows of three, and the panel doesn't scroll. VoiceOver and Full Keyboard Access still reach the tiles first, then Hide Controls, then Settings; right to left mirrors the foot to the tiles' other side; Night Mode and the themes are unchanged. iPad and the iPhone held upright keep the foot under the tiles.
- **The one scrolling case** (owner decision of 2026-12-12): the panel leaves the turned status at least about 120 points along the picture. On the iPhone SE size (375 × 667) three tiles to a row would leave it about 67 points, where "Processed" wrapped a letter or two to a line; there, and only there, the rows hold two tiles of the same size and the tiles scroll inside the panel, with the foot outside the scroll view, always in view. The fit rule above allows this case on the SE size only. While Q is open sideways, a state pill with no room beside the panel is removed and returns when Q closes; the format status and the warning chips are never removed.
- **Night Mode** and the themes: spacing only; no color changes.

**Accessibility.** The reading order is unchanged (tiles, then Hide Controls, then Settings). The audits run at the default and largest sizes.

**Tests and pictures.** `QuickPanelTests` pins the two gaps to their tokens; `QuickMenuUITests` measures the gap and that the panel does not scroll in the layouts above; Q's Help picture is retaken.

## 24. Manual Controls start with every control on Auto (issue 247)

Added 2026-12-08. Decision 137 was answered (a) by the owner on 2026-12-08; this section shows that option.

**What exists** (`ManualControlsModel.setEnabled`, `ManualSettings`). Turning Manual Controls off sets every manual value back to automatic. So turning them on already starts with ISO, shutter, aperture, focus and white balance on Auto, Metering at Center and both locks off, and Exposure Mode reads P (Program): the mode is worked out from whether ISO and shutter are set. Manual values are not stored between launches, and presets do not hold them. **One value is carried in:** exposure compensation set in full auto with Q's Exposure tile is written to the same field, so Manual Controls can open with Exposure at, say, +1.0.

**Design.**

- **Turning Manual Controls on always starts from all Auto** (decision 137): exposure compensation goes back to 0 with the rest, as it already does when Manual Controls are turned off. Exposure Mode shows P. The readouts show every control on A.
- **Which controls:** every manual control. Exposure: compensation, ISO, shutter, and aperture where it can be set. Focus and white balance follow the same rule, as they do today.
- **Each time,** not only the first: there is nothing stored to come back to, and one rule is easier to hold in mind.
- **Presets** do not hold manual values, so applying one changes none; **Factory Defaults** turns Manual Controls off, as today. **Night Mode** is a screen color and has no part in it. **Astro** sets its own values after Manual Controls are on, as today. Video is not in the app.
- **People who update:** nothing is stored, so nothing is migrated and nobody's saved setting changes.
- **Announcement:** the Manual Controls button's existing announcement is unchanged. Where compensation was not 0, the readout row shows 0.0 on A at once; no extra message is added.

**Tests.** Unit: turning on from full auto with compensation at +1 gives `ManualSettings.automatic` and Program, and the camera is asked for a compensation of 0; turning on, setting values, turning off and on again gives all Auto; applying a preset and Factory Defaults leave the rule intact. UI: with the simulated camera, set Exposure in Q, turn Manual Controls on, and every readout shows A and Manual Tools shows P; on iPhone and iPad.

**Help.** `manual-controls.md` says that Manual Controls always start with every control on Auto, and that an Exposure value set in full auto goes back to 0.

## 25. Backgrounds over the live picture (issue 250)

Added 2026-12-08. Decisions 138 to 140 were answered (a) by the owner on 2026-12-08; this section shows those options. Figure: [overlay-backgrounds.html](release-1.1-final/overlay-backgrounds.html).

**What exists.** One token already draws nearly every background over the picture: `NopeMaterial.backing`, the system's ultra-thin material under `NopeColor.panel` (black with Standard) at 90% (`backingDimming`), solid with Reduce Transparency or Increase Contrast. `tokens.md` says 86%; the code's comment says a 75% backing failed the iPad accessibility audit in 0.3.0 and 90% passed. So the backgrounds are a little transparent today: a tenth of the picture shows through. Three other materials exist: `solid` (the failure banner and pause messages), `tile` (a 30% gray over the backing) and `rowOverlay` (the background at 72%, or 95% in a theme other than Standard, where the lens row and mode row overlay the picture on the smallest iPhones).

**The inventory.** Everything the camera screen draws, from the uses of `nopeBackground` and the screen's layout at `05b38c4a`. The group confirms each row in code before it starts and adds any it finds.

| Part | Over the picture? | Background today | With this section |
| --- | --- | --- | --- |
| Manual readout row and its tiles; the scale under it | Yes | `backing`; the meter scale `solid` | The shared token; the scale too |
| Dials and their menus (`ControlDial`) | Yes | `backing`, tiles inside | The shared token |
| Mode cards, idle and running (Timer, Burst, Bracket, Focus Bracket, Interval, Astro) | Yes | `backing` | The shared token |
| Mode row and lens row | Under the picture on most iPhones; over it on the smallest iPhones and on iPad | The row's own color; `rowOverlay` where over the picture | Over the picture: the shared token's share; under it: unchanged |
| Q's panel and its tiles | Yes | `backing`, `tile` | **Solid** (changed 2026-12-11 by issue 264, section 36): left out of the shared token; its tiles keep `tile` |
| Histogram, live readout (`LiveAidsPanel`) | Yes | `backing` | The shared token |
| False color legend, zebra line (section 12) | Yes | new | The shared token |
| Hints: close-up, steady, the pinch label, Assistant Access' card | Yes | `backing` | The shared token |
| Status line, format chip, status on iPad | Over the picture on iPad and in the column; in the top row on iPhone | `backing` where over the picture | The shared token where over the picture |
| Notices in the note and hint forms (section 3) | Yes | `backing` | The shared token |
| Failure banner; "camera paused" and other pause messages | Yes | `solid` | Stay solid (decision 139) |
| Start mark at launch | Covers the picture | `solid` | Unchanged; not an overlay |
| Focus square, grid, level, peaking, zebras | Yes | No background | Unchanged |
| Shutter, Last Photo, Q's button, eye button | In the shutter row or column, not on the picture; over it on iPad's column | Their button styles | Unchanged: they are buttons with their own fills, not backgrounds |
| Manual controls list (accessibility text sizes) | Under the picture | `solid` | Unchanged |
| Sheets, the viewer, Compare, Settings | Cover the picture | — | Not overlays; unchanged |

**Design.**

- **One token.** `backingDimming` is the one number; every row marked "the shared token" reads it. No view sets an opacity of its own. `rowOverlayOpacity` becomes the same number where a row is over the picture.
- **How transparent** (decision 138 (a), decided). The value is chosen by measurement, not by eye. A calculation from the token's definition (the figure's table; pure white behind, the material's own effect left out) says that with today's text colors there is almost no room: disabled text on the backing falls under 3:1 at about 87% black. The design therefore proposes **80%, with two text colors changed where they are drawn over the picture**: disabled text takes the lighter gray that Increase Contrast already uses (`#878787`; calculated 3.5:1 over white at 80%), and secondary text on a tile takes the tile name's gray (`stripIdle`, `#D4D4D4`; calculated 5.6:1). If the measurements do not hold at 80%, the value is raised in steps of 2 until every pairing passes, as the decision says; the result may be that today's 90% stays.
- **The measurement.** Two test scenes from the simulated camera, a uniform bright white and a uniform near-black; for each overlay, the screen is read and the contrast of each kind of text and symbol against the pixels behind it is worked out through the transparency: 4.5:1 for text, 3:1 for large text, symbols and disabled text. Light themes are measured too: with a light panel the worst case is the dark scene.
- **A theme that can't hold the value** keeps a higher one: the token is per theme, as `rowOverlayOpacity` already is. Custom colors use Standard's value and are not checked, as elsewhere.
- **Reduce Transparency or Increase Contrast:** solid, as today.
- **Night Mode** (decision 140): solid black with red, for every overlay. This is a change: today Night Mode draws the same translucent backing, tinted by its filter.
- **The failure banner and the pause messages** stay solid (decision 139): they are the messages that must be read over any scene, and the failure mark's color needs 3:1 of its own.
- **`tokens.md`** is corrected to the value that ships (it says 86% while the code has 90%).

**Accessibility.** This section is a contrast change, so its tests are its accessibility work: the measured ratios above in Standard, each provided theme, light and dark appearance where a theme has both, at the default and largest text sizes, on iPhone and iPad, with Reduce Transparency, with Increase Contrast and in Night Mode. Nothing is conveyed by the transparency.

**Pictures.** Every Help picture and store screenshot that shows a control over the picture is retaken after the value is final.

**Out of scope.** The shapes, sizes and places of the overlays; the blur's strength; sheets.

## 26. One command to build and view the site (issue 249)

Added 2026-12-08. No decision. No figure: a command-line tool. **The owner said on 2026-12-08 that the preview needs no banner on the page; none is added.**

**Design.** `scripts/preview-site.sh`, run from the repository's root on the maintainer's Mac:

- installs the pinned site tools (`npm ci --ignore-scripts` in `site/`) when `site/node_modules` is missing or older than `site/package-lock.json`;
- builds with `scripts/build-site.py --preview` into `_site/` (ignored by git);
- serves that folder on `127.0.0.1` only, port 8043, or the next free port up to 8052, and opens the default browser at the address it prints;
- rebuilds when Return is pressed in the terminal, and says so; Ctrl-C stops the server and leaves no process behind;
- `--release` builds as a publishing run does (no `--preview`), so draft markers stop it exactly as they would stop a tag's build; `--no-open`; `--port N`.

**What shows it is not the live site.** Nothing is added to the pages (the owner, 2026-12-08), so what is seen is what the build writes. The terminal's first line says that this is a local preview and which kind (`--preview`, which already writes its "Not for publishing" mark into the output folder, or `--release`), and the address is `127.0.0.1`. No reason was found that a banner must be there: the script can't publish, and a banner would make the `--release` pages differ from what a tag publishes.

**It never publishes.** The script has no deploy step, calls no `gh` or `git` command that writes, and its server binds to the loopback address only. It is a tool on the maintainer's Mac and is no part of the app, which still makes no network call.

**Documents.** `docs/RELEASING.md`, "The website": a "Look at the site before publishing" step; one line in `README.md`.

**Tests** (`scripts/test-check-site.sh`): the script builds; the server answers on `127.0.0.1` and not on the machine's other addresses; the home page and one Help topic load with status 200; the served pages are byte for byte the files of the build; Ctrl-C (a signal in the test) leaves no listener on the port.

## 27. Tap targets of 44 points (issue 234)

Added 2026-12-08. No decision. The Light Meter's part is drawn in [light-meter.html](release-1.1-final/light-meter.html).

Five controls are smaller than 44 by 44 points (`ManualShotsUITests.underMinimumTargets` and the issue). Each grows its tap area with padding and a content shape (the existing minimum-target modifier in `DesignTokens.swift`), and looks the same.

| Control | Today | Fixed in |
| --- | --- | --- |
| Appearance's Done | 36 × 36 | Section 19: every bar button is 44 × 44 (group HB) |
| Compare's divider slider | 31 high | Group TT |
| Manual Tools' Exposure Mode row | 34 high | Group TT (a row at least 44 high, as the form's other rows) |
| A saved preset's row | 20 high | Group TT (the row, not only its text, is the target) |
| Light Meter, For This Photo: Use | under 44 | Group TT |

**Tests.** Nothing measures these today: the pictures that named them were removed. A new UI test opens each control and asserts a frame of at least 44 by 44 points, on iPhone and iPad; the list of exceptions is then deleted, with its expected-failure code.

## 29. Apple Watch: when part of a bracket was saved (a bug found in the build)

Added 2026-12-08. No decision; the wording goes to the Honesty review. It comes before section 28 so that the strings stay last, as do sections 30 to 32.

**The bug.** When the phone saves some photos of a bracket and then fails, it reports "saved some" with both numbers (`ShortcutOutcome.savedSome`). The watch's result has no such case and shows "not saved" (`WatchResult.init(_:)`), which is untrue for the photos that are in the library. Siri already says "3 of 5 photos saved." for the same outcome.

**Design.**

- **A result of its own**, with the two numbers, in the watch's result row (section 9's row; nothing about the row changes).
- **Line 1:** "%1$lld of %2$lld photos saved." (string 515): the photos saved, of the photos planned. Plural variants in the catalog; numbers from the system's formatter.
- **Line 2:** "Your iPhone shows why the others weren't." (string 516).
- **Mark:** the warning mark, as "not saved" has, never the success mark: something went wrong, and the line says exactly how much was saved.
- **Signing:** no line. The phone's outcome for a part-saved series carries no signing fact, so the watch claims none; the phone shows each photo's state.
- **Haptic:** the one "not saved" gives. Nothing is conveyed by the haptic alone.
- **Age and the last-result sheet:** as every result (`ResultAge`, `LastResultSheet`).
- **A watch app that does not know the result** shows its existing "not understood" result, which claims nothing either way.

**Accessibility.** VoiceOver reads the mark's word, then both lines, as one element, as other results are read. The row wraps at the largest text size and is never truncated (section 9's tests cover the row with this text too). The warning mark differs from the success mark by shape, not only by color.

**Honesty.** Both strings are "H". The first states two counted facts. The second points to the phone and does not say why. Neither says "bracket", so the same words serve a burst or a focus bracket should the phone ever report one to the watch.

## 30. Compare: which side is saved, under the controls (a bug found in the build)

Designed 2026-12-09 at the final integration, after group TT's merge; recorded here 2026-12-10 as built (`int-1.1.0`, `a4624d78`). No decision; the two sentences keep their existing strings and go to the Honesty review with them.

**The bug.** On the iPhone 18 Pro (402 × 874 points) the text under the zoom buttons started at the screen's lower edge, cut off, with no sign that the view scrolls, and "Saved to Photos." was below the fold. The screen design (`docs/design/screens/sheet-compare`) shows both sentences without scrolling.

**Layout.**

- **The pictures start right under the bar**: no padding above them.
- **The controls.** The view buttons in one row (two rows when they don't fit). Then one row with the word "Divider", the divider slider and Zoom Out, the zoom and Zoom In, the slider taking the width that is left. **Fallback:** where that leaves the slider narrower than 120 points (`dividerSliderMinimumWidth`), the slider and the zoom buttons take a row each, as before. Every slider, zoom and view button frame stays 44 points high (section 27).
- **The row that says which side is saved**, under the controls, 16 points (`NopeSpace.m`) below them: "Saved to Photos." (existing string) on the left at its natural width, and "Not saved: it is discarded when you close this view." (existing string, H) filling the rest, trailing aligned. Footnote, `CameraStyle.secondaryText`. Left to right in every language, as the pictures are: the app's side is on the left. **At accessibility text sizes** the two stack, each under its side's name ("nope." and the phone's or iPad's side name, footnote semibold), and the row is reached by scrolling.
- **The two sentences leave the paragraphs below**, which keep the rest of the description and continue below the fold.
- **The fit rule** (`maximumPictureWidth`) applies on iPhone and iPad: the pictures are as wide as leaves their full height, the controls, the row and three 16-point spaces in the scroll view's own height, and never shorter than half that height (so at large text sizes the pictures stay large and the view scrolls). The viewport is the scroll view's own height, which already leaves out the bar and the Home indicator. On 402 × 874 the pictures keep the full width.
- **The scroll indicators flash** when the view appears.

**Accessibility.** Each side's sentence is one element: the side's name as its label and the sentence as its value, with the static text trait (without it the audit judged the 16-point line a target too small). The app's side is named "nope" for VoiceOver, without the period, as on the first run's heading: the audit reports "nope." as a label that isn't human-readable. Reading order: the pictures, the controls, the app's side, the phone's side, the description.

**Measured as built** (iOS 27.2 Simulators, `testCompareSavedStatusShowsUnderTheControls`, frames in points): iPhone 18 Pro at the default size, pictures 402 × 536 from y 116, slider 182.7 wide, the row 784 to 817.7 in an 874 window (safe bottom 840); iPhone 13 mini (375 × 812) at the default size, pictures 369 × 492.3, slider 155.7 wide, the row 728.3 to about 762 (safe bottom 778); iPad Air 11-inch (M4) at the default size, pictures 682.5 × 910, the row 1128 to 1144 (safe bottom 1160). At the largest text size on the iPhone 18 Pro the row is stacked from 835.7 to 1170.3 and reached by scrolling. Text sizes between the default and the largest were not measured.

**Not tested:** the fixed width of "Saved to Photos." with a longer translation; check it with the first translated language.

## 31. Compare: the divider's track takes the dials' tint (a bug found in the build)

Designed 2026-12-09 with section 30; recorded here 2026-12-10 as built (`a4624d78`). No decision, no string.

**The bug.** The divider slider's filled track was the system blue with the Standard theme, which stood out on the dark screen; the screen design draws it white.

**Design.** The slider keeps the system's look and takes the tint the dials' sliders use (`dialSliderTint()`, `ControlDial.swift`): `NopeColor.label` (white with Standard on the dark screen, the theme's text color in a theme), and night mode's dark red (`NightStyle.trackTint`) in Night Mode. The thumb carries the position.

**Measured as built** (`testCompareDividerTrackFollowsTheAppearance`, iPhone 18 Pro and iPad Air 11-inch (M4) Simulators, iOS 27.2; the filled track read at 30% of the slider's width): Standard fill `#FFFFFF` on `#000000`, 21.00:1; White fill `#1C1C1E` on white, 17.01:1; Purple and Yellow fill `#FFD60A` on black, 14.88:1; Night Mode fill `#4D0000` with the thumb `#FF0000`, thumb to fill 3.99:1, thumb to background 5.25:1, and the filled track itself 1.32:1 on the black background. The Night Mode track is the dials' existing tint; the position is carried by the thumb, which passes 3:1 against both.

## 32. Zebras and false color: the Help topic, search keywords and store line (issue 207)

Designed 2026-12-09 at the final integration, completing section 12 for the parts it left open; recorded here 2026-12-10 as built (`int-1.1.0`, `4eb5e7c0`). Everything here stays behind the gate `exposure-aids` (`manual/gates.json`) until the device check of section 12 passes; if it isn't done, the CHANGELOG line comes out at release.

**The Help topic**, `manual/en-US/zebras-and-false-color.md`, as shipped behind the gate (the design's sentences came to 284 words with the gate shipped, over the manual's 250-word limit, so three were shortened with the same facts and the location lists became one sentence):

- **Introduction.** Zebras and False Color show how bright the parts of the live preview are while you frame. Both measure the same preview as the Histogram. Both are off until you turn them on (`overlays.default`). Neither needs Manual Controls. Both are in Viewfinder Overlays and Manual Tools, under Live Aids.
- **Zebras.** The switch's own note (stripes over the parts of the preview at or above the Zebra Level), then: the stripes don't move. While Zebras is on, Zebra Level shows below it, with its choices from the new fact `zebraLevel.choices` ("Clipping, 95%, 90%, 80% or 70%", checked against `ZebraLevel.allCases` in `ManualFactsTests`) and its default; the camera shows the level in use, such as "Zebras: Clipping".
- **False Color.** The legend's bands, brightest first, by their interface names, ending with "Preview · other areas in gray": brightness outside the bands is gray. While False Color is on, zebras aren't drawn. In Night Mode every band is red, so each band also has its own pattern, and the legend ends with "Preview · other areas plain" (string 470b). Differentiate Without Color, in iOS Settings, also shows the patterns. At the largest text sizes the legend is below the picture.
- **Good to know.** The two existing Live Aids notes (the preview, not the RAW file; measured only while they show, nothing saved), and: in clean view the stripes and colors stay, and the legend hides with the controls.
- **Front matter keywords:** zebras, zebra stripes, stripes, false color, false colour, clipping, blown highlights, highlights, shadows, overexposed, brightness, middle gray, gray card, legend, exposure. Index entries for Zebras, Zebra Level, False Color, Zebra stripes, Middle gray and Near clipping.

**Settings search keywords** (`SettingsSearch.swift`, three new strings with translator comments, tested in `SettingsSearchTests`):

| Key | English words |
| --- | --- |
| Search keywords: Zebras | stripes, zebra stripes, clipping, highlights, overexposed, blown, exposure |
| Search keywords: Zebra Level | stripes, threshold, clipping, percent, brightness |
| Search keywords: False Color | false colour, exposure, brightness, colors, bands, legend, middle gray, highlights, shadows |

**The store line, held** as claim C33 in `docs/store/README.md`'s pending table: the last bullet under ONE FRAME. UNPROCESSED RAW. will read "Zebras and false color show the brightness of the live preview while you frame. They measure the preview on the screen, not the RAW file, and change nothing in a saved photo." The site's raw section takes the same sentence from the description; no new `home.json` text. It goes into `description.txt`, and C33 into the claims table, in the commit that sets the gate to shipped, after the Honesty review of the sentence and of the Night Mode legend line.

## 33. Settings: every switch on its title's first line (issue 261; a bug)

Added 2026-12-11. Decision 146 (plan, 9.7) was answered (a) by the maintainer on 2026-12-11; this section shows it.

**The bug.** On Settings' root, Sign Each Photo's switch sits lower in its row than Mirror Front Camera's (reported on an iPhone 16 Pro Max with the 1.1 test build). Both rows are `ExplainedToggle`: a system `Toggle` whose label is the title over the explanation. The system centers the switch on the whole label (assumption; reproduced first, plan 3.33), so a long explanation moves the switch down: Sign Each Photo's four sentences put it about two lines below its title, Mirror Front Camera's one sentence keeps it near the title. Section 4 put every value and mark on the title's first line; switches were left to the system.

**Design.**

- **One rule for switch rows, as for value rows:** the switch is centered vertically on the title's first line, at the row's trailing edge. The title and the explanation keep their places, fonts and colors.
- **The system's switch** is kept: its drawing, size, tint, haptics and disabled look (issue 142) are the system's. Only where it sits in the row changes.
- **Where:** every switch on every Settings page and sheet (decision 146 (a), decided): one style, applied by the forms that every page and sheet already uses. A switch whose label is one line looks as it does today.
- **Accessibility sizes:** unchanged. `ExplainedToggle` already stacks there: the switch with its title, then the explanation across the row, so the switch is on the title's line.
- **Right to left:** the switch at the leading edge, centered on the title's first line, mirrored.

**States.** Enabled, on and off; disabled (the name in the disabled color, the explanation secondary, as today); in Night Mode (red on black, as every row); with Increase Contrast; at the default and the largest standard text sizes, and at the accessibility sizes (stacked, unchanged).

**Accessibility.** VoiceOver reads each switch as one element, as today: the title, the explanation, the value (On or Off), the switch trait; Voice Control answers to the title; Full Keyboard Access reaches the switch in the same order. The style must give the row the system switch's own element (its accessibility representation), not a drawn copy. Touch target: the whole row, as today; the switch itself stays the system's size, at least 44 points with the row.

**Out of scope.** The wording of any explanation, the order of rows, moving explanations into footers (decision 146 (c)).

## 34. Manual Tools: the Exposure Mode row as tall as its neighbors (issue 262; a bug)

Added 2026-12-11. No decision.

**The bug.** In Manual Tools the group Exposure Mode, Metering, Light Meter is taller than Manual Tools' other groups because Exposure Mode's row is taller than the two below it. Section 27's fix of issue 234 grew the Exposure Mode picker to 44 points inside its form row, and the row kept its own padding around it, so the row grew by the same amount (plan 3.34).

**Design.**

- **Every row of the group is the form's standard row height** at each text size, as section 27 meant ("a row at least 44 high, as the form's other rows").
- **Each picker's target stays at least 44 points high**: Exposure Mode's (issue 234) and Metering's, which is drawn the same way.
- **How:** first, the cell itself as the target, if a tap anywhere in the cell opens the menu; otherwise the 44-point frame on the picker with the cell's padding reduced by the same amount. The look is the system's in either case.
- **A saved preset's row** (section 27) is checked against its list's other rows and fixed the same way if it is taller.

**States.** Default and largest text sizes; iPhone and iPad; with Exposure Mode hidden (a lens with one exposure mode) the group is Metering and Light Meter, unchanged in height.

**Accessibility.** No change to labels, values or order. The 44-point targets are kept and tested.

## 35. What Last Photo opens; the viewer's words when the full photo is gone (issue 263)

Added 2026-12-11, from the maintainer's decisions on the issue: new installs open Photos from Last Photo; people updating from 1.0 keep the in-app viewer; either can switch in Settings; the viewer's words are made clear once the full photo is no longer held. Decisions 147 and 148 (plan, 9.7) were answered (a) by the maintainer on 2026-12-11; this section shows them.

**Need.** A person who taps the photo beside the shutter usually wants to see their photos, in Photos. A person who wants the app's own view of a photo (what's in it, a share without details) can have that. And when the viewer can't show a photo in full any more, it says in one plain sentence what happened and where the photo is.

### 35.1 The setting

- **Settings › Screen**, after Start in Clean View: a choice row (section 4's `SettingsChoiceRow`, a menu of two):
  - Title: "Last Photo Opens" (string 517).
  - Choices: "Photos" (518), "Viewer" (519). The row's value is the choice's name.
  - Explanation under the title (520): "Photos shows your whole library. The viewer shows the photos taken since Photivra Nope Camera opened, with what's in each one and Share…."
- **Default:** Photos for a new install; Viewer for a device where 1.0 ran (plan 3.35, the 1.0 key). Decided once at the first launch of 1.1.0 and stored; the person's choice is kept after that.
- **Factory Defaults** sets Photos. **Presets** don't hold it (as Shooting Modes). **Search** finds it by its title and the keywords of string 527.
- **The Lock Screen camera** has no Photos to open: its Settings has no row, and its Last Photo opens its viewer, as today.

### 35.2 Last Photo with Photos

- **A tap opens the Photos app** (the system's Photos, at its own last place: iOS has no documented way to open Photos at one photo). Exactly as Open Photos does before the first photo, with its failure message on the camera ("Photos Couldn't Be Opened", existing).
- **While a countdown or series runs, or a photo is being taken,** Last Photo shows the photo but is not a button: leaving the app would stop the camera. It returns to a button when that ends. VoiceOver's value adds string 523.
- **The way to the viewer** (decision 148 (a), decided): touch and hold Last Photo opens the viewer, with the light haptic; no menu appears. VoiceOver and Voice Control offer "Open Viewer" (string 522) and Photo Details as actions.
- **Look:** unchanged: the thumbnail, its ring and its badge. Nothing on the camera says which choice is set; the setting's name says what a tap does.

### 35.3 Last Photo with Viewer

As today: a tap opens the viewer; Open in Photos and Photo Details are VoiceOver actions.

### 35.4 The viewer when the full photo is gone

What the centered group shows when a saved photo's preview was let go (the 20 newest keep one; the app left the foreground; a memory warning):

| Part | Before | Now |
| --- | --- | --- |
| Thumbnail | The photo's small thumbnail | Unchanged |
| Title | "Preview Not Kept" | "Saved in Photos" (string 524, H) |
| Sentence, when Share… is dimmed (the files are gone too) | "Photivra Nope Camera keeps previews in memory only and has released this one. The photo is saved in Photos." then, as a note line, string 106 | One sentence group, string 525 (H): "Photivra Nope Camera holds only its newest photos, and lets them go when you leave the app. To see this one in full or share it, open the Photos app. When Sharing doesn't apply there." No note line in the group. |
| Sentence, when the files are still held | The same first sentence | String 526 (H): "Photivra Nope Camera holds only its newest photos, and lets them go when you leave the app. To see this one in full, open the Photos app." Share… works. |
| Actions | Share… (dimmed or not), Open in Photos, Close | Unchanged |

- **Why these words:** the title says where the photo is, which is what a person needs first; the sentence says why the app shows less, in words a person uses ("holds", "lets go", "leave the app"), and what to do, with the button beside it. "Open the Photos app" and not "open it in Photos": the app can open Photos but not that photo. The When Sharing clause is kept from string 106, because a share from Photos takes the whole file.
- **Unchanged:** string 106 where it stands alone (the note at the photo's edge when only the files went; Share…'s VoiceOver hint); "No Preview" and its two sentences (the Lock Screen camera; a preview that couldn't be made); the zoom hint "A screen-size preview, not the full photo."; the old title and sentence's strings are removed from the catalog.
- **Width and wrapping:** the group's 480-point limit and its layout in each arrangement (section 6.2) are unchanged; the sentence is a little longer than the two it replaces together are shorter, so the group is shorter by the note line.

**States.** Photos chosen: idle (a button); a countdown, series or capture (not a button); before the first photo (Open Photos, unchanged); Photos fails to open (the camera's message). Viewer chosen: unchanged. Viewer: preview let go with the files held, and without; No Preview; Lock Screen camera. Settings: the row on iPhone and iPad, at the largest size, disabled never (it applies at once).

**Accessibility.** The row: one element, title, value, explanation, the menu's hint "Opens the choices." (string 421). Last Photo with Photos: label "Last Photo" (unchanged), hint string 521, actions Open Viewer and Photo Details; with Viewer, as today. The viewer's group reads the title, then the sentence, as one element, as today. Voice Control: "Tap Last Photo" does what a tap does. Night Mode: the row and the viewer as today. No new color or target.

**Honesty.** Strings 524 to 526 are H. They claim only what the code does: previews are kept for the newest photos (20) and files for the newest within the memory limit, and both are let go when the app leaves the foreground. They don't say how many, and don't promise the photo is still in Photos beyond "saved" (the person may delete it there).

**Manual.** `last-photo.md`: the first steps say what a tap does with each choice, a new part "Choose what Last Photo opens" (`settings.lastPhotoOpens`), touch and hold for the viewer, and the good-to-know line about previews quotes string 524; `presets.md`: Last Photo Opens joins the settings a preset doesn't hold; a fact `lastPhoto.opensDefault`.

**Out of scope.** Opening Photos at the photo just taken (no documented API); a third choice; any change to Photo Details or the share flow.

## 36. Q's panel stays solid (issue 264; changes section 25)

Added 2026-12-11, by the maintainer's decision on the issue. No decision is open.

**Need.** Q's panel covers both the camera's controls and the picture, so a see-through panel shows two different things through it and reads as neither.

**Design.**

- **Q's panel is solid:** `NopeMaterial.solid` (the panel color, black with Standard, the theme's panel color in a theme) in place of the backing. Nothing of the picture or the controls shows through. Today it is the backing at 90%, so the change is small to the eye but complete.
- **Its tiles** keep their `tile` fill; on a solid panel it shows nothing behind it either.
- **Night Mode:** solid black with red, as every overlay (decision 140).
- **Section 25's inventory row** for Q is changed to "Solid"; Q is not part of the shared token, and the two text colors section 25 may change over the picture are not changed on Q.
- **Nothing else in Q changes:** size, place, tiles, order, behavior, the foot's space (section 23).

**Accessibility.** Contrast on Q is then the page colors' contrast, measured by group TR as a solid panel in every theme and in Night Mode. With Reduce Transparency and Increase Contrast it was already solid.

## 37. Timer and Burst remembered, and saved in presets (issue 265; changes section 8)

Added 2026-12-11, from the maintainer's decisions on the issue: the Timer's and the Burst's options are remembered across launches and saved in presets; people updating from 1.0 start from the defaults (Timer Off, the default Burst speed). Decision 149 (plan, 9.7) was answered (a) by the maintainer on 2026-12-11; this section shows it.

**Need.** A person who sets the self-timer to 10 seconds for their tripod work, or Burst to Slow, finds it the same the next time they open the camera, and a preset for that work brings it back.

**Design.**

- **Kept across launches:** the Timer's delay (3 or 10 seconds) and the Burst speed (Fast or Slow), each from the moment it is chosen in its sheet.
- **Timer as the selected mode** (decision 149 (a), decided): if the camera was on Timer when it was last closed, it opens on Timer, with the Timer word selected and its card showing "Photo after 10 seconds" (string 441 with the delay) before any press. On any other mode it opens on Single, as today. Burst, Bracket and Interval as modes are not remembered.
- **Defaults:** 3 seconds, Fast, and not on Timer ("Timer Off"). A new install and an update from 1.0 both start there, since neither has a stored choice.
- **Slow on a lens that can't use it:** the camera keeps the choice and uses Fast on that lens, as today; the Burst sheet there shows Fast only, as today.
- **Presets** save the delay, the speed and whether Timer was selected, with every other setting, and applying one brings them back. A preset saved before this keeps working: its Timer mode gives its delay.
- **Factory Defaults** gives 3 seconds, Fast and Single.
- **The Self-Timer sheet** loses its footer (string 446): it described the old behavior, and a kept choice needs no note. The sheet's title, its "Delay" group and its two choices are unchanged.
- **The Lock Screen camera** uses the same values.
- **Siri, Shortcuts and the watch:** a timed photo with its own seconds and a counted burst (always Fast) are unchanged, and change nothing that is kept.

**States.** First launch (defaults); a relaunch after choosing 10 seconds, Slow, and Timer; a relaunch after leaving the camera on Burst (opens on Single, the speed kept); a preset applied; Factory Defaults; a lens without Slow.

**Accessibility.** No new element. The Timer word reads "Timer, 10 seconds", selected, at launch, and the card's VoiceOver value says the delay before the first press, as it does today when Timer is chosen. Nothing new is announced at launch.

**Manual.** `self-timer.md`: "The camera keeps the delay you chose, and opens on the timer if you left it there. Presets save it."; `burst.md`: "The camera keeps the speed you chose. Presets save it."; `presets.md`: the delay and the speed are among what a preset holds. "The first time, it is …" stays in both.

**Out of scope.** New delays or speeds; remembering other modes (decision 149 (c)).

## 28. Draft strings added on 2026-12-08

Drafts for the Honesty review, numbered from 500. String 499 is unused.

| # | Where | Text | Translator comment | H |
| --- | --- | --- | --- | --- |
| 500 | The guide's title; its rows in Settings › More and on Help's home; the camera's card | Quick Start | Name of the short guide to the camera. Replaces "How to Use nope." and the card's "How to use nope.". | |
| 501 | Guide, last page, title | More in Help | Title of the guide's last page, which leads to the app's Help. Help is the name of the app's manual. | |
| 502 | Guide, last page, text | Help explains every control and setting. Search it, browse by task, or look up a word in the A to Z. | Under "More in Help". "A to Z" is the name of Help's index. Must not promise more than Help holds. | |
| 503 | Guide, last page, button | Open Help | The one filled button on the guide's last page: closes the guide and opens Help's home page. | |
| 504 | Help's home, second line of the Quick Start row | A short tour of the camera | Replaces "The quick tour", which would repeat the row's new name. | |
| 505 | Guide, VoiceOver hint | Closes the guide and opens Help. | Hint of the Open Help button. | |
| 506 | Sheet title; name of the Manual row's last tile | Manual Tools | The sheet with the exposure mode, metering, the Light Meter, locks and live aids. Replaces "Pro Tools". Not the same as "Manual Controls", the switch that shows the readouts. | |
| 507 | Manual row, VoiceOver hint | Opens Manual Tools. | Hint of the last tile of the manual controls row. Replaces string 494. | |
| 508 | Light Meter, under the picture, in Spot | Tap the picture to move the spot. | Shown only while Metering is Spot. "The spot" is the small square the camera meters. | |
| 509 | Light Meter, VoiceOver | Metering Spot | Name of the Light Meter's picture as an adjustable element, in Spot. | |
| 510 | Light Meter, VoiceOver values | Top left · Top · Top right · Left · Center · Right · Bottom left · Bottom · Bottom right | Nine strings: where the metering spot is in the picture. Positions in the picture, not reading directions; do not mirror them for right-to-left languages. | |
| 511 | Q, Light Meter tile, VoiceOver hint | Opens the Light Meter. | Hint of the Light Meter tile in the Quick Menu. | |
| 512 | not used | | The site preview has no banner (the owner, 2026-12-08). | |
| 513 | Watch remote, after the retries stop (decision 144 (a), decided) | Can't reach your iPhone. | Shown on the watch when the phone has not answered. Device name as iOS writes it. Must not say why. | |
| 514 | Watch remote, button | Try Again | Asks the phone for its status again. | |
| 515 | Watch remote, result | %1$lld of %2$lld photos saved. | Result on the watch when a bracket saved some of its photos and then failed: the photos saved, of the photos planned. Plural variants in the catalog. Never implies the others were lost. Must not claim more than the English. | H |
| 516 | Watch remote, result, second line | Your iPhone shows why the others weren't. | Under string 515. iPhone is Apple's name. Must not say why. | H |

## 38. Draft strings added on 2026-12-11

Drafts for the Honesty review, continuing at 517. String 446 (the Self-Timer sheet's footer) is removed by section 37, and the strings "Preview Not Kept" and its sentence by section 35.4. Strings 522 and 523 are section 35.2's, with decision 148 (a).

| # | Where | Text | Translator comment | H |
| --- | --- | --- | --- | --- |
| 517 | Settings › Screen, row title | Last Photo Opens | Name of the setting that chooses what a tap on Last Photo, the small picture beside the shutter, opens. "Last Photo" is that button's name; use its translation. | |
| 518 | Settings, Last Photo Opens, choice | Photos | The Photos app, Apple's photo library. Use the name iOS gives Photos in the language. | |
| 519 | Settings, Last Photo Opens, choice | Viewer | The app's own Last Photo viewer, which shows the photos taken since the app opened. | |
| 520 | Settings, Last Photo Opens, explanation | Photos shows your whole library. The viewer shows the photos taken since Photivra Nope Camera opened, with what's in each one and Share…. | Under the Last Photo Opens row. Photos is the system photo library app. Keep "Photivra Nope Camera" unchanged. "Share…" is the viewer's button name; use its translation. | |
| 521 | Camera, Last Photo, VoiceOver hint, with Photos chosen | Opens the Photos app. | Hint of Last Photo when Settings › Last Photo Opens is Photos. | |
| 522 | Camera, Last Photo, VoiceOver and Voice Control action | Open Viewer | Action on Last Photo that opens the app's own viewer when a tap opens Photos. Also what touch and hold does. | |
| 523 | Camera, Last Photo, VoiceOver value, with Photos chosen, while a series runs | Opens Photos when the camera is done. | Added to Last Photo's value while a countdown, series or capture is under way: a tap would leave the app and stop the camera, so it isn't a button then. | |
| 524 | Viewer, title, when the preview was let go | Saved in Photos | Title of the centered group in the Last Photo viewer when the app no longer holds this photo's screen-size preview. The photo is in the Photos library. Replaces "Preview Not Kept". Must not claim more than the English. | H |
| 525 | Viewer, sentence under 524, when Share… is dimmed | Photivra Nope Camera holds only its newest photos, and lets them go when you leave the app. To see this one in full or share it, open the Photos app. When Sharing doesn't apply there. | Under "Saved in Photos" when the app holds neither the preview nor the files. Keep "Photivra Nope Camera" unchanged. "When Sharing" is the setting's name. Says "open the Photos app", not "open it in Photos": the app can't open Photos at this photo. Must not claim more than the English. | H |
| 526 | Viewer, sentence under 524, when the files are still held | Photivra Nope Camera holds only its newest photos, and lets them go when you leave the app. To see this one in full, open the Photos app. | Under "Saved in Photos" when the preview is gone but Share… still works. Keep "Photivra Nope Camera" unchanged. Must not claim more than the English. | H |
| 527 | Settings search keywords: Last Photo Opens | viewer, photos app, thumbnail, review, camera roll, gallery | Comma-separated words that find the Last Photo Opens row in Settings search. | |
