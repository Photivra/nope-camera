# Designs for 1.1.0

Status: proposed 2026-11-21 for release 1.1.0. Not built, not yet accepted, and not in the screen counts of [README.md](README.md). Decisions already recorded on an issue are taken as fixed and marked "decided"; everything else is a proposal, and the open choices are collected in [docs/plans/1.1.0.md](../plans/1.1.0.md), section 8. All wording is a draft until the Honesty review. The figures are SVG files in [release-1.1/](release-1.1/); they are sketches of layout, states and wording, not pixel-exact screens. The full screen set (`screens/`) is redrawn when each design is accepted and built.

This document covers the user-facing parts of three issues, and of six more that the owner split out of issue 83 (release 1.2.0) into this release on 2026-11-22: issues 132 to 137, sections 7 to 12. Their designs and strings were moved here from [release-1.2.md](release-1.2.md); the moved strings keep their numbers. Issue 85 (CI) has no interface; its diagram is here because the figures are kept together. Issue 114 (Apple Vision Pro) and issue 127 (the usability test) have no screens: see the plan, sections 3.1 and 3.7, and [docs/research/usability-test-plan.md](../research/usability-test-plan.md).

Sections 13 to 23 were added on 2026-11-22 for the 24 other issues of the milestone, all kept in 1.1.0 by the owner. The largest is the Appearance themes (issue 138, section 13), with a figure for every theme.

Sections 24 to 38 were added on 2026-11-28 for the issues that joined the milestone after 1.0.0 was released (issues 163 to 184, 187 and 188). Section 24 lists them and the rules they share; their figures are HTML pages in [release-1.1/](release-1.1/).

Section 39 was added on 2026-11-29, after 1.0.0 reached the App Store, by an audit of every build group against this document: where a group would have had to invent a screen, a state or a sentence, the missing part was added to that group's own section, and the new draft strings are collected in section 39. Issues 196 to 199 joined the milestone the same day.

Sections 41 to 49 were added on 2026-12-05 for the seven issues that joined the milestone after that (issues 203, 209, 211, 213, 214, 215 and 216) and for the owner's wording of 2026-11-30 for HEIF and JPEG copies. Section 41 lists them.

| Section | Issue | What |
| --- | --- | --- |
| 1 | 120 | The Show Controls button in clean view, made quieter |
| 2 | 128 | Shutter Sound |
| 3 | 129 | Capture feedback and save status |
| 3A | 130 | Half-Press (built only if research step R6 is a go) |
| 4 | 83 | Moved to release 1.2.0: [release-1.2.md](release-1.2.md) |
| 5 | 85 | Which CI jobs a change runs (diagram only) |
| 6 | | Every draft string, for the Honesty review |
| 7 | 132 | Sharing a copy, and the When Sharing setting |
| 8 | 133 | File names without a date unless the file holds one |
| 9 | 134 | The Lock Screen camera's settings copy |
| 10 | 136 | The privacy cover in the app switcher |
| 11 | 135 | Leaving less behind (no screens) |
| 12 | 137 | Limits on the Honesty screen |
| 13 | 138 | Appearance themes: two colors, the themes, the tile in Q and the sheet |
| 14 | 144 | Send Feedback, and Report a Problem on GitHub |
| 15 | 152 | Level: pointing straight up |
| 16 | 139 | "Cryptographically signed" |
| 17 | 143 | The viewer's Close, where Last Photo was |
| 18 | 142 | Disabled controls and contrast: a floor of 3:1 (decided), with the options it was chosen from |
| 19 | 131 | A preview inside RAW files |
| 20 | 140 | Photo Details on iPad |
| 21 | 148, 149, 150 | Small changes to words and states |
| 22 | 141, 146, 147, 151, 153 to 155, 157 to 162 | Changes without a screen (pointers to the plan, and the CI diagram) |
| 23 | | Draft strings 122 to 151 |
| 24 to 38 | 166 to 184, 188 | Added on 2026-11-28: see the table in section 24 |
| 37.4 | 179 | Zero shutter lag (decision 58) |
| 40 | | No research phase: what is built and its default (the owner, 2026-11-29) |
| 39 | 196 to 199, and the gap audit | Added on 2026-11-29: draft strings 191 onward, and the list of what the audit added to the sections above |
| 41 to 49 | 203, 209, 213 to 216 | Added on 2026-12-05: see the table in section 41; draft strings 300 to 329 in section 49 |

Evidence note: everything about today's behavior was read from the code on branch `n100-H` at `9cef00d`. Nothing here was measured on a device or run on a simulator. Contrast ratios are calculated from the color values with the WCAG 2.2 formula (the same one `MeasuredContrast` uses in the UI tests); they are not measured from a screen. Each statement that needs a device is listed as a device check in the plan, section 7.

Q, the quick menu, gains one tile: Appearance, fixed and last, a button that opens a sheet (issue 138, section 13; decided by the owner on 2026-11-22). The value text of the Presets tile changes (issue 167, section 33), which needs owner sign-off before build. Nothing else here adds, removes or moves a tile; no tile is made editable, reorderable or swipeable; and Q still opens only from its button. The new settings are in Settings, and Share… is in the Last Photo viewer.

Names: documents and the About screen say "Photivra Nope Camera" (AGENTS.md, "Name and wordmark"). By issue 183 (section 35), Settings, the guide and the Honesty screen say it too, and "nope." stays only where the brand mark stands alone; section 24 says which earlier draft strings are reworded for it.

## 1. The Show Controls button (issue 120)

Figure: [release-1.1/eye-button.svg](release-1.1/eye-button.svg).

### 1.1 What exists

In clean view the Last Photo spot holds Show Controls: `ShowControlsButton` in `CameraReadyView.swift`, the `eye` symbol in `NopeIconButtonStyle(size: NopeSize.thumbnail)`, 52 pt across. Its colors come from `NopeControlAppearance.resolve`:

| State | Fill | Symbol | Outline | Symbol on black | Circle on black |
| --- | --- | --- | --- | --- | --- |
| Normal | `#333333` | `#FFFFFF` | none | 21:1 | 1.66:1 |
| Increase Contrast | `#333333` | `#FFFFFF` | `#B0B0B0` | 21:1 | 9.68:1 (the outline) |
| Night Mode | `#140000` | `#FF0000` | `#CC0000` | 5.25:1 | 3.57:1 (the outline) |

So today the symbol is as strong as the shutter, and the circle itself is below 3:1 against the black row: the symbol alone identifies the button.

### 1.2 The design

A new quiet look for this one button: no fill, and a ring and symbol in one dim color.

| State | Fill | Ring (1.5 pt) and symbol | Contrast on black `#000000` |
| --- | --- | --- | --- |
| Normal | none | `#767676` | 4.62:1 |
| Increase Contrast | `#333333` | symbol `#FFFFFF`, outline `#B0B0B0` (today's look) | 21:1 and 9.68:1 |
| Night Mode | none | `#CC0000` | 3.57:1 |
| Night Mode with Increase Contrast | none | `#FF0000` | 5.25:1 |
| Pressed | the existing press effect (opacity and scale) on the look above | | brief; not a resting state |

- **Why a ring and not a darker fill.** The issue asks that the icon and its circle each keep 3:1 against the black bar. A filled circle dark enough to be quiet cannot reach 3:1 on black (today's is 1.66:1). A ring in the symbol's color can, so both parts pass, which today's button does not.
- **Why `#767676`.** It is the darkest common gray that still passes 4.5:1 on black, so the measured value in a screenshot keeps a margin above 3:1 after anti-aliasing. Against the shutter's white (21:1) the button reads as secondary.
- **Night Mode is red only.** Pure red on black tops out at 5.25:1, so there is little room: `#CC0000` is the red the night outline already uses (`nightOutlineUnderMultiply`, drawn as `Color(white: 0.8)` under the night multiply). The fill `#140000` is dropped. The existing rule that night labels use the full red was written for text (4.5:1); the eye is a symbol, where 3:1 applies (WCAG 2.2, 1.4.11). Whether to dim the night symbol at all is decision 2 of the plan.
- **Only on solid black.** The quiet look applies where the button sits on the solid black shutter row or control column. The builder checks each layout (`stacked`, `rows`, `controlColumn`, the Lock Screen camera, iPhone Duo outer display). In any layout where the spot is drawn over the picture or over a material, the button keeps today's look there.
- **Nothing else changes:** the 52 pt size, the hit target (`nopeHitTarget`), the place, the label "Show Controls", the Large Content Viewer, the VoiceOver action on the shutter, the Voice Control name, Switch Control and keyboard access, and the swipe that toggles clean view.
- Other icon buttons (Switch Camera, Q, close, More) are not changed.
- **In a theme (section 13).** The table above is Standard, whose row is black. In any other theme the ring and the symbol take the theme's secondary text color (the palette's `labelSecondary`), which the palette already holds at 4.5:1 or more on the theme's background (13.4; 4.54:1 at the least, in Red). So the 3:1 floor holds with the same margin in every provided theme, and no new palette value is needed. With Increase Contrast the button has the theme's full-strength look, as every icon button has. Night Mode draws with Standard (13.3), so the two night rows above hold whatever theme is chosen. With custom colors the ring is as readable as the two colors allow (not checked, as decided).
- **States.** The button has no selected state and is never disabled: it shows only in clean view, and clean view can always be left. Pressed is the row above. Decisions 1 and 2 of the plan are both (a), which is what the table draws.

### 1.3 Build notes

- `NopeButtonStyles.swift`: a `prominence` value on `NopeIconButtonStyle` (`.standard`, `.quiet`), resolved in `NopeControlAppearance.resolve` so the four states above are one pure function with unit tests.
- `DesignTokens.swift` and `tokens.md`: `NopeColor.quietControl`, a themed token as group T1 built them (`themed(Color(white: 0x76 / 255), \.labelSecondary)`: `#767676` with Standard, the palette's secondary text color otherwise), and `NopeSize.quietOutline` (1.5). The night value reuses `nightOutlineUnderMultiply`.
- `CameraReadyView.swift`: `ShowControlsButton` only.
- Redraw `screens/camera-clean` and the clean-view figures for iPad, Duo and Night Mode when accepted.

### 1.4 Accessibility

- Contrast as in 1.2. Differentiate Without Color: the button is a shape and a symbol, never color alone.
- Increase Contrast returns the button to full strength, as the issue allows.
- Reduce Transparency: no material is used.
- VoiceOver, Voice Control, Switch Control, Full Keyboard Access, Large Content Viewer: unchanged, and covered by the existing audits.

## 2. Shutter Sound (issue 128)

Figure: [release-1.1/shutter-sound.svg](release-1.1/shutter-sound.svg).

### 2.1 What exists

The app plays no sound and sets nothing about sound: there is no `isShutterSoundSuppressionEnabled`, `AudioServices` or audio session code in `Sources/` or `App/`. The system decides whether a capture makes its shutter sound. The documents say so in several places ("The shutter sound follows the system": AGENTS.md "Hearing", `BURST.md`, `level-haptic.md`; `docs/research/capture-and-file-settings.md` lists shutter sound suppression as "Not offered").

Not confirmed on a device (plan, research step R2): when the system plays the sound for the app's single-frame RAW and HEIF captures, whether it follows the ringer switch and volume, what a burst and a bracket sound like, and where the sound goes with headphones connected.

### 2.2 The design

- **Decided (issue 128, 2026-11-21):** the setting is off by default; where the system or regional rules require a shutter sound, that sound still plays, and the setting's description says so.
- **Name and place:** Settings › Camera › **Shutter Sound**, a switch with its explanation under it (`ExplainedToggle`). The Camera group then reads: Fast Shutter, Focus on Faces, Shooting Modes (section 27), the Pinch row where the device offers it, Shutter Sound, and Half-Press if it is built (section 3A). Search keywords: sound, shutter, silent, quiet, mute, click, noise.
- **Off:** each capture asks the system not to play the shutter sound (`AVCapturePhotoSettings.isShutterSoundSuppressionEnabled`, only where `AVCapturePhotoOutput.isShutterSoundSuppressionSupported` is true).
- **On:** the app asks for nothing, so the system's own sound plays by the system's rules (today's behavior). The app ships no sound of its own, starts no audio session and never changes the volume.
- **Where the system does not allow silence** (`isShutterSoundSuppressionSupported` is false): the row is a value, "Always On", not a switch, with the reason under it. The row is not hidden: a person should be able to find out why the camera makes a sound.
- **The sound carries no information of its own** (AGENTS.md, "Hearing"): the shutter haptic, the picture's dimming (section 3) and the saved sentence still mark every photo.
- **A change applies from the next photo.** The setting is read when each capture is requested, so a change made while a series runs applies to its next photo.
- **iPad.** The same row and states. String 5 says "this iPad" there (string 232, a device variation in the catalog, not a second key). On iPad the "on" explanation is string 3b unless R2 is also run on an iPad: string 3 names the ringer, which R2 records for the iPhone only.

| Where | Behavior |
| --- | --- |
| Single, Timer | One sound per photo when on |
| Burst | The system's sound for each photo when on; the app cannot make it one sound for the run. Device check: whether this is acceptable at Fast; if not, the choice is decision 6 |
| Bracket, focus bracket | The setting applies to every frame. Device check: what the system plays for a bracket |
| Interval, Astro | The setting applies to every photo. No special case at night: a person who wants silence has the switch off |
| Apple Watch remote, Siri and Shortcuts, headphone remote, volume buttons, Camera Control | The same setting; the sound comes from the phone (or where the system routes it) |
| Lock Screen camera | The same setting, read from the settings snapshot the extension already receives. With no snapshot: off, the default |
| Compare (the system-processed comparison photo) | The same setting |
| Presets | Not stored in presets and not changed by applying one (decision 5). Factory Defaults sets it to off |
| Siri and Shortcuts | No action changes it in 1.1.0 |

### 2.3 Wording

Strings 1 to 7 in section 6. The Honesty screen gains one entry under "What iOS May Still Do". The sentence about the ringer and volume (string 3) is used only if the device check confirms it; otherwise string 3b. The Honesty entry is a heading and a paragraph like the others (`HonestyStatement`): the heading is "The Shutter Sound" (string 230) and the paragraph is string 6. It is the last entry of that section, after Keep Screen On, and search finds it by "sound" and "silent".

### 2.4 Accessibility

- A sound can help a person who cannot see the picture dim. The Accessibility page gets a pointer row, "Shutter Sound", that opens the Camera setting (one value, one switch; decision 4).
- **The pointer row** is in the page's Feedback section, after the sentence about VoiceOver: the speaker symbol, the title (string 7), the current value (Off, On or Always On; string 231) and a chevron. Choosing it shows Settings › Camera with the Shutter Sound row scrolled into view, the way choosing a search result does (`open(_:)` in `SettingsSearch.swift`). The page's other rows are sentences; this is its one row that acts, so it has the button trait and the hint "Opens Shutter Sound in Settings." The switch itself is never on this page.
- Voice Control: "Shutter Sound" names the switch in Settings › Camera and the pointer row on the Accessibility page; the two are never on screen together. Switch Control and Full Keyboard Access reach both. The switch is the system's, so Differentiate Without Color and Increase Contrast are the system's too.
- VoiceOver reads the row as title, value, then the explanation. The "Always On" row is read as a value with the reason, not as a dimmed switch.
- Largest text sizes, right to left, Night Mode: the row is the existing `ExplainedToggle` pattern.

## 3. Capture feedback and save status (issue 129)

Figure: [release-1.1/capture-status.svg](release-1.1/capture-status.svg).

### 3.1 What exists

- A press gives the shutter haptic at once (`ShutterButton`, `NopeHaptic.shutter`).
- `CameraModel.capture` sets `captureStatus` to `.capturing`, then `.saving`, then `.saved` or `.failed`. The shutter is disabled through both `.capturing` and `.saving`, so the next single photo cannot start until the save has finished.
- The Last Photo spot shows a spinner for both (`LastPhotoSpot.saving`); the new photo's thumbnail appears only after the save, made from the saved files.
- The saved haptic, the status sentence ("Saved and signed." and its unsigned forms) and a low-priority VoiceOver announcement come after the save. Nothing on the picture marks the moment of capture.
- Bursts already take photos while earlier ones save, with their own card and limits.

No timing has been measured. The plan's research step R3 measures first; the numbers decide how much of this section is built (decision 8).

### 3.2 The rule

One rule for every surface: **feedback at capture says a photo was taken; only a confirmed save says it was saved.** "Confirmed" means what `.saved` means today: the files passed the metadata read-back and the destination accepted them (Photos; from release 1.2.0 also the app's own store, issue 83).

| Moment | Picture | Haptic and sound | Last Photo spot | Words and VoiceOver |
| --- | --- | --- | --- | --- |
| Press | | Shutter haptic (exists) | Unchanged | |
| The camera starts the exposure | Dims for 0.1 s | The system's sound, if Shutter Sound is on | Unchanged | |
| The camera returns the photo | | | The new photo's own preview, dimmed 60%, with a ring; not a button | "Photo taken. Saving." only if the save is still running after 1 second (decision 11) |
| Save confirmed | | Saved haptic (exists) | The preview at full strength, with the seal or mark as today; opens the viewer | The existing saved sentence |
| Save failed | | Not-saved haptic (exists) | The preview with an amber mark while the message shows; then the last saved photo, or Open Photos, returns (decision 9) | The existing "Not saved: …" sentence, with Try Again |

Details:

- **The dimming** is a black overlay on the picture only, 0 to 75% and back in 0.1 s, started by a new capture event from the camera (the system's "will capture" callback), not by the press, so it marks the real exposure. Reduce Motion: the same dimming without animation steps (one 0.1 s hold); it is a brightness change, not movement. Night Mode: black on red, unchanged. Bursts and series: a photo dims the picture only when at least 0.5 s has passed since the last dimming began, so the picture never dims more than twice a second, whatever the speed is called; that stays under the limit of three flashes in a second (WCAG 2.2, 2.3.1). **A burst never dims, at any speed (decided by the owner on 2026-11-29; plan, decision 71):** `BURST.md`'s rule that nothing blinks during a burst stands, and the burst card's count carries each photo. A bracket and a series (Interval, Astro) dim by the 0.5 s rule. Long exposures (Astro, 1 s and longer): the dimming is at the start, and the existing progress display covers the rest.
- **The early preview** is the photo's own preview delivered with the capture. It is never a frame of the viewfinder: a viewfinder frame is not the photo. If the camera delivers no preview, or asking for one slows the capture measurably (R3), the spot shows the ring on a neutral tile instead. The preview stays in memory only, as today, and is dropped at once when the save fails the metadata check.
- **Saving is not openable.** A photo that is not saved yet cannot be opened in the viewer or in Photo Details; the spot is not a button, and VoiceOver reads it as "Last photo, saving".
- **The shutter** stays disabled while a single photo saves, as today, unless step 3 of the plan is built. With step 3, the next photo can start as soon as the camera can take it, while earlier photos save in order; the spot shows how many are still saving (panel 3b), and the shutter is disabled again when the pending photos reach the limit (decision 10). Each photo still gets its own result; a failure names how many of the pending photos were not saved.
- **Leaving the app while photos save:** unchanged from bursts: each pending photo is saved or reported.
- **Apple Watch, Live Activity, Siri and Shortcuts:** no change of meaning. They report saved only after the save; the watch's "Saving" stays.
- **Nothing here changes a file.** No capture setting that changes what is recorded (responsive capture, zero shutter lag, deferred delivery) is turned on; `CapturePolicy` keeps them off.

### 3.3 Accessibility

- VoiceOver: no announcement at capture for a quick save, so the usual photo has one announcement, as today. When a save takes longer than 1 second, "Photo taken. Saving." is spoken once, then the result. Bursts and series stay as designed in `BURST.md`: no per-photo speech.
- The ring is not the only signal: the spot's label says "saving", and the status line is unchanged.
- The amber mark comes with the failure sentence and symbol; never color alone.
- Reduce Motion, Increase Contrast and Night Mode as above. The ring is white on the dimmed preview (at least 4.5:1 by construction: the preview is under 60% black); in Night Mode, red.

### 3.4 States and details the build needs

Added 2026-11-29 by the audit of the build groups. Panel numbers are those of the figure.

- **The ring** is the system's indeterminate progress ring (`ProgressView`), the one the spot shows alone today, drawn over the dimmed preview at today's size. It is hidden from VoiceOver: the spot is one element, "Last photo, saving" (string 8), with no button trait, no hint and no Voice Control name. With Reduce Motion the ring is the system's reduced form; nothing else in the spot moves.
- **The neutral tile** (the camera delivered no preview, or none is asked for): the spot's square in its own background color with the same ring and the same label. It is today's spinner state with a frame.
- **Where the spot is empty today it stays empty:** in clean view, and during a countdown or a series before its first photo (`LastPhotoSpot.content`). Before the first photo of a session the spot goes from Open Photos straight to the preview, saving.
- **Burst.** No preview is asked for with a burst's frames (issue 104 found that previews cost a burst something), so during a burst and while it saves the spot shows the ring on the neutral tile, where it shows the spinner today. The burst card keeps the counts.
- **Bracket, focus bracket, interval and astro.** The spot shows the preview of the newest frame the camera returned, as saving, until every frame taken so far is confirmed saved; then the newest saved frame, as today.
- **The comparison photo** (Compare) is never saved, so it never appears in the spot and has no saving state.
- **Not saved (panel 5).** The preview stays dimmed, the ring is replaced by the warning triangle (`exclamationmark.triangle.fill`; amber, red in Night Mode) in the middle of the preview, and the spot is still not a button; VoiceOver reads "Last photo, not saved" (string 11). The mark is in the middle of a dimmed preview so that it cannot be taken for the corner mark of a saved photo that could not be signed, which sits on a full-strength thumbnail. It stays exactly as long as the "Not saved: …" message is shown: until Dismiss, Try Again (which takes a new photo, as today), Open Settings or the next photo. Then the last saved photo returns, or Open Photos when there is none. Nothing about it is on a timer.
- **"Photo taken. Saving."** (string 9) is a low-priority announcement, like the saved sentence, so it never interrupts speech in progress. It is not shown as text: the spot's ring is the visible form.
- **iPad and sideways:** the spot is the same view in every layout; the dimming covers the picture's own frame only, never the bars or the controls.
- **A burst and the dimming (decided by the owner on 2026-11-29; plan, decision 71): the picture never dims during a burst,** Fast or Slow, held or started with Start Burst or from the watch. `BURST.md` says that the screen does not blink for each photo of a burst, and that stands; it is not edited. The 0.5 s rule of 3.2 applies to single photos, brackets and series. Group D builds it as one constant (0.5 s) and one rule ("no dimming while a burst runs"), each with its unit test.

**Step 3 (group E), only if it is built:**

- **The count (panel 3b).** With one photo pending the spot is as above. From two, the spot shows the newest pending photo's preview with the ring and the count as a numeral in the ring, in the system's number format; VoiceOver reads "Saving 3 photos" (string 10), and the Large Content Viewer shows the same words.
- **The shutter at the limit** looks and reads as it does today while a single photo saves: dimmed, "Take Photo", not available. A press of a hardware button, the watch or Siri at the limit is answered as a press during a save is today. No new words.
- **A failure with photos pending.** After a failure the shutter stays unavailable until the photos still pending have their results. Then one message reports them: for one photo the existing "Not saved: …" sentence; for several, string 12 with the first failure's reason after the colon ("2 of 3 photos were not saved: the photo library couldn't add the photo."). String 12 has plural forms in the catalog ("1 of 3 photos was not saved:"). The spot shows the not-saved state of the newest failed photo while the message is shown.
- **Saved** is still said once for each photo that was saved, in capture order; a count is never rounded up into "Saved".

## 3A. Half-Press (issue 130)

Figure: [release-1.1/half-press.html](release-1.1/half-press.html). Added 2026-11-29 by the audit of the build groups; the plan's section 3.8 had the behavior as a draft and no design. **Changed by the owner on 2026-11-29: there is no research phase and no feature flag. This feature is built in 1.1.0 and is on by default; section 40 gives its default and the device check that can still take it out, and holds wherever this section says "if R…", "only if" or "if built".** It was written as "built only if research step R6 is a go"; the three points of 3A.2 are now the pass criteria of device check 10.

### 3A.1 What exists

- The volume buttons and the Camera Control are the shutter through `onCameraCaptureEvent` (AVKit) in `NopeApp.swift` and the capture extension. The photo is taken when the button is released, as in the system's Camera app; in Burst, photos are taken while it is held. The app takes these events only while the camera runs (`CameraModel.handlesHardwareButtons`).
- No light-press event is handled, and none has been observed: whether an App Store app receives one, with its release, is what R6 records. Nothing below is described as supported before then.
- The app has one focus and exposure lock already: Lock under the focus square (shown as the lock pill "AE/AF"), and the switches AE-L and AF-L in Pro Tools (the pill shows "AE-L" or "AF-L"). VoiceOver says "Focus and exposure locked" and "Focus and exposure unlocked".

### 3A.2 The gate

R6 is a go only if all of these are recorded on a phone with a Camera Control, in a build made with public API only:

1. the app receives the light press and its release as events of their own, apart from the full press;
2. a full press that follows a light press, without letting go, still arrives as the shutter's press and release;
3. what iOS itself draws or does on a light press does not hide the lock pill and does not take the press away from the app while the lock is held;
4. the same events arrive in the Lock Screen camera, or R6 records that they do not (the feature is then built for the app only; 3A.3).

If 1, 2 or 3 fails, it is a no-go. The volume buttons are expected to give no light press; if R6 confirms that, they are the shutter as today and are not mentioned.

### 3A.3 The setting

- **Decided (owner):** Settings › Camera › **Half-Press**, with three choices: **Off**, **Focus and Exposure**, **Focus**. **The default is on (the owner, 2026-11-29: "All on"); it had been Off.** **The default is Focus and Exposure, for everyone, people who update included (decided by the owner on 2026-11-29; plan, decision 83),** and the change is named in the release notes.
- **The row** is a menu row with a note under the title, the pattern of Dim After (`DimAfterSettingRow`): the title, the current choice at the trailing edge, and one explanation that does not change with the choice (string 234). It is the last row of the Camera group, after Shutter Sound (section 2.2). Figure, panels A and B.
- **On a device without a Camera Control** the row is a value, "Not Available", with the reason under it (string 235; "this iPhone" or "this iPad" by the catalog's device variation), not a dimmed menu: the pattern of Shutter Sound's "Always On" (section 2). The stored choice is kept, so a settings copy or a restored backup is not changed by the device it lands on. Whether a device has a Camera Control is read from the system at run time; which property reports it is recorded by R6. Figure, panel C.
- **Search keywords:** half, half-press, light press, camera control, focus lock, exposure lock, AE lock, AF lock, recompose. The result reads "Half-Press, in Camera".
- **Factory Defaults** sets it to Focus and Exposure (decision 83). **Presets** do not store it, and applying one does not change it. No Siri or Shortcuts action changes it. It is in the settings copy for the Lock Screen camera (section 9).
- **The Lock Screen camera** follows the setting if R6 shows that the light press arrives there. If it does not, the row in the Lock Screen camera's Settings is the value "Not Available" with the second reason of string 235, and the app's own row is unchanged.

### 3A.4 On the camera

The lock a light press sets is the lock the app already has, with a different lifetime: it starts on the light press and ends when the button is let go.

| Choice | A light press, held | The pill |
| --- | --- | --- |
| Off | Nothing | None |
| Focus and Exposure | Focus and exposure are locked where they are, as Lock under the focus square does | "AE/AF" with the closed lock |
| Focus | Focus is locked where it is, as AF-L does; exposure keeps adjusting | "AF-L" with the closed lock |

- **The pill** is the existing lock pill, in its place among the state pills (figure, panel D). While the lock comes from a light press it has no Unlock action, because letting go is the unlock; VoiceOver reads it as "Exposure and Focus Lock" with the pill's text as its value, as today. It is also shown in clean view (decided by the owner on 2026-11-29; plan, decision 75), where the pill is a status and not a control: without it, clean view would give no sign of the lock.
- **Haptic:** the on-screen lock has none today. If R6 records that the Camera Control's own click is felt on a light press, the app adds none. Otherwise one selection tap when the lock is set (`.selection`, as for a lens change; a new `NopeHaptic` value recorded in `tokens.md`, "Haptics"). None on release.
- **VoiceOver:** "Focus and exposure locked" or "Focus locked" once when the lock is set; "Focus and exposure unlocked" or "Focus unlocked" when the button is let go without a photo (string 236). After a photo, only the photo's own announcements follow.
- **A full press while the lock is held** takes the photo with the locked values. The photo is taken on release, as today, and the lock ends after that photo's exposure has started, never before it.
- **Something already locked or set by hand wins.** While focus and exposure are locked on the screen, while AE-L or AF-L is on, or while Manual Controls are on, a light press does nothing: no pill change, no haptic from the app, no announcement. The setting's explanation says so.
- **A lens with fixed focus** (a front camera without autofocus): with Focus and Exposure the exposure alone is locked and the pill reads "AE-L"; with Focus a light press does nothing.
- **Modes.** The lock behaves in each mode as the on-screen lock does there today; only its lifetime is new. Single: as above. Burst: the lock holds for every photo while the button is held, and ends on release. Bracket and focus bracket: the lock holds until the last frame of the set has started. Timer, Interval and Astro: see the next point.
- **While the camera cannot take a photo** (starting, paused, the viewer, Compare, Settings or another sheet open, a countdown or a series running, a save that holds the shutter), a light press does nothing.
- **Timer, Interval and Astro (decided by the owner on 2026-11-29; plan, decision 72).** A full press there starts a countdown or a series and the button is then let go. The lock is held until the first photo that the press started has begun its exposure, the pill stays until then, and canceling the countdown or the series unlocks. Letting go does not unlock before that, because the setting would otherwise do nothing in these modes. A lock never lasts beyond the first photo of what the press started.
- **A lock never outlives the press** otherwise: leaving the app, the camera stopping, a lens change or a mode change ends it, as does the button's events ending without a release (the case `NopeApp.swift` already handles for the shutter).

### 3A.5 Accessibility

- VoiceOver reads the row as title, value, then the explanation; the menu's choices are the system's. The "Not Available" row is read as a value with its reason, not as a dimmed control.
- Half-Press is never the only way to lock: Lock under the focus square, AE-L and AF-L, and the VoiceOver action Lock Focus and Exposure stay as they are. The Accessibility page says so in one sentence in its Focus and Exposure Lock section (string 237), shown only on a device with a Camera Control.
- Nothing is conveyed by color or by the haptic alone: the pill has a symbol and text, and VoiceOver has the announcement.
- Largest text sizes, right to left, Night Mode, Increase Contrast: the row is the Dim After pattern and the pill is the existing one; neither adds a new layout. Reduce Motion: the pill appears and leaves without movement, as today.
- Voice Control, Switch Control and Full Keyboard Access reach the row. They cannot give a light press; the on-screen lock is their way to lock, which is why it stays.

### 3A.6 Build notes

- The lock on press and release is a pure rule in `NopeCore` beside the shutter's phases: given the choice, what is already locked, the mode and the event, it returns lock, unlock or nothing. The interface holds no rule.
- Tests: the plan, 3.8. The real button is device check 10.

## 4. Protection for high-risk use (issue 83)

Moved to release 1.2.0 on 2026-11-21, with its figures and its strings (13 to 56, numbers unchanged): [release-1.2.md](release-1.2.md). What the saving state of section 3 shows with Lock Captures on is designed there. Six parts of it came back to this release on 2026-11-22 as issues 132 to 137: sections 7 to 12, with strings 25, 31 to 34 and 51.

## 5. Which CI jobs a change runs (issue 85)

Figure: [release-1.1/ci-scope.svg](release-1.1/ci-scope.svg). The design is in the plan, section 3.4.

## 6. Draft strings

For the Honesty review. "H" marks a sentence that states what is or is not protected, saved or processed; it goes in `Honesty.xcstrings`. English (U.S.) only in 1.1.0; Spanish follows with issue 87.

| # | Where | Text | H |
| --- | --- | --- | --- |
| 1 | Settings › Camera, row | Shutter Sound | |
| 2 | Its explanation, off | Off: nope. asks iOS to take photos silently. iOS still plays the sound where it is required. | H |
| 3 | Its explanation, on (if confirmed on a device) | On: iOS plays its shutter sound for each photo. It follows the iPhone's ringer and volume. | H |
| 3b | Its explanation, on (otherwise) | On: iOS plays its shutter sound for each photo. | H |
| 4 | The value where silence is not allowed | Always On | |
| 5 | Its explanation | On this iPhone, iOS always plays the shutter sound. nope. can't turn it off. | H |
| 6 | Honesty, What iOS May Still Do | The shutter sound belongs to iOS. nope. asks for silence unless you turn on Shutter Sound, but in some countries and regions iOS always plays it. | H |
| 7 | Accessibility page, pointer row | Shutter Sound | |
| 8 | Last Photo spot, VoiceOver, while saving | Last photo, saving | H |
| 9 | VoiceOver, a save longer than 1 second | Photo taken. Saving. | H |
| 10 | Last Photo spot, several saving, VoiceOver | Saving %lld photos | H |
| 11 | Last Photo spot, VoiceOver, after a failure | Last photo, not saved | H |
| 12 | Failure with several pending | %1$lld of %2$lld photos were not saved: | H |
| 25 | Neutral File Names, explanation | A copy's name includes the date and time only when the file itself holds them. With this on, every shared copy, and every photo saved to Photos, gets a random name. | H |
| 31 | Share step, the two options (Ask Each Time) | Share Without Optional Details: a copy with the optional details removed. It has no date and no signature. · As Saved: every detail in the file, and its signature. | H |
| 31b | As Saved, when the file holds a location | This file includes its location. · Share · Cancel | H |
| 32 | Summary, signature (when the saved file was signed) | The copy is not signed: a signature does not survive a change to the file. | H |
| 33 | Summary, What Stays in the File | Color and size data that the file needs to open can point to the phone model, and possibly to the individual phone. Every camera sensor also leaves a faint, unique noise pattern in the picture. With enough of your photos, forensic tools can match them to the same camera. No app can fully remove it. The picture itself is not changed. | H |
| 34 | Without Optional Details, check failed | Not shared: nope. couldn't confirm that the copy holds only the details listed. | H |
| 51 | Share step and summary | File name · (the name the copy will have) · The name holds the date and time only when the file itself holds them. | H |
| 101 | Settings › Privacy, row; page title | When Sharing | |
| 102 | Its choices | As Saved · Without Optional Details · Ask Each Time | |
| 103 | When Sharing, footer | As Saved shares the file as it is, with every detail in it and its signature. Without Optional Details shares a copy with those details removed. The copy has no date and no signature, so it suits publishing, not a record. Every camera sensor also leaves a faint, unique noise pattern in the picture. With enough of your photos, forensic tools can match them to the same camera. No app can fully remove it. This applies to Share in nope., not to sharing from the Photos app. | H |
| 104 | Viewer, button | Share… | |
| 105 | Share step and summary, note | The app or place you send it to keeps its own copy. The photo in Photos is not changed. | H |
| 106 | Viewer, Share… unavailable | nope. no longer holds this photo's file. Share it from Photos; When Sharing does not apply there. | H |
| 107a | Summary, a RAW pair while a RAW copy can't be made | Only the HEIF copy is shared. nope. can't make a RAW copy without optional details. | H |
| 107b | Share step, a RAW-only photo while a RAW copy can't be made | A RAW photo can only be shared as saved. | H |
| 108 | Share step, title and button | Share a Copy · Continue | |
| 109 | Summary, title, headings and values | Without Optional Details · In the Copy · Removed · Not in the file · What Stays in the File | H |
| 110 | Details in Each Photo, row (by the plan's decision 40) | Neutral File Names | |
| 111 | Settings, notice while a change has not arrived | The Lock Screen camera hasn't received this change. It is still using your earlier settings. · Try Again | H |
| 112 | The same, when the copy is too large | The Lock Screen camera can't receive these settings: together they are too large for iOS to pass on. It is still using your earlier settings. · Try Again | H |
| 113 | VoiceOver, when a hand-off is confirmed after a notice | The Lock Screen camera has your settings. | H |
| 114 | Settings, notice, only if the copy can't be read back (R8) | nope. sent this change to the Lock Screen camera but can't confirm that it arrived. | H |
| 115 | Honesty, What No App Can Remove | Deleting Is Not Erasing · Deleting a photo removes the file. It does not overwrite the iPhone's storage, which can keep deleted data for a time. Photivra Nope Camera can't erase storage. | H |
| 116 | Honesty, What No App Can Remove | Copies Outside the App · A copy you shared, or saved somewhere else, is held by the person, app or service that has it. Photivra Nope Camera can't reach, change or delete it. | H |
| 117 | Honesty, What No App Can Remove | Backups to a Computer · A backup of this iPhone to a Mac or PC is not encrypted unless you select Encrypt local backup. Without it, anyone who can open the computer's files can read the backup. | H |
| 118 | Honesty, What No App Can Remove | Updates to the App · An update to Photivra Nope Camera can read everything the app can read, and could add a network connection this version does not have. The app can't protect against its own updates. | H |
| 119 | Honesty, an entry on sharing (after device check 15) | Sharing from the App · Share in Photivra Nope Camera sends the file as saved, or a copy without optional details, as you choose in When Sharing. The app you send it to may rename it or add its own details. | H |
| 120 | Honesty, an entry on the Lock Screen camera (only if R8 passes) | The Lock Screen Camera's Settings · The Lock Screen camera uses a copy of your settings. Photivra Nope Camera checks that each change arrived, and Settings tells you when one has not. | H |
| 121 | Honesty, an entry on what the app leaves (after device check 16; each part only if its check passed). On an iPad the title ends "on This iPad" | What the App Leaves on This iPhone · Photivra Nope Camera keeps your settings. It adds nothing about your photos to system search or the clipboard, and removes its temporary files after each save and share. | H |

Notes on strings 25, 31 to 34, 51 and 101 to 121:

- **Numbers.** 25, 31, 31b, 32, 33, 34 and 51 keep the numbers they had in the 1.2.0 design, which now points here for them. 101 to 121 are new, numbered after the 1.2.0 design's last string (100) so that no number is used twice across the two documents.
- **Changed in the move:** 25 ("exported or shared copy" became "shared copy"; "and every photo saved to Photos" stays only if R7 shows Photos keeps the app's name). 31 (Share Without Optional Details is first, and its second sentence is new; the owner's decision of 2026-11-22). 31b (now a confirmation's text, by the plan's decision 39; as first written it was the As Saved row's text). 32 and 34 ("stored file" and the option's name follow the setting). 51 (shown in the share step and the summary; Save to Files is release 1.2.0's). 33 is unchanged.
- **Reviewed before building.** Strings 31, 32 and 33 were in the owner's first review list for issue 83 (review decision 14). They are reviewed from this table before group G starts, and again in the built app with every other string (the plan's decision 26).
- **String 33.** "And possibly to the individual phone" stays unless a comparison of the locked values across two phones of one model shows they do not differ (device check 15); with no second phone, it stays. The sensor sentences are the wording of `docs/research/privacy-claims.md`, claim 9, as on the Honesty screen.
- **String 103** repeats the sensor sentences of claim 9 word for word, so one review covers both.
- **Strings 107a and 107b** are used only if R9 does not pass the DNG copy. 107a names the copy's format ("HEIF" or "JPEG") through a catalog variant, not by joining fragments.
- **Strings 111 to 114** follow R8. 114 is used only if the app cannot read the copy back.
- **Strings 115 to 118** each wait for their claim and source (section 12). "For a time" in 115 is kept only if the source supports it.
- **Strings 119 to 121** are written last, by group K, from what the device checks recorded; the text here is the most that can be said if every check passes.
- **Names (2026-11-29).** Strings 115, 116 and 118 to 121 are written here by the naming rule of section 24: the full name once in each entry, "the app" after it and in the headings. "This iPhone" and "the iPhone's" are device variants (iPad), as the screen's other entries are.
- **"Share Clean" is not used** in the interface.

The other strings from 13 to 100 are for issue 83 and are in [release-1.2.md](release-1.2.md), section 9, with their numbers unchanged. Strings 122 to 151, for the issues added on 2026-11-22, are in section 23.

## 7. Sharing a copy, and When Sharing (issue 132)

Figure: [release-1.1/share-copy.svg](release-1.1/share-copy.svg). Moved here from [release-1.2.md](release-1.2.md), section 3, when the owner split the issue out of issue 83 on 2026-11-22, and changed the same day by the owner's decision that sharing without optional details is a setting. In 1.1.0 it works on photos saved to Photos in this session; release 1.2.0 uses the same setting, step and summary for captures kept in the app.

### 7.1 What exists

The app has no share action. The Last Photo viewer has Close, Photo Details and Open in Photos. After a save the app holds a thumbnail, a compressed preview and the details in memory; it does not hold the saved file, and it cannot read Photos. Where the file to share comes from is the plan's decision 36; this section draws the recommended option, in which the saved files of the newest photos stay in memory until the app leaves the foreground.

### 7.2 The setting

- **Decided (owner, 2026-11-22):** Settings › Privacy › **When Sharing**, with three choices: **As Saved** (the default, and what a file shared from Photos is today), **Without Optional Details**, **Ask Each Time**.
- **Place:** the third row of the Privacy group, after Sign Each Photo and before Assistant Access. The row shows the current choice as its value and opens a page with the three choices and the footer (figure, panel A). Four rows in the group in 1.1.0.
- **The footer** (string 103) says what each choice shares and the limits: a copy without optional details has no date and no signature, so it suits publishing and not a record; the sensor's noise pattern stays in the picture, in the wording already on the Honesty screen; and the setting applies to Share… in the app, not to sharing from the Photos app.
- **Search keywords:** share, sharing, send, export, details, metadata, location, strip, remove, clean, AirDrop. The search result reads "When Sharing, in Privacy".
- **Factory Defaults** sets it to As Saved. **Presets** do not store it, and applying one does not change it. No Siri or Shortcuts action changes it.
- **The Lock Screen camera** reads it from the settings copy, which section 9 makes reliable, and shows the row like the other Privacy rows. It offers Share… only if a device check shows a share sheet can be presented there; if not, there is no Share… there and the row's footer is unchanged.
- **People who update** from 1.0.0 get As Saved, and nothing changes for them until they open Share….

### 7.3 Share… in the viewer

The viewer's controls gain **Share…** (string 104) between Photo Details and Open in Photos. It acts on the photo shown. Q is not involved.

| When Sharing | What Share… does |
| --- | --- |
| As Saved | Opens the share sheet with the saved file, or both files of a RAW pair. When the file holds a location, the share says so first (string 31b); how is the plan's decision 39, drawn as a confirmation |
| Without Optional Details | Makes the copy, shows its summary (7.4), then opens the share sheet from the summary's Continue |
| Ask Each Time | Shows the share step (figure, panel B): **Share Without Optional Details** first, **As Saved** second, neither selected, and Continue unavailable until one is chosen (string 31). Then as the chosen row above |

- **The note** under the choices and on the summary says where the copy goes and that the photo in Photos is not changed (string 105).
- **The name** the copy will have is shown in the step and in the summary (string 51; section 8).
- **The share sheet** is the system's. The actions removed from it are the plan's decision 38; Copy is removed in every option, because the app has no clipboard action (issue 83, decision 4 of 2026-11-18). The sheet is not red in Night Mode, like the system keyboard; the step and the summary before it are.
- **Not available:** when the app no longer holds the photo's file, Share… is dimmed in place with the reason and a pointer to Photos (string 106). A photo that is still saving (section 3) is not in the viewer and has no Share….
- **The copy on disk:** the share sheet is handed a temporary file with complete file protection, in the app's own share folder. It is removed when the share ends or is canceled, when the app next starts, and it is never in Caches or the App Group (section 11).

### 7.4 The copy without optional details, and its summary

- **What the copy holds:** exactly the tag set of "Remove All Optional Details" for its format, with the person's Standard File Tags choice. The image data is the saved file's, byte for byte: the picture is not decoded or encoded again. The saved photo in Photos is not touched.
- **Read back before sharing.** The copy is read with the app's own reader. If anything outside that tag set is found, nothing is shared and the screen says why (string 34).
- **The summary** (figure, panel C) lists each optional detail as "Removed" only when the saved file held it, and "Not in the file" otherwise; the signature, with string 32 when the saved file was signed; the file's name; and "What Stays in the File" (string 33), which carries the sensor-pattern sentence.
- **Formats:** HEIF and JPEG. DNG only if research step R9 shows the rewrite can be verified (decided on issue 83, 2026-11-18). Until then: for a RAW pair, the copy without optional details is the HEIF or JPEG file alone and the summary says so (string 107a); for a RAW-only photo, Without Optional Details is unavailable with the reason and As Saved stays (string 107b).
- **The name "Share Without Optional Details"** replaced "Share Clean", which can be read as untraceable (review decision 8 on issue 83). It is a draft for the string review.

### 7.5 What the wording may say

- Nothing about what a share route does to a file (a new name, new dates, a smaller picture) until device check 15 records it for that route. The Honesty entry for sharing (string 119) is written after the check.
- "No date and no signature" is said of the copy, not of the photo in Photos.
- The sensor sentences are the wording of `docs/research/privacy-claims.md`, claim 9.

### 7.6 Accessibility

- VoiceOver: the row reads title, value, then the hint; on the page each choice is a button with the selected trait on the current one, and the footer is one element after them. In the share step neither option has the selected trait until chosen, and Continue is dimmed with the reason. Each summary row reads as label and value ("Location, not in the file").
- The step has no default action, so Return on a keyboard and the VoiceOver magic tap choose nothing.
- Largest text sizes: the choices and the option name "Share Without Optional Details" wrap and never truncate; the summary becomes label above value.
- Night Mode: rows `#1C0000` on black with red text, as on other settings pages. Selection is a checkmark and a trait, never color alone.
- Voice Control names match the visible labels; Switch Control and Full Keyboard Access reach every action; Escape goes back without sharing.
- The unavailable Share… is dimmed in place, not hidden, and its reason is read.

### 7.7 States and details the build needs

Added 2026-11-29 by the audit of the build groups.

- **While the copy is made.** With Without Optional Details (set, or chosen in the step), the summary screen opens at once with a progress ring and "Making the copy…" (string 239) in place of its rows, and Continue unavailable. Back cancels and removes the temporary file. A HEIF or JPEG copy is expected to take well under a second (R9 records it); the state exists so that a slow copy never shows an empty screen. VoiceOver reads the line once when the screen opens and moves to the summary's title when the rows appear.
- **The copy could not be made** (no free space, a write error), for either choice: "Not shared: the copy couldn't be made." (string 239), with the warning symbol, in the place of string 34 and with Close as the only action. Nothing is shared and the temporary file is removed. A failed read-back shows string 34 in the same place with the same Close.
- **After the share sheet closes,** finished or canceled, the viewer is shown again as it was. The app says nothing about whether the share was completed: it does not know what the receiving app did.
- **Without Optional Details is set, and the photo is RAW only while no RAW copy can be made** (string 107b; only if R9 does not pass the DNG copy): the share step is shown, as with Ask Each Time, with Share Without Optional Details unavailable and string 107b under it, and As Saved to choose. Nothing is chosen for the person: the app never shares As Saved by itself when the setting says otherwise. (Decided by the owner on 2026-11-29; plan, decision 74.)
- **As Saved, a RAW pair with a location:** the confirmation says "These files include their location." (string 238).
- **Continue, before a choice,** is dimmed with "Choose one to continue." under it (string 240), which is also its VoiceOver hint.
- **The summary's rows** are the optional details of the Details in Each Photo page, with that page's names and in its order, then Signature, then File name. A row reads "Removed" or "Not in the file" and nothing else: a detail still in the copy fails the read-back and is never listed.
- **Share… when it is unavailable:** the button stays in its place, dimmed. String 106 is shown as a line under the viewer's controls, in the place and style of the viewer's own message (section 21, string 148), for as long as the photo shown has no held file, and it is the button's VoiceOver hint. Paging to a photo whose file is held removes the line.
- **iPad:** the share sheet and the location confirmation are anchored to the Share… button. The step and the summary are sheets of the size Photo Details uses. Sideways and at the largest text sizes they scroll; Continue stays at the end of the content, not pinned over it.

## 8. File names (issue 133)

Moved here from [release-1.2.md](release-1.2.md), section 3, "File names" (review decision 7 on issue 83; decision 29 of the 1.2.0 plan for photos saved to Photos).

- **The rule.** A name the app gives a file carries the date or time only when the Date and Time detail is in that file. Otherwise the name is random. The rule reads the file as written, not the settings. So a copy without optional details never has a dated name, and with the default details no name the app gives has one.
- **A random name is new each time,** so two copies of one photo cannot be matched by their names. The two files of a RAW pair share one name with their own extensions.
- **Where a name is shown:** in the share step and the summary (string 51).
- **Photos saved to Photos** follow the same rule only if research step R7 shows that Photos keeps the name the app gives. Today the app gives none. If Photos uses its own name whatever the app gives, nothing changes for saves and the documents record what name Photos keeps.
- **Neutral File Names** is an option that makes every name random, for people who keep the date in the file but not in its name (string 25). In 1.1.0 it is drawn under Date and Time on the Details in Each Photo page; its place is the plan's decision 40. It is off by default and not stored in presets.
- **The row** is a switch with its explanation (`ExplainedToggle`): string 110 as the title and string 25 as the explanation, or string 241 when R7 shows that Photos does not keep the name the app gives. It is shown whether Date and Time is on or off. Remove All Optional Details does not change it, because it is not a detail in the file. Search keywords: name, file name, filename, random, rename; the result reads "Neutral File Names, in Details in Each Photo".
- **The patterns** are the plan's decision 41. Drawn: `8F3K2QXD.heic` for a random name, and `2026-11-22 14.03.07.heic` for a dated one.
- **Accessibility:** a random name is read letter by letter by VoiceOver, which is slow and of no use; the row's label reads "File name, random" or "File name, with the date and time" (string 242), and the name itself is available as the row's value.

## 9. The Lock Screen camera's settings copy (issue 134)

Figure: [release-1.1/settings-copy-and-cover.svg](release-1.1/settings-copy-and-cover.svg), panel A. Review finding A1 on issue 83.

### 9.1 What exists

The Lock Screen camera cannot read the app's shared settings. The app hands it a copy each time a setting changes. When that hand-off fails, or the copy is over the system's 4 KB limit, the failure is logged and nothing is shown; the Lock Screen camera goes on using the copy it had. That copy decides, among other things, which details go into a file and whether it is signed.

### 9.2 The design

- **Every change is confirmed.** After the hand-off the app reads the copy back and compares it with what it sent. That this read-back is possible, and reflects what the Lock Screen camera gets, is research step R8; the fallback is in the plan, 3.11.
- **A notice while a change has not arrived** (panel A): at the top of the Settings page the person is on and of the Settings list, an amber warning symbol, the sentence, and **Try Again** (strings 111, 112). Amber always comes with the symbol and words. It is not an alert: the person can keep changing settings.
- **Try Again** hands the copy over again. The app also tries again whenever it returns to the foreground and on each later change. When a hand-off is confirmed the notice goes, and VoiceOver says so once (string 113).
- **A copy that is too large** is the same state with its own sentence (string 112). What is sent in that case is the plan's decision 43.
- **Not on the camera screen and not in Q** in the recommended option (the plan's decision 42).
- **The Lock Screen camera itself** shows nothing about this: it cannot know that a newer copy exists. With no copy at all it uses the first-launch settings: every optional detail removed, signing off, When Sharing on As Saved, Shutter Sound off.
- **What the wording may say:** "hasn't received this change" only when the read-back showed it; if R8 shows the app cannot read the copy back, string 114 replaces it for the cases that cannot be confirmed.

### 9.3 The states, one by one

The state is the plan's `LockScreenCopyStatus`. The notice is drawn from it and holds no rule of its own.

| State | When | What Settings shows | VoiceOver |
| --- | --- | --- | --- |
| Current | The last hand-off was read back and matched; also before any change in this launch | Nothing | Nothing |
| Checking | A hand-off or its read-back is running | Nothing new: no notice appears for it, and a notice that is already shown stays as it is | Nothing |
| Not received: failed | The hand-off threw, the read-back differed, or the read-back returned nothing | The notice with string 111 and **Try Again** | The notice, once (9.4) |
| Not received: too large | The copy is over the system's limit, so nothing was sent (decision 43) | The notice with string 112 and **Try Again** | The notice, once |
| Trying again | **Try Again** was tapped and its hand-off is running | The same notice; the button is disabled and reads "Trying…" (string 191), with the system's small progress ring in place of no symbol | "Trying…" is the button's label while it is disabled |
| Still not received | The retry ended as "not received" | The notice as before, the button back to **Try Again** | String 193, once for each retry the person made |
| Confirmed after a notice | A hand-off is read back and matches while a notice is shown | The notice goes | String 113, once |

- **Where it sits.** The notice is pinned under the navigation bar of the Settings list and of every pushed page, and above the search results while a search is typed. It is one top inset on the Settings navigation stack, so the page scrolls beneath it and no page's own file is edited. It is not dismissible: it goes only when a hand-off is confirmed.
- **Its size.** It is as wide as the page's rows, with their side margins. It takes at most half of the height under the bar. When the sentence and the button need more than that (the largest text sizes, an iPhone in landscape), the sentence scrolls inside the notice and the button stays in view under it, so at least one Settings row can always be reached.
- **Its look.** The row fill of Settings, the warning chip's outline (`NopeSize.warningOutline`) and the triangle (`exclamationmark.triangle`) in the warning color (`NopeColor.warning`), the sentence in the primary text color, and **Try Again** as the app's capsule button, at least 44 pt high. No color is written in the view: on a theme other than Standard the triangle is drawn as section 13.3's filled warning chip. In Night Mode the outline, the triangle, the sentence and the button are Night Mode's red on black.
- **Appearing and going.** It fades in and out with the standard short animation; with Reduce Motion it appears and goes at once. It never slides the page.
- **iPad.** The same notice at the top of the Settings popover, and of the Night Mode sheet. **Right to left:** the triangle leads on the right, the text is right-aligned, and the triangle is not mirrored.
- **Two changes in a row.** A hand-off that is still running when the next change comes is replaced by one for the newest settings; the state is worked out only from the newest.
- **If the copy cannot be read back (R8 fails).** A hand-off that threw and a copy that is too large still show the notice, with strings 111 and 112, because the app knows the copy did not go. A hand-off that returned without an error shows nothing in Settings: string 114 is then not a notice, because it would follow every change; its sentence is used in the Honesty entry and `docs/PRIVACY.md` in place of string 120. This placement waits for R8 and is listed for the owner with it.
- **Help.** The manual adds a Learn More link under the sentence, which opens the topic `lock-screen-settings` ([manual-1.1.md](manual-1.1.md), 5.3). It is added by the manual's group, not by this one; the notice's layout leaves the line for it between the sentence and the button.

### 9.4 Accessibility

- The notice is one element with the warning's label first ("Warning. The Lock Screen camera hasn't received this change…"), followed by the Try Again button. It is announced once when it appears, at low priority, and not again on each page.
- **Try Again** has the hint of string 192. While its hand-off runs it is disabled and its label is "Trying…". If the retry does not get through, VoiceOver says string 193 once; if it does, string 113.
- Largest text: the sentence wraps above the button, and scrolls inside the notice when it would take more than half the height (9.3). Night Mode: red on black, with the symbol; Differentiate Without Color: the symbol and the words carry it. Increase Contrast: nothing in the notice is dimmed, and the disabled "Trying…" button keeps the contrast rule of section 18.
- Voice Control: "Try Again". Switch Control and the keyboard reach it first on the page.
- The audits run on the notice in each state of 9.3 that shows it: light, dark and Night Mode, the largest text size in portrait and landscape, right to left, and the iPad popover.

### 9.5 Build notes

- **The debug argument** `-NopeSimulatedHandOff <value>` (Debug builds only) replaces the system hand-off, so the UI tests can reach each state: `succeeds`; `fails` (every hand-off throws); `failsOnce` (the first throws and later ones succeed, for Try Again and for the retry on return to the foreground); `tooLarge`; `differs` (the read-back is not what was sent); `empty` (the read-back returns nothing); `slow` (a hand-off takes three seconds, for the "Trying…" state). With the argument present, a settings change in a UI test runs the hand-off code, which UI tests otherwise skip.
- **Strings:** 111 to 114, 120, and 191 to 193 (section 39.1).

## 10. The privacy cover (issue 136)

Figure: [release-1.1/settings-copy-and-cover.svg](release-1.1/settings-copy-and-cover.svg), panel B.

### 10.1 What exists

When the app stops being the active app, iOS keeps a picture of its last screen for the app switcher. Three screens cover themselves for that moment: the viewer (plain black), Photo Details (the system background) and the comparison view. The camera screen does not, so the viewfinder's last frame, the Last Photo thumbnail and, with section 3, a photo's early preview can be in that picture.

### 10.2 The design

- **One cover for every screen that can show a photo or its details:** the camera screen, the viewer, Photo Details, the comparison view, and the share step and summary of section 7. It replaces the three covers that exist.
- **The look** (the plan's decision 44; drawn as recommended): the app's black with its mark in the middle, as on the launch screen (`LAUNCH-SCREEN.md`), so the app switcher shows what a start shows. In Night Mode the mark is red. No text.
- **When:** whenever the scene is not active: in the app switcher, with Control Center or the notification list pulled over the app, and under a system alert. It goes as soon as the app is active again, with no animation, so nothing of the screen shows through a fade.
- **The viewfinder** is covered too in the recommended option (the plan's decision 45). The camera keeps running under the cover, and a running series continues; the cover is only drawn.
- **Sheets the system draws** (the share sheet, a confirmation) are above the app's views. Whether the cover hides them in the snapshot is research step R10. If it does not: the share sheet gets a neutral header (the app's icon and a count, no picture), and an open sheet is dismissed when the app stops being active.
- **iPad:** in Split View and Stage Manager a window can be visible without being the active one. R10 records when the cover shows there, and the design follows what it finds: the cover must be in the snapshot, and should not hide the camera while the person is using it beside another app.
- **The Lock Screen camera** gets the same cover.
- **Not covered:** Settings pages, which show no photo. Their notice and values are not photo content.
- **The mark and the colors.** The mark is the launch screen's own asset at the launch screen's size, centered in the window in every orientation and at every iPad window size; nothing else is drawn, so no text size applies. The cover does not follow the Appearance theme (section 13): it is black with the mark under every theme, as the launch screen is. Its colors are design tokens, not literals.
- **The app's own sheets over the camera** (Settings, Q, Pro Tools, Appearance, Help) show no photo and get no cover of their own; the camera behind them is covered by the camera screen's cover. A sheet that shows the live picture or a photo gets the same cover: Photo Details and the share step and summary, listed above, and the Light Meter sheet (section 36), if it is built, by group LM.
- **"Camera paused"** (section 37.3), if it is built, is under the camera screen's cover like the rest of the camera screen.

### 10.3 Accessibility

- The cover is hidden from assistive technologies and announces nothing (the plan's decision 46). It appears only while the app is not the one in use.
- When the app is active again, VoiceOver focus is where it was.
- Reduce Motion: the cover has no animation in either setting.
- Night Mode: no pixel of the cover is anything but black or red.

## 11. Leaving less behind (issue 135)

No screen changes. The plan, section 3.12, lists each place the issue names (system search, Siri suggestions, the clipboard, temporary files, logs, error messages, saved scene state, Handoff), what the code does today, the guard that is added and the check that proves it.

What the interface gains is one Honesty entry (string 121) and matching text in `docs/PRIVACY.md`. Both are written after device check 16, and name only what that check and the automated checks showed. A place that could not be checked is left out of the sentence, not described as clean.

Three things the builder would otherwise have to choose:

- **The entry's title follows the device:** "on This iPhone" on an iPhone and "on This iPad" on an iPad, as the app's other device-named sentences do (string 121).
- **The container scan** is a Debug-only screen, opened with the launch argument `-NopeContainerScan`. It is a plain list for the UI tests, not a design: one row for each file found, with its path inside the container as the row's label, and the single row "Nothing left behind" when the list is empty. It is not reachable from the interface and is not in Release builds.
- **What is checked in which wave.** The sweep, the scan, and the scan after saves in each format and after a failed save are built and tested by this group in wave 1. The share sheet and its folder do not exist until group G's wave: the scan after a share and after a canceled share, and the test that the share sheet does not offer Copy, are added then to the same test file (the plan, 3.12).

## 12. Limits on the Honesty screen (issue 137)

The limits that issue 83's design listed for the Honesty screen, and that hold without the app's own store. Each is a title and one short paragraph, drawn in the screen's last section, "What No App Can Remove", after the two entries there (the plan's decision 47).

| String | Entry | Says | Source to record before it ships |
| --- | --- | --- | --- |
| (exists) | The Sensor's Noise Pattern | Unchanged: the verified wording of claim 9 | Claim 9 |
| 115 | Deleting Is Not Erasing | Deleting a photo removes the file; it does not overwrite the iPhone's storage | Apple Platform Security, on how files are deleted on flash storage; to be read and cited as a new claim |
| 116 | Copies Outside the App | A copy shared or saved elsewhere is held by whoever has it; the app cannot reach it | Follows from add-only access (claim on the photo library) and from the app having no network code |
| 117 | Backups to a Computer | A backup to a Mac or PC is not encrypted unless Encrypt local backup is selected | Apple, "About encrypted backups on your iPhone, iPad, or iPod touch" (source H13 in [release-1.2.md](release-1.2.md), 10.9) |
| 118 | Updates to the App | An update can read what the app can read and could add a network connection; the app cannot protect against its own updates | The hardening research's addendum on issue 83; pairs with the existing entry This Build and the Source (claim 15) |

Rules:

- **Each sentence is checked for accuracy and gets a numbered claim** in `docs/research/privacy-claims.md` with its source and the date read. A sentence whose source does not support it is cut back or left out.
- **No advice and no promise.** Each entry states a limit. The words "safe", "secure" and "guarantee" are not used.
- **Release 1.2.0 adds to these** for captures kept in the app (the lock, backups of the store, Advanced Data Protection, the High-Risk Checklist link); it does not rewrite them.
- Search finds the entries by "delete", "erase", "backup", "update" and "shared".
- Accessibility: the entries are the existing `HonestyStatement` pattern: a heading and a paragraph, one VoiceOver element each, wrapping at every text size.

### 12.1 What each Honesty string waits for

Group K is last and writes only what the checks have shown (plan, 5.4b). This table names, for every string marked H in sections 6, 23, 38 and 39, the result it waits for. A string ships as drafted only when that result supports it; otherwise it is cut back to what was shown, or left out. "Named before" says whether this document named the result before the audit of 2026-11-29. The rows that say "no" or "partly" were filled in by the audit from the plan's sections 4 and 7, and are confirmed by the design lead.

| Strings | Built by | Waits for | Named before |
| --- | --- | --- | --- |
| 2, 3, 3b, 5, 6 | C (6: K's screen, C's entry) | R2 (device check 1), then device check 2. String 3 only if the ringer and volume sentence is confirmed there; otherwise 3b | Partly: "if confirmed on a device", without the check |
| 8 to 12 | D (12 with E) | R3 (device check 3) and device check 4, with the unit tests of each save state | No |
| 25, 51 | G | R7 (device check 13) | Yes |
| 31, 31b, 32, 34, 105, 109 | G | The read-back test of the copy, and device check 15 | No (31 and 32 named a review, not a check) |
| 33, 103 | G | Claim 9, word for word; device check 15 for "and possibly to the individual phone" | Yes |
| 106 | G | The unit tests of `SessionPhotos` (the file is no longer held). No device check | No |
| 107a, 107b | G | R9 | Yes |
| 111 to 114, 120 | H (120: K) | R8 (device check 14) | Yes |
| 115 to 118 | K | Each its claim and source (the table above), decision 26, and device check 18 | Yes |
| 119 | K | Device check 15 | Yes |
| 121 | K | Device check 16, part by part | Yes |
| 127 | T2 | The metadata tests unchanged with each theme applied, and device check 20 | No |
| 130 to 133 | M (132: K) | Claim 22 (what a signature covers) and the 1.0.0 explanation they restate; decision 26. No device check: the sentences claim no more than the 1.0.0 text | No |
| 136, 139 | M | Device check 22 (App Privacy Report after both links) | No |
| 136b | M | The support page's sentence, by the site check that compares the two | Partly |
| 145 to 147 | L (147: K) | R11, decision 52 and device check 19 | 146 and 147 yes; 145 no |
| 148 | O | The simulated failure test, and device check 24 | No |
| 149, 150 | P | R3 for the margin, and device check 24 | Partly: section 21 names R3 |
| 151 | P | Device check 23 | Yes |
| 156, 164, 165, 166, 254 | V | Device check 29 for the results and reasons; device check 30 for the count and the summary | No |
| 168, 250 | V (the phone's card: SE) | Device check 30 | No: 26.5 named it for the grace period only |
| 171 | SE | The unit tests that a hidden mode still runs from Siri, Shortcuts and the watch, and device check 36 | Partly: "checked against the build" |
| 176 | K | A new numbered claim for the App Store's totals, with Apple's page and the date read, and the site check against the policy | No claim was named |
| 180, 182, 189 | LM (189: K) | R16 (device check 33) | Yes |
| 190 | CP | R15 (device check 28), and only if the pause is built | Yes |
| 255 | K | Issue 197: a unit test that an Astro frame is saved in exactly the chosen formats. The wording was approved by the owner on 2026-11-29; it is read in the built app with the rest (decision 26) | New |

Strings 184 to 188 are withdrawn (section 38) and wait for nothing.

## 13. Appearance themes (issue 138)

Figures: [release-1.1/themes-overview.svg](release-1.1/themes-overview.svg) (every theme on the camera), [release-1.1/appearance-sheet.svg](release-1.1/appearance-sheet.svg) (the tile and the sheet, panels A to F), and one file for each theme with the camera, Q, Settings and the viewer: [Standard](release-1.1/theme-standard.svg), [Hot Pink](release-1.1/theme-hot-pink.svg), [Green](release-1.1/theme-green.svg), [Red](release-1.1/theme-red.svg), [Blue](release-1.1/theme-blue.svg), [Orange](release-1.1/theme-orange.svg), [Purple and Yellow](release-1.1/theme-purple-and-yellow.svg), [White](release-1.1/theme-white.svg), [Gray](release-1.1/theme-gray.svg).

### 13.1 Decided

Decided by the owner on 2026-11-22, and taken as fixed:

- **Exactly two colors make a theme:** the background (black today), and one color for text and buttons, which replaces both today's white and today's aqua accent. Nothing else can be chosen.
- **The themes provided:** Standard (today's look, and the default), hot pink, earth-tone green, red, blue, orange, purple and yellow, white (a white background with dark text) and gray (a neutral gray background). The text and button color may be black, dark gray or white where a theme needs it.
- **Custom colors** are allowed. They are not checked for contrast, and the app shows no note about readability. Every provided theme must pass the app's contrast rule: 7:1, measured with `MeasuredContrast`.
- **Night Mode is not affected** in any way.
- **The theme and the custom colors are saved with presets.**
- **The entry point is a new fixed tile, last in Q,** that opens a sheet. Q's rule holds: tiles are fixed and opened from the Q button; no tile is edited in place, reordered or swiped.

### 13.2 What exists

Every color in the interface comes from `NopeColor` in `DesignTokens.swift` ([tokens.md](tokens.md)): black for the background, white for text and for a selected control, grays between them (`controlFill` `#333333`, `labelSecondary` `#AEAEB2`, `stripIdle` `#D1D1D6`), and aqua (`fact`, `#40C8E0`) for verified facts and, through `tint`, for links, switches and check marks. Settings pages are the system's dark appearance: rows `#1C1C1E` on black. Night Mode multiplies everything by pure red (`NightModeStyle`). The app has no light appearance and no color setting.

### 13.3 The two colors, and what is worked out from them

A theme is a background **B** and a text-and-buttons color **F**. Every other color of the interface is worked out from the two by one pure function, so there is nothing else to choose:

| Today | In a theme | Rule |
| --- | --- | --- |
| Black: the camera's rows, the viewer, pages | B | |
| White: text, symbols, the shutter, a selected control's fill | F | A selected control is filled with F and its label is B, as white and black are today |
| Aqua: links, switches, check marks, the RAW and Signed marks | F | Standard is the one question: decision 49 |
| Rows of settings pages (`#1C1C1E`), the fill of buttons (`#333333`), panels over the picture | B stepped away from F | So text on them keeps its contrast: lighter under dark text, darker under light text. A background with no room to step away (black under light text, white under dark text) steps toward F, which is what the app does today |
| Secondary text (`#AEAEB2`), idle drive words (`#D1D1D6`) | F mixed toward B | By the share today's grays have (0.69 and 0.83), raised until secondary text keeps 4.5:1 on everything it is drawn on: the background, rows, button fills, and the backing over the picture (the panel at 90% over white and over black) |
| Separators and outlines | F mixed into the row color, by a share of 0.12 (13.12) | Outlines added by Increase Contrast are the secondary text color, as in 1.0.0 (13.12) |

The shares and the stepping rule are in the build notes (13.9). With Standard's two colors the function returns today's values exactly, and a unit test holds every token to its 1.0.0 color.

**What a theme never changes:**

- **The picture.** The viewfinder, the Last Photo thumbnail, the photo in the viewer and in Compare are never tinted, in any theme. The guides drawn on the picture itself (grid, level, focus square, histogram, zebras, focus peaking's magenta) stay as they are; controls that sit on the picture with a backing (pills, readouts, the Q panel) follow the theme.
- **Warnings and Stop.** Amber still means a warning and red still means Stop, always with a symbol and words. On Standard they are drawn as today. On any other theme, amber text on the theme's background could not be relied on (amber on orange, on pink, on white), so the same mark is drawn as a filled chip: amber with black words, or red with black words, with a 1.5 pt outline in F. The colors inside the chip are fixed, so it reads the same on any background, including custom ones.
- **Night Mode.** While Night Mode is on, the app draws with Standard's colors under the red multiply, exactly as 1.0.0 does, whatever theme is chosen. The theme returns when Night Mode goes off.
- **What iOS draws:** the launch screen (black with the mark, as it is fixed in the app's bundle), the privacy cover of section 10 (the same look, so the app switcher still shows what a start shows), menus, alerts, the share sheet, the color picker, the keyboard, the Live Activity, the controls in Control Center and the Apple Watch app. System sheets and the keyboard take the light or the dark appearance, whichever suits the background: light when the text color is the darker of the two.
- **Photos.** No theme changes how a photo is captured, developed, signed or saved. The sheet says so (string 127).

### 13.4 The themes provided

The recommended variant of each, as drawn. Ratios are calculated with the WCAG 2.2 formula; the UI tests measure them on screen (13.8). "Text on buttons" is text on an unselected button's fill. The secondary share is how far secondary text is from B toward F; "least anywhere" counts button fills and the backing over a white or a black picture as well.

| Theme | Background | Text and buttons | Text on background | Text on rows | Text on buttons | Secondary text: share | Secondary text (least on background and rows) | Secondary text (least anywhere) |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Standard | `#000000` | `#FFFFFF` (accent `#40C8E0`, decision 49) | 21.00:1 | 17.04:1 | 12.63:1 | 0.69 | 7.86:1 | 5.83:1 |
| Hot Pink | `#FF69B4` | `#000000` | 7.93:1 | 10.47:1 | 12.79:1 | 0.69 | 4.94:1 | 4.61:1 |
| Green | `#46552C` | `#FFFFFF` | 8.09:1 | 11.69:1 | 14.85:1 | 0.71 | 5.04:1 | 4.57:1 |
| Red | `#A3120F` | `#FFFFFF` | 7.92:1 | 11.81:1 | 14.99:1 | 0.71 | 4.54:1 | 4.54:1 |
| Blue | `#0B3C8C` | `#FFFFFF` | 10.30:1 | 13.84:1 | 16.38:1 | 0.69 | 5.76:1 | 5.09:1 |
| Orange | `#FF8A1F` | `#000000` | 8.91:1 | 11.41:1 | 13.54:1 | 0.69 | 5.29:1 | 4.86:1 |
| Purple and Yellow | `#3F2378` | `#FFD60A` | 8.63:1 | 10.89:1 | 12.26:1 | 0.75 | 5.43:1 | 4.59:1 |
| White | `#FFFFFF` | `#1C1C1E` | 17.01:1 | 13.63:1 | 11.25:1 | 0.73 | 5.60:1 | 4.62:1 |
| Gray | `#4A4A4A` | `#FFFFFF` | 8.86:1 | 12.45:1 | 15.33:1 | 0.69 | 5.24:1 | 4.62:1 |

The rule each provided theme must pass, as a unit test on the values and as a measured UI test: text and symbols in F at least 7:1 on the background and on rows; at least 4.5:1 on a button's fill; secondary text at least 4.5:1; a selected control's label at least 7:1 on its fill.

How the list was read, and what else is drawn (decision 50):

- **The color is the background.** The owner's list names white and gray by their backgrounds and allows the text to be black, dark gray or white "where a theme needs it", so each color theme is drawn with the color as its background and a neutral text color. The shade is the brightest or deepest that passes 7:1 with black or with white: hot pink cannot pass with white text and stays hot, so it has black text; red has to be a deep red to carry white text.
- **"Purple and yellow" is drawn as one theme:** a purple background with yellow text and buttons, the one provided theme whose text is a color. Its file also draws Purple and Yellow as two separate themes, in case that was meant.
- **Each color theme's file draws an alternate:** black background with the color as text and buttons. These pass too (7.13:1 or more on rows), but they look like Night Mode in another color, and the red one sits close to Night Mode itself. They are not recommended.
- **Gray:** a mid gray (18% gray, `#777777`) cannot reach 7:1 with black or with white text (4.7:1 and 4.5:1), so a neutral gray theme has to be darker or lighter than that. Drawn: dark gray with white text (recommended, it keeps a dark interface), and light gray `#A6A6A6` with black text as the alternate.
- **White:** dark gray text `#1C1C1E` is drawn; black text is the alternate.
- **Standard** has three drawings: [theme-standard.svg](release-1.1/theme-standard.svg) and decision 49.

A photographer's note, for the owner's choice and not for the interface: a bright or saturated surround changes how the brightness and the colors of the picture beside it are judged. Standard stays the default; the themes are a person's own choice.

### 13.5 The tile and the sheet

Figure: [release-1.1/appearance-sheet.svg](release-1.1/appearance-sheet.svg).

- **The tile.** One new tile, **Appearance** (string 122), symbol `paintpalette`, after Presets: always the last tile. Its value is the theme's name. It is a button tile, like Presets: a tap closes Q and opens the sheet. It cannot be moved, removed or edited, and it has no long-press, drag or swipe action, like every other tile. In full auto on a device with every feature Q has fourteen tiles, still in five rows. At accessibility text sizes, where Q is a list, Appearance is its last row. In the Lock Screen camera the theme applies (it is in the settings copy of section 9) and the tile is left out, as tiles a device cannot offer are: the look is changed in the app.
- **The sheet,** titled Appearance, with Done.
  - **Themes:** ten tiles in two columns (one column at accessibility text sizes): the nine provided themes and Custom. Each tile is drawn in its own two colors, with its name in its own text color, so the list reads the same whatever colors the app has at the moment. A tap applies the theme at once; the camera behind the sheet and the sheet itself change with it. The current theme has a check mark, a 3 pt outline and the selected trait.
  - **Custom Colors:** two rows, **Background** and **Text and Buttons** (string 126), each a system color picker without an opacity control. Choosing a color in either selects Custom. The two colors are kept when another theme is chosen, so Custom can be returned to.
  - **The footer** (string 127) says that themes change the app's colors only, that photos are not changed, that Night Mode keeps its own colors, and that presets save the theme.
  - **While Night Mode is on** the sheet is red on black like every other sheet, and its first footer line says the theme shows when Night Mode is off (string 128). A theme can still be chosen.
- **Custom colors are not checked,** as decided: no contrast test, no warning, no note. They pass through the same function as the provided themes, so rows, fills and secondary text are still worked out from them. What stays readable whatever two colors are chosen, by construction and without any note: the theme tiles in the sheet (each drawn in its own colors), warnings and Stop (filled chips with fixed colors), and Night Mode, which can be turned on from Control Center.
- **Presets** store the theme, or the two custom colors, with their other values; applying a preset applies its look. A preset saved before 1.1.0 holds no theme and leaves the look as it is. **Factory Defaults** returns to Standard and resets the custom colors to Standard's two. People who update from 1.0.0 have Standard.
- **Not in Settings.** The tile is the entry point, as decided. Settings search does not list it in 1.1.0; the how-to guide's page on Q names it.
- Every state of the tile and the sheet, with the measures and the VoiceOver words, is in 13.10; the filled marks are in 13.11.

### 13.6 Standard: white and aqua

Today Standard has two foreground colors. The figure draws the three ways to settle that; the choice is decision 49.

- **(a) Recommended: Standard keeps today's look.** White for text and buttons, aqua for the accent. It is the one theme with a separate accent; every other theme, and Custom, has one color for both. Nothing changes for people who update, and the screen set of 1.0.0 stays true.
- **(b) White replaces aqua.** Links, switches, check marks and the Signed mark become white. A verified fact is still told by its seal and its words, which is already the rule (never color alone).
- **(c) Aqua replaces white.** All text and every button is aqua, 10.56:1 on black.

### 13.7 Accessibility

- **Contrast:** the provided themes by the rule of 13.4. Custom colors are the person's own choice and are not checked (decided).
- **Never color alone:** unchanged. Selection is a fill with a check mark or the selected trait; warnings keep their triangle and words; a signed photo keeps its seal and the word.
- **Increase Contrast:** every unselected control gets its outline, in the secondary text color, as in 1.0.0. **Reduce Transparency:** panels over the picture are solid. **Smart Invert:** the picture stays excluded, as today. **Differentiate Without Color:** nothing depends on the theme's colors.
- **VoiceOver:** the tile reads "Appearance, Standard, button" with the hint "Opens Appearance." (string 129). In the sheet each theme is a button with its name and the selected trait on the current one; the color rows are the system's pickers with their labels. Labels do not change with the theme.
- **Dynamic Type, right to left, Voice Control, Switch Control, Full Keyboard Access:** the sheet is a standard sheet with standard controls; theme tiles are at least 44 pt tall and wrap their names.
- **The store's accessibility statements.** Before 1.1.0 is described as supporting Sufficient Contrast and Dark Interface, Apple's criteria for those labels are read again and cited, because the app will offer a light theme and unchecked custom colors. What the label says is the owner's to decide; nothing in it is changed without the owner.

### 13.8 Tests

In the plan, section 3.16. In short: unit tests on the palette function (every provided theme against the rule; Standard equal to today's tokens; Night Mode resolving to Standard), storage, presets and the settings copy; UI tests that measure text with `MeasuredContrast` on the camera, Q, Settings and the viewer in every provided theme, that the picture's pixels are the same in every theme, and that Night Mode over a White theme has no non-red pixel; and the Q tests, extended to assert that Appearance is last and that no tile has an edit, reorder or swipe action.

### 13.9 Build notes

- `NopeCore`: new `NopeTheme.swift` (the two colors as 8-bit sRGB values, the provided themes, and the pure function from two colors to the full palette; `Foundation` only). Shares: rows 0.30 and button fills 0.50 toward the extreme away from F, panels 0.15, when that step is at least 1.12:1 from the background; otherwise 0.11, 0.20 and 0.06 toward F (today's `#1C1C1E`, `#333333` and the panel backing). Secondary text 0.69 of the way from B to F, raised in steps of 0.01 until it keeps 4.5:1 on the background, rows, button fills and the panel at 90% over white and over black (Green and Red 0.71, White 0.73, Purple and Yellow 0.75, the others 0.69); idle words 0.83 or the secondary share, whichever is higher.
- `NopeUI`: `NopeColor`'s constants become values read from the current theme, so call sites do not change; a sweep removes the color literals that bypass the tokens. This part is built first and changes nothing on screen (the plan, group T1).
- A color chosen outside sRGB is clamped to sRGB when stored.
- [tokens.md](tokens.md): the color table gains the theme column; the rule "no yellow" becomes "no yellow as a status color".

### 13.10 The tile and the sheet, state by state

Added by the audit of 2026-11-29, so that group T2 builds no state from its own judgment. Figure: [release-1.1/appearance-sheet.svg](release-1.1/appearance-sheet.svg), panels A to F. Two points were decided by the owner on 2026-11-29 (plan, decisions 69 and 70): the tile shows no value text, and the color rows are unavailable in Night Mode.

**The tile in Q**

- Name "Appearance" (string 122), symbol `paintpalette`. It is a button tile and is never drawn as on (it has no filled state), like Presets. It is never disabled: changing the colors does not touch the camera, so it works during a countdown, a burst, a series and an Astro run.
- A tap closes Q and opens the sheet, by the same path as the Presets tile (`CameraControlContext` gains `showsAppearance` beside `showsPresets`; the sheet is presented from `CameraReadyView.swift` beside the Presets sheet).
- **Its value, and the tile's height.** The value is the chosen theme's name (string 124), "Custom" for custom colors, and stays the chosen theme's name while Night Mode is on. Issue 167 (section 33) makes every tile of Q the same height at the default text size, and a row of Q is as tall as its tallest tile. A value that does not fit beside the symbol puts the symbol above it and makes the tile a line taller, as "None Saved" does today; "Purple and Yellow" cannot fit beside a symbol in a third of the panel, and "Standard" may not. **Decided by the owner on 2026-11-29 (plan, decision 69): the tile shows its symbol and its name, and no value text,** as the Compare tile does (panel A). VoiceOver still reads the theme as the tile's value ("Appearance, Standard, button"). Every tile keeps one height in every theme, and issue 167's test holds for all ten values. The alternative, the theme's name shown in the tile, was not chosen: the last row of Q would be taller in the themes whose names do not fit.
- VoiceOver: "Appearance, Standard, button", hint "Opens Appearance." (string 129). Voice Control: "Appearance". At the accessibility text sizes, where Q is a list, it is the last row and shows its value at the trailing side, as the other rows do.
- Not shown in the Lock Screen camera, where the theme itself applies (13.5).

**The sheet: how it is presented**

- Presented as the Presets sheet is: a sheet at full height on iPhone (`presentationDetents([.large])`), a page sheet on iPad with the camera visible around it, an opaque background, and the Night Mode style when Night Mode is on. Title "Appearance", inline. "Done" (string 123) at the trailing side of the bar closes it; so do a swipe down, Escape on a keyboard and VoiceOver's scrub. There is no Cancel: a choice is applied and stored at once, and Done only closes.
- Opening or closing the sheet changes nothing by itself.
- **A choice never closes the sheet, moves its scrolling or moves VoiceOver's focus.** The whole interface is redrawn in the new colors without rebuilding the screen: the open sheet, clean view, an open dial and the camera session all stay as they were (13.12, the first item). The colors change at once, without an animation, so Reduce Motion needs nothing.

**The theme tiles**

- Two columns of equal width with `NopeSpace.s` (12 pt) between tiles and between rows; one column at the accessibility text sizes (panel F). Order, reading across from the leading side: Standard, Hot Pink; Green, Red; Blue, Orange; Purple and Yellow, White; Gray, Custom. Right to left the columns mirror: Standard is at the top right.
- A tile is at least 60 pt tall, with a `NopeRadius.small` corner. Its fill is the theme's background. Its name is in the theme's text color, `NopeFont.tileValue`, at the leading side with `NopeSpace.s` padding, and wraps between words ("Purple and" / "Yellow"), growing the tile and its row; it is never cut or scaled. A tile has a 1 pt outline in its own two colors mixed half and half, so that a tile is bounded even where its background equals the sheet's.
- **The current theme** has a 3 pt outline in its own text color, drawn 3 pt outside the tile, a 22 pt disc in its text color at the trailing side holding a check mark in its background color, and the selected trait. With Increase Contrast every tile's 1 pt outline is 2 pt and in the tile's own text color.
- **The Custom tile** is the one tile whose two colors can be anything, so it does not rely on them. Its fill is the custom background. Its name is drawn in black or white, whichever has more contrast with that background (always at least 4.58:1, by arithmetic; nothing is checked, refused or noted). At the trailing side it has a 22 pt disc in the custom text color with a 1 pt ring in the name's color, so the second color shows even when the two are alike; when Custom is the current theme the check mark is drawn on that disc, in black or white by the same rule, and the 3 pt outline is in the name's color.
- A tap on a theme applies it at once and stores it. A tap on the current theme does nothing. A tap on Custom applies the two stored custom colors; before any color has been chosen they are Standard's two, so Custom then looks like Standard without the aqua accent.
- VoiceOver: each tile is a button, its label the theme's name, with the selected trait on the current one; no hint. The two headings (string 125) are headers. The names do not change with the theme. Voice Control uses the names. The order is the reading order above.

**The Custom Colors rows**

- Two rows, "Background" and "Text and Buttons" (string 126), each the system's `ColorPicker` with `supportsOpacity: false`; the row's well shows the stored color.
- Opening a picker changes nothing. Choosing a color stores it (clamped to 8-bit sRGB), selects Custom and applies it while the picker is still open, so the person sees the result as they choose. The other color keeps its stored value.
- Choosing a provided theme keeps both custom colors, so Custom can be returned to. Nothing in the sheet resets them: Factory Defaults does (13.5).
- VoiceOver reads each row as the system's color control with its label; the picker is the system's and keeps the system's look and accessibility.
- **While Night Mode is on** a color cannot be judged (everything is shown in red) and the system's picker is not red. **Decided by the owner on 2026-11-29 (plan, decision 70): the two rows are unavailable while Night Mode is on** (panel D). They have the not-enabled trait and the disabled look of section 18.1, and a line under them gives the reason: "Turn off Night Mode to choose custom colors." (string 210). The Custom tile can still be chosen. The system's picker is never opened from Night Mode.

**Custom colors that are hard to read** (panel E)

- Decided: custom colors are not checked and the app shows no note. Any two colors are accepted, the same color twice included, and the app never changes or refuses them.
- What stays readable whatever was chosen, by construction: the ten tiles of the sheet (the nine provided themes in their own colors; Custom's name in black or white); the filled warning and Stop marks (13.11); Night Mode, from Control Center or the Lock Screen control, which draws with its own colors; and everything iOS draws.
- The way back needs no reading: the Q button and Appearance, the last tile, are where they always are, and one tap on a provided theme restores a readable app. VoiceOver, Voice Control and Switch Control are not affected by any colors.
- The rest of the sheet (its title, Done, the headings, the row labels, the footer) follows the theme like every other screen and may be unreadable in that state; the sheet can still be closed by a swipe down.

**While Night Mode is on** (panel D)

- The sheet is red on black, like every sheet. The tiles are drawn under the same red multiply, so each shows as shades of red; their names, the outline and the check mark tell them apart, not their colors.
- The first footer line is string 128, then string 127. A theme can be chosen: it is stored, the selection mark moves, and nothing else on screen changes until Night Mode goes off. The tile in Q names the chosen theme.

**Largest text, right to left, iPad**

- At the accessibility text sizes: one column of tiles in the same order, each as tall as its name needs; the color rows wrap their labels above the well where they must; the footer wraps. Nothing is cut (panel F).
- Right to left: the columns, the check disc, the color wells and Done mirror; the theme names are text and follow the language.
- iPad: the same sheet, centered; the camera around it changes with each choice. In the camera's column layout nothing differs.

**Presets, Factory Defaults and Siri**

- The presets list shows a preset's name only, as in 1.0.0; no row names a theme. The sentence that says what a preset holds gains the colors (string 212). Applying a preset that holds a look applies it at once, and Undo returns the look with every other setting. While Night Mode is on the look is stored and shows when Night Mode goes off, like a choice in the sheet.
- A preset saved in 1.0.0 holds no look and leaves the current one. Factory Defaults returns to Standard and sets both custom colors to Standard's two.
- Applying a preset from Siri or Shortcuts applies its look; there is no action that sets a theme by itself (13.5).

**The guide.** The Q and Settings page names the tile in one sentence (string 211), which replaces the page's text as a whole string.

### 13.11 The filled warning and Stop marks, in full

13.3 says that on any theme other than Standard a warning or Stop is drawn as a filled chip. The values and the places, for the build:

| Part | Value | Contrast |
| --- | --- | --- |
| Warning fill | `#FF9F0A` (the amber Standard draws on black, as a fixed sRGB value, so that it does not change with the light appearance) | |
| Stop fill | `#FF7169` (today's `NopeColor.destructive`) | |
| Words and symbol on either | `#000000` | 10.22:1 on the amber, 7.82:1 on the red |
| Outline | 1.5 pt (`NopeSize.warningOutline`) in the theme's text color | Decoration: the words inside do not depend on it |

- **A warning with its own shape** (the warning pill of `CameraWarnings.swift`, the message about a photo that was not saved, the format chip's warning state): the shape is filled with the warning fill, and its symbol and words are black.
- **A warning symbol that stands beside text of the page** (the triangle in Photo Details and the viewer's notes, the note in the live aids panel, the guide's figure): the symbol is drawn black on a small rounded square of the warning fill, the symbol's own size plus `NopeSpace.xxs` (4 pt) on each side, with a 4 pt corner; the words beside it stay in the theme's text color.
- **A destructive button** (Stop, Delete; `isDestructive` in the button styles): filled with the Stop fill, label black, with the outline.
- With Standard all three are drawn exactly as in 1.0.0. In Night Mode they are drawn as 1.0.0's Night Mode draws them, whatever theme is chosen.
- One modifier and one style hold the rule (`warningMark()` beside `CameraStyle.warning`, and the destructive case of `NopeControlAppearance.resolve`), so that each place changes by one line. The places in 1.0.0: `BracketControls.swift`, `CameraWarnings.swift`, `CaptureFeedback.swift`, `FormatChip.swift`, `GuideView.swift`, `LiveAidsPanel.swift`, `PhotoDetailsGroups.swift`, `PhotoDetailsSheet.swift`, `PhotoDetailsSummary.swift`, `PhotoViewer.swift` and `NopeButtonStyles.swift`. `StatePills.swift` draws no warning color of its own.
- The fixed colors are tokens (`NopeColor.warningFill`, `stopFill`, `markInk`), not literals at the call sites, by the lint rule of group T1.

### 13.12 Group T1 as built, and what is left

Group T1 is built on branch `n110-T1` (notes: `docs/plans/notes-1.1/T1.md` on that branch): `NopeTheme`, `NopeThemePalette` and `NopeThemeState` in `NopeCore`, the themed tokens, the sweep of 55 color literals, the lint rule, and unit tests that hold every ratio of 13.4 and Standard's palette to the 1.0.0 tokens. Against this section and the plan (3.16), this is what is left before group T2 can build the sheet. The first four are best done on the T1 branch before it is merged, because they are in `NopeTheme.swift` and `DesignTokens.swift`, which are group R's and not group T2's in wave 3.

1. **A theme change must redraw the interface without rebuilding it.** The tokens are static and read `NopeThemeState`; T1's notes suggest changing the root view's identity when the theme changes. That would close the Appearance sheet on every tap and reset the camera screen's own state (13.10). `NopeThemeState` should instead be observable (`Observation`), so that a view whose body reads a token is drawn again when the theme changes, with the root's identity unchanged. A unit test changes the theme and holds that a tracked read of a token is invalidated; group T2's UI test holds that the sheet stays open and focus stays on the chosen tile.
2. **Separators.** 13.3 says separators are the text color mixed into the row color and gives no share. The share is 0.12 (Standard: `#373737` on the row, the system's `#38383A` within one step); the palette gains `separator`, and `NopeForm` and `NopeList` use it outside Standard. Standard keeps the system's separator.
3. **`NopeMaterial.tile`** still uses the system gray. In a theme its gray is the palette's control fill, at the same opacity over the backing; with Reduce Transparency or Increase Contrast it is the solid control fill, as today's rule.
4. **The fixed tokens of 13.11** (`warningFill`, `stopFill`, `markInk`), and the black or white choice for the Custom tile as a function of `NopeRGB` (`NopeRGB.readableInk`: black or white, whichever has more contrast), with unit tests.
5. **The outline that Increase Contrast adds stays the secondary text color,** as 1.0.0 draws it (`#B0B0B0` in Standard, section 1.1) and as T1 built it. 13.3 and 13.7 said "in F"; they are corrected, because Standard must equal 1.0.0 token by token, and the secondary color is at least 4.5:1 on the background in every provided theme.
6. **Not yet run:** the build for iOS, the widget extension and the watch app; `DesignTokensTests` and the rest of the `NopeUI` tests; coverage of the new file; the 1.0.0 UI test shards and screenshot comparisons in Standard (T1's notes list them). They run when the Mac is free, before T1 is merged. Standard's palette differs from two system-tinted grays by one or two steps (rows `#1C1C1C` against `#1C1C1E`, a selected tile's name `#3B3B3B` against `#3A3A3C`); Standard keeps drawing the 1.0.0 values, so nothing changes on screen.
7. **Outside `NopeUI`:** the lint does not read `App/`. The Lock Screen camera's root (`NopeCaptureExtension.swift`) fills its background with a literal black; in a theme it must be the theme's background, or a black band shows around the camera there. That one line is group T2's, with the Lock Screen camera's check in device check 20.
8. **Integration:** `llms.txt` lists the notes file; `docs/api/` is regenerated for the new public types.

**Added by the review of 2026-11-29, and built on the T1 branch** (plan, 3.16). With Standard each of these draws exactly what 1.0.0 draws.

- **Secondary text** keeps 4.5:1 on every color it is drawn on, not only on the background and rows (13.3, 13.4, 13.9).
- **The camera's background and the pages behind sheets** are the theme's background (`NopeColor.cameraBackground`, `NopeColor.pageStyle`); with Standard they are the launch screen's black and the system's background.
- **The rows that overlay the picture** on the smallest iPhones (`NopeMaterial.rowOverlay`) are the background at 95% in a theme, so text keeps 7:1 and idle words 4.5:1 over any scene; Standard keeps 72%.
- **Switches** (decided by the owner on 2026-11-29). The system's switch has a white knob, which cannot be seen on a white or yellow track. In a theme other than Standard a switch is drawn as Night Mode's is, in the theme's colors: on is a track in F with a knob in B; off is a 1.5 pt outline in the secondary text color with a knob in F. The outline is the secondary color, like the outlines Increase Contrast adds (item 5): at least 4.5:1 on the background and on rows in every provided theme, and the knob in F carries the state. Standard keeps the system's switch.
- **The viewer, the guide's figures and the button gallery** take the theme's light or dark appearance instead of always dark.
- **A stored theme** is read by its identifier; only Custom reads its two stored colors, so a provided theme always has this version's colors.
- **The theme is set on the main actor** (`NopeThemeState.draw`), where SwiftUI draws.
- **The lint** also reads lists, the start of a line, what follows a `case`'s colon, and `.init`; a theme's identifier that shares a color's name passes when it is plainly a theme or is qualified (`NopeTheme.white`), and a line can be marked `// not-a-color`.

What T2 can rely on as built: the theme model and its ten identifiers; custom colors clamped and round-tripped through `Codable`; every ratio of 13.4, held by tests that fail the build when a value changes; Night Mode resolving to Standard for every theme (`NopeTheme.resolved`); the light or dark appearance of system surfaces from the two colors (`prefersLightAppearance`; two equal colors give the dark appearance); and `NopeColor.swatch` for drawing a tile in its own colors.

## 14. Send Feedback, and Report a Problem on GitHub (issue 144)

Figure: [release-1.1/feedback-about.svg](release-1.1/feedback-about.svg).

- **Decided (owner, 2026-11-22):** Send Feedback opens the mail app with a message to hello@photivra.com whose body holds the app's version and the iOS version, visible and editable; the app itself sends nothing. A second row links to the project's issues on GitHub. Rate or Review stays as it is.
- **Place:** a new section, **Feedback**, on the About screen between Source Code and App Store.
- **Send Feedback** (strings 135 to 137, 140) opens one `mailto:` link when the person taps it. The draft has the address, the subject "Photivra Nope Camera feedback", and two lines: the app's version and build, and the iOS or iPadOS version. Nothing else: no device model, identifier, setting, log, photo or attachment. The person edits or deletes the lines in Mail and decides whether to send. The app adds no network code and no mail framework.
- **When the mail link does not open** (no mail app, or none set up to take the link): iOS reports it, and the section shows the address as selectable text with one sentence (string 141). The app does not look for a mail account before the tap, and uses no clipboard code: copying is the system's own text selection, as on the license text.
- **Report a Problem on GitHub** (strings 138, 139) is a plain `https` link to `https://github.com/Photivra/nope-camera/issues`, like the Source Code row. Its footer is the support page's note: issues are public, a free GitHub account is needed, and personal information and photos should be left out.
- **How mail is handled** (string 136b) is the support page's sentence, word for word, so one review covers the site and the app.
- **Accessibility:** each row is a link with a hint that says it leaves the app ("Opens Mail.", "Opens in your browser."), and its address as the value. The footers wrap at every text size. Night Mode: red on black, like the rest of About.
- **Rule to update:** AGENTS.md, "Prevention first", allows an `https` link opened by a tap; the mail link needs the same sentence (decision 54).
- **States of the section** (added 2026-11-29):
  - *As drawn (panel A):* the two rows and their footers. Neither row shows its address; the address is the row's VoiceOver value ("hello@photivra.com", "github.com/Photivra/nope-camera/issues").
  - *Mail did not open (panel C):* "did not open" is the system's answer to the open call (`OpenURLAction`'s completion with `false`), and nothing else. The Send Feedback row stays and can be tapped again; the address appears under it as its own line of selectable text (`textSelection(.enabled)`, as on the license text), and string 141 replaces the footer's first paragraph (string 136). The second paragraph (136b) stays. The state lasts until the About screen is left, or until a later tap on the row opens Mail.
  - *The GitHub link did not open:* nothing is shown, as for the Source Code row today.
  - *iPad:* the draft's second line and the footer say "iPadOS" (a device variant of strings 136 and 140, not joined text). In the Settings popover the section is the same.
- **VoiceOver, in full:** Send Feedback is a link, value the address, hint string 137. Report a Problem on GitHub is a link, value its address, hint "Opens in your browser." (the string the Privacy Policy row already uses). When Mail does not open, string 141 is announced once and focus stays on the row; the address is one element whose label is the address, with no button trait. Voice Control names are the two titles.
- **Other settings:** at the largest text size the titles and footers wrap and nothing is cut; right to left the address and the GitHub path stay left to right; Increase Contrast and Differentiate Without Color need nothing more, because no state is shown by color.

## 15. Level: pointing straight up (issue 152)

Figure: [release-1.1/level-up.svg](release-1.1/level-up.svg).

- **Decided (owner):** the two-axis level also shows when the device points straight up, mirroring the top-down level: in within 25° of straight up, out beyond 35°; level when both axes are within 1.0°, released at 1.5°; the level tap; VoiceOver "Pointing straight up, level".
- **The figure is the top-down level's:** a fixed ring and an inner circle that moves toward the side that is raised. Seen from below, with the screen facing down, the circle must still move the way the tilt looks on the screen: tipping an edge toward the person moves the circle toward that edge of the screen. The signs of pitch and roll are set for that and held by unit tests; the device check confirms them by eye.
- **Between the three levels:** the horizon level shows between the two ranges. Each two-axis level has its own hysteresis, so near 30° from straight up or down the level that is showing stays.
- **The tap** (`LevelTapRule`, [level-haptic.md](level-haptic.md)) plays as the up level becomes level, with the same rules and hold-backs as the top-down level. Moving from one level to another never plays it by itself.
- **Words:** VoiceOver value "Pointing straight up, level" and "Pointing up, not level" (strings 142, 143); the Level explanation names straight up as well as straight down (string 144); search keywords gain "up", "ceiling", "sky".
  - The announcement when the up level becomes level is string 142, the same words as its value, as the top-down level announces its own; it is posted at low priority by the same code path. The element keeps its label, "Level".
  - The Accessibility page needs no new sentence: its one sentence about the level ("…and marks the moment the level is level.") names no direction and stays true. [level-haptic.md](level-haptic.md) gains the up level in its table of levels and in its two-axis paragraph, in the words of this section.
- **States:** not shown (Level off, or the device between the ranges, where the horizon level shows); pointing up and tilted (panel A); pointing straight up and level (panel B). There is no loading or error state: without motion data no level is drawn, as today. iPad has the figure, the words and the announcement and no tap, as for the other levels. The Lock Screen camera shows it like the app does.
- **Accessibility:** as the top-down level: an announcement at low priority when it becomes level, never color alone (the circles meet and thicken), white with a dark edge on the picture, red in Night Mode, no animation beyond the circle's movement, which follows the device.

## 16. "Cryptographically signed" (issue 139)

Figure: [release-1.1/welcome-signing.svg](release-1.1/welcome-signing.svg).

- **Decided (owner):** the Welcome screen says photos can be cryptographically signed, and so does the other text where it makes sense.
- **Welcome, statement 2** (string 130): "You can cryptographically sign each photo, so anyone can check that the file hasn't changed since it was signed. Signing is off until you turn it on."
- **Where else:** the first mention of signing on a screen says "cryptographically"; later mentions on the same screen say "sign" and "signed".
  - Sign Each Photo's explanation (string 131).
  - The Honesty screen's Signing Is Your Choice (string 132).
  - The how-to guide's page that mentions signing, and the store description's first sentence (string 133).
- **Not changed:** the short status words (Signed, Not Signed, Saved and signed.), the VoiceOver results, the watch and Siri answers, and Photo Details, which names Content Credentials and its parts already.
- **"Since it was signed", not "since it was taken".** The issue's sentence says "since it was taken". The signature is made when the file is written, a moment after the capture, and it shows whether the file changed after that. The existing explanation already says "since it was signed"; the new strings keep that.
- **What the word may claim:** that the signature is a cryptographic one (it is: a Content Credentials signature made with a new key for each photo). It does not say who took the photo, and "It is not proof: anyone could make a file that says the same" stays wherever it is today.
- **The guide (found 2026-11-29).** The how-to guide of 1.0.0 has no sentence about signing (`GuideView.swift` on `int-1.1.0`), so issue 139 changes nothing in it. The rule above applies to any guide or Help text written for 1.1.0 that mentions signing.
- **The Welcome screen at the largest text size:** statement 2 is two lines longer than today at the default size. The screen already scrolls its statements above a fixed Continue; nothing else changes, and the audit runs at the largest size on the narrowest iPhone.
- **VoiceOver** reads each statement as one element, as today. Nothing is announced that was not before.

## 17. The viewer's Close, where Last Photo was (issue 143)

Figure: [release-1.1/viewer-close.svg](release-1.1/viewer-close.svg).

- **The rule:** in every layout, the frame of Close in the viewer equals the frame of Last Photo on the camera, to the point. Opening the viewer and closing it are then one tap in one place.
- **How:** the viewer's bottom row takes its height and top padding from the layout function that sizes the camera's shutter row (`CameraLayout`), and Close is placed by the rule that places Last Photo. Today the viewer gives the row an 88 pt minimum and none of the spare height. In the column layout (iPad, sideways, the iPhone Duo's inner display) Close takes Last Photo's place in the column the same way.
- **The other actions** stay trailing. When Photo Details, Share… (section 7) and Open in Photos do not fit on one line they wrap into two lines, centered on Close; two lines are 80 pt, inside the smallest row. Close never moves for them.
- **At accessibility text sizes** both screens use full-width rows and the rule does not apply.
- **Tests and figures:** a UI test compares the two frames on each size and layout; the viewer figures in `screens/` are redrawn.

### 17.1 A swipe down that is canceled (issue 196)

No figure: the viewer returns to the place it is drawn in today.

- **What exists.** `dismissDrag` in `PhotoViewer.swift` moves the viewer with `dismissOffset` and dims the black behind it by the same value. Since commit `fff3991` (in `int-1.1.0`) the drag is measured in the screen's coordinate space, so the viewer stays under the finger and the release distance is the finger's travel. The offset is set back to zero only when the drag ends. A drag that iOS cancels never ends: the gesture is turned off when a second finger starts a pinch (zooming disables it), and iOS can take the touch away (an incoming call, Control Center, the app switcher, a rotation). The viewer can then stay shifted down and dimmed until the next drag ends. A drag that starts down and turns sideways keeps its last offset until release. Not yet confirmed on a device (device check 25).
- **The rule.** The viewer is away from its place only while a release there would close it. The offset is a pure function of the drag in progress, and of nothing else:
  - while a drag is in progress, the photo is at fit, and the drag is more down than sideways: the offset is the drag's downward travel;
  - in every other case it is zero: no drag, a drag that has turned sideways or upward, a zoomed photo, the scrolling arrangement, Reduce Motion.
- **Canceled is not released.** When a drag stops without a release (a second finger, a pinch, the system taking the touch, the gesture being turned off, the scene leaving the foreground, a change of size or rotation), the viewer returns to its place, the black returns to full, and the viewer stays open. A canceled drag never closes the viewer, however far it had traveled. Only a release past a third of the page's height closes it, as today.
- **A pinch during a drag** zooms the photo from its place at fit: the offset is zero before the zoom is drawn, so the photo does not zoom from a shifted position.
- **A drag that turns sideways** returns the viewer at once, with the motion below. If it turns down again before release, the viewer follows again; the release decides as today (down, and past a third of the height).
- **Motion.** The return uses `NopeMotion.panel`, the same as a short swipe returning today. With Reduce Motion the viewer never follows the finger, so there is nothing to return; a canceled drag does nothing, and a release past the distance closes with the fade, as today.
- **What moves together.** The offset moves the whole viewer: the photo, its facts, the actions and, in Night Mode, the indicator of section 31. The dimming is worked out from the same value, so the two cannot disagree.
- **Build.** The offset is state that belongs to the gesture and is cleared by the system when the gesture ends for any reason (`@GestureState`, with the return animation in its reset transaction), in place of the `@State` set in `onChanged`. Assumption, to be shown by the test below: that turning the gesture off with `isEnabled` clears it too. So that the rule does not depend on that, the offset is also worked out by a pure function, `PhotoViewerFacts.dismissOffset(translation:isZoomed:layout:reduceMotion:)`, which returns zero whenever the photo is zoomed, and the release rule becomes `PhotoViewerFacts.closesOnRelease(translation:predictedEnd:pageHeight:isZoomed:)`. `ACCESSIBILITY.md`, "Last Photo viewer", gains the canceled case in its input table.
- **Accessibility.** Nothing changes for VoiceOver, Switch Control or the keyboard: they close the viewer with Close, Escape or the scrub gesture, not with the drag. No announcement is made when a drag is canceled, because nothing changed.
- **Tests.**
  - Unit, `PhotoViewerFacts`: the offset for a drag down, sideways, up, and down then sideways; zero while zoomed, in the scrolling arrangement and with Reduce Motion; the release rule at just under and just over a third of the height, by travel and by predicted end, and never while zoomed.
  - UI, `PhotoViewerUITests`: (1) a drag interrupted by a pinch. A debug launch argument, `-NopeSimulatedZoomDuringDrag <points>`, sets the zoom to its limit once a drag has traveled that far, which is what a second finger does (XCTest cannot add a finger to a drag in progress). The test drags past the distance and holds; it then asserts that the viewer is still open, that the photo's value says "Zoomed in.", and that the frame of Close equals its frame before the drag within 0.5 pt. (2) A canceled drag returns the offset and the dimming to zero: with `-NopeSimulatedDragCancel <points>` the gesture is turned off at that travel without a zoom; the test asserts the same frame, that the viewer is open, and, by a pixel read of the top corner of the screenshot, that the black is back to full. (3) A drag down that turns sideways before release leaves the viewer open with the same frame. (4) The existing swipe-down tests keep passing: a release past a third closes; a short one returns; with Reduce Motion the viewer does not move. Each on an iPhone and on an iPad, where the page is tallest.

## 18. Disabled controls and contrast (issue 142)

Figure: [release-1.1/disabled-contrast.svg](release-1.1/disabled-contrast.svg), which draws the decided design (18.1).

Today a disabled custom control is drawn at 40% opacity, and the audit helpers exempt disabled controls from the contrast check, as WCAG 2.2 does for inactive components. Calculated on black: a disabled white label is 3.66:1, a disabled secondary caption such as "No RAW" about 2.2:1 (2.96:1 was measured on iPad at the largest text size), and a disabled control in Night Mode about 1.6:1. The owner asked to revisit this so that people can read what is unavailable and why. The options were (decision 51; decided: (a)):

| Option | Disabled text and symbols | Normal | Night Mode | Cost |
| --- | --- | --- | --- | --- |
| (a) Recommended: a floor of 3:1 | One disabled color, at least 3:1 on what is directly behind it | `#6B6B6B`: 3.94:1 on black, 3.46:1 on its fill | `#C80000`: 3.46:1 | Disabled still looks clearly dimmer than enabled in both modes. With Increase Contrast, 4.5:1 outside Night Mode |
| (b) No exemption | 4.5:1 for text, 3:1 for symbols | `#7A7A7A`: 4.89:1 | `#F00000`: 4.71:1, against 5.25:1 for full red | In Night Mode disabled and enabled are nearly the same red, so disabled would need another sign there, such as a dashed outline |
| (c) As today | 40% opacity, exempt | 3.66:1 and about 2.2:1 | about 1.6:1 | Nothing to build; what is unavailable stays hard to read |

In every option a disabled control keeps what it has today: the not-enabled trait, and its reason in words where there is one (the "No RAW" caption, a footer, a hint). With (a) or (b):

- The disabled look stops being an opacity. Labels and symbols take the disabled color; the fill keeps a dimmed fill; an outline, where there is one, keeps 3:1.
- The audit helpers lose the exemption. Instead, each disabled state of each custom control is measured with `MeasuredContrast` in normal colors, Night Mode and Increase Contrast, against the option's floor.
- In a theme (section 13) the disabled color is worked out by the same function: F mixed toward B until the floor is left.
- [tokens.md](tokens.md) and [ACCESSIBILITY.md](ACCESSIBILITY.md) state the rule; AGENTS.md by decision 54.

### 18.1 The design as decided

**Decided by the owner on 2026-11-22: (a), a floor of 3:1.** The table above is kept as the record of the choice; this part is what group R builds. The figure draws it.

**The rule.** A disabled control is no longer drawn at an opacity. Its text and symbols take one disabled color, and its fill is dimmed. The disabled color keeps at least 3:1 against whatever is directly behind it: the background, a row of a settings page, or its own dimmed fill. With Increase Contrast, outside Night Mode, it keeps 4.5:1. Values are calculated with a margin of 0.15 above each floor (3.15:1 and 4.65:1), so that a measurement from a screenshot, which reads a little lower because of anti-aliasing, still passes; this is the same reason section 1 uses 4.62:1 for a 3:1 floor.

**The tokens** (`DesignTokens.swift` and [tokens.md](tokens.md)):

| Token | Standard | Night Mode, as shown | In a theme |
| --- | --- | --- | --- |
| `NopeColor.disabledLabel` | `#6B6B6B`: 3.94:1 on black, 3.20:1 on a row, 3.46:1 on the dimmed fill | `#C80000` (drawn as `Color(white: 0xC8 / 255)` under the red multiply): 3.46:1 on black, 3.29:1 on a row, 3.42:1 on the dimmed fill | The palette's `disabledLabel` |
| `NopeColor.disabledLabelHighContrast` (Increase Contrast) | `#878787`: 5.85:1, 4.74:1 and 5.13:1 | `#C80000`, unchanged: in red on black there is no room for both a higher floor and a visible difference from enabled | The palette's `disabledLabelHighContrast` |
| `NopeColor.disabledFill` | `#141414`: the control fill `#333333`, 0.40 of the way from the background | `#080000`: the night fill `#140000`, the same share | The palette's `disabledFill` |

`NopeMotion.disabledOpacity` (0.4) stays only as that share of the fill, renamed `NopeMotion.disabledFillShare`; `NopeMotion.opacity(isPressed:isEnabled:)` no longer dims a disabled control.

**In a theme** the three values are worked out by the palette function of 13.9, in `NopeTheme.swift`, with Standard returning the values above exactly (a unit test holds them):

- `disabledFill`: the background mixed 0.40 toward the theme's control fill.
- `disabledLabel`: the background mixed toward the text color by the smallest share, in steps of 0.01, at which it keeps 3.15:1 on the background, on rows and on `disabledFill`.
- `disabledLabelHighContrast`: the same with 4.65:1.

| Theme | Dimmed fill | Disabled | On background, row, dimmed fill | With Increase Contrast | On background, row, dimmed fill |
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

Calculated with the WCAG 2.2 formula and the palette's mixing (8-bit sRGB, a half rounded to the even step, as group T1 built it); not measured. In every theme the disabled color is dimmer than secondary text, except with Increase Contrast in Red, where the two are one step apart (secondary text is `#E4BAB9`): there, as everywhere, the dimmed fill, the not-enabled trait and the reason in words tell a disabled control, never its color alone. Custom colors pass through the same function and are not checked (13.5): where two custom colors are too close for any share to reach the floor, the share ends at 1.00, which is the text color itself. Night Mode draws with Standard's night values whatever theme is chosen.

**Each kind of control, disabled:**

| Control | Fill | Text and symbols | Outline |
| --- | --- | --- | --- |
| A capsule, an icon button, a lens, a Q tile, not selected | `disabledFill` | `disabledLabel` | None; with Increase Contrast, 1 pt in the disabled color |
| The same, selected or on (a tile that is on and cannot be changed now) | `disabledLabel` | The background color: the same ratio as the disabled color on the background, 3.94:1 in Standard | As above |
| Words without a fill (a drive word that is not selected) | None | `disabledLabel` | None |
| A caption under a control ("No RAW") | None | `disabledLabel` | None |
| The shutter | None | Ring and disc in `disabledLabel`; nothing else of it changes | None |
| A destructive button (Stop, Delete) that cannot be used | `disabledFill` | `disabledLabel`, not red: nothing can be stopped | As the first row |
| Night Mode's own switch (`NightModeToggleStyle`) | Track in the night `disabledFill` | Label, knob and track outline in the night disabled color | The track's outline |
| A row of a settings page or a sheet that the system draws (`Toggle`, `Picker`, `Button` in a `Form`) | The row, unchanged | The label in `disabledLabel`, set by the app's row types; the explanation under it keeps the normal secondary color, because it is the reason and is not itself unavailable. The system's switch, menu arrows and chevron keep the system's disabled drawing | None |

- **With Increase Contrast** every row above uses `disabledLabelHighContrast` where it says `disabledLabel`.
- **Nothing else about a disabled control changes:** the not-enabled trait; the reason in words where there is one (a caption, a footer, a VoiceOver hint such as "The camera is taking photos. Try again when it's done."); its size and place; and the delay before the lens buttons dim during a short wait (`LensBusy`, `NopeMotion.busyDimDelay`).
- **Never disabled, so not in the table:** warnings and the filled chips of 13.3, the Show Controls button (section 1), and the theme tiles of the Appearance sheet.
- **Which controls.** Every use of the 40% opacity in 1.0.0: `NopeButtonStyles.swift` (every custom button style, through `NopeMotion.opacity`), `ShutterButton.swift` (the ring and disc) and `CameraStyle.swift` (Night Mode's switch); `LensBusy.swift` only names the token in its notes. The states that reach them, kept as a list in the test: a lens without RAW and the other lenses during a countdown, a burst, a series or an Astro run; the drive words that are not selected while one of those runs; the shutter while the camera cannot take a photo; All Auto with every control already automatic; a Q tile that cannot be used; Start in the Interval sheet when a series cannot start; the bracket kind in the Bracket sheet when a lens offers one kind only; Try Again on a not-saved message while the camera cannot take a photo; the exposure and focus lock switches in Pro Tools when a lens cannot lock; a format that cannot be turned off in Photo Format; Continue before a choice in the share step (section 7). A disabled state found later joins the list.
- **The audit helpers.** Today `isExemptFromContrast` (in `NopeAppUITests.swift`, and its copy in `ButtonGalleryUITests.swift`) drops every contrast finding on a control that is not enabled. That unconditional exemption is removed. The system's audit may still report text between 3:1 and 4.5:1 (to confirm in group R's first build step, by running the audit on the button gallery with the new colors). If it does, a contrast finding on a not-enabled element is accepted only when that element, measured there and then with `MeasuredContrast`, meets the floor (3:1; 4.5:1 with Increase Contrast outside Night Mode); a finding on a disabled element below the floor fails the test. If it does not report them, the filter is removed outright.
- [tokens.md](tokens.md) and [ACCESSIBILITY.md](ACCESSIBILITY.md) state the rule and the table; AGENTS.md by decision 54 (3).
- **Not changed:** what makes a control disabled, any wording, and any system surface (menus, alerts, the share sheet).

## 19. A preview inside RAW files (issue 131)

**Changed by the owner on 2026-11-29: there is no research phase and no feature flag. This feature is built in 1.1.0 and is on by default; section 40 gives its default and the device check that can still take it out, and holds wherever this section says "if R…", "only if" or "if built".**

Figure: [release-1.1/small-changes.svg](release-1.1/small-changes.svg), panel A.

- **Decided (owner):** a saved DNG holds a small embedded preview, so Finder and other file browsers show a thumbnail instead of a generic icon.
- **What exists:** the DNG holds the RAW image only. `docs/research/capture-and-file-settings.md` lists embedded thumbnails as "fixed off", for a reason that applies to developed files: a thumbnail is a second copy that can keep pixels after an edit. In a DNG the RAW data itself stays whole after any edit, so a preview made from it holds nothing the file does not already hold. HEIF and JPEG files are not changed: browsers already draw them from the image itself, and they keep no embedded thumbnail.
- **What the preview is:** one JPEG picture, made from the same RAW data as the file, upright, with no metadata of its own. Who makes it, the app's developer or the camera, is decision 52; its size and quality are set from measurements (research step R11), within about 300 KB.
- **Honesty.** The preview is a processed picture inside a file whose point is as little processing as the camera allows, so it is named wherever the file's contents are listed, and never called the photo:
  - Photo Details, What's in This Photo: a row "Preview for file browsers" with its format and size, and the file size line names the preview's share (strings 145, 146).
  - The Honesty screen: one entry (string 147).
  - `docs/PRIVACY.md`: the allowlist gains the preview's directory and its tags, with the exact set asserted by the metadata tests.
- **Signing:** the preview is in the file before the file is signed, so the signature covers it like the RAW data. A signed DNG whose preview is changed afterward no longer verifies.
- **Privacy:** the preview's directory holds only what a picture needs to open (size, compression, orientation). The read-back treats any other tag in it like any tag off the allowlist: removed, or the photo is not saved.
- **Sharing a copy (section 7):** the preview is image data, not an optional detail. A DNG copy without optional details, if research step R9 passes one, keeps it.
- **The gates** (whether browsers use a preview placed where the app can place it, and what it costs) are in the plan, section 4.2.
- **The row in Photo Details, in full.** "Preview for file browsers" is directly under the RAW file's row and has the value "JPEG, 1024 px": the format and the long side read back from the file (string 145). The RAW file's size reads "24.6 MB, of which preview 0.2 MB" (string 243), both from the read-back, in the system's byte-count format. The explanation (string 146) is the footer of that group. For a RAW pair the row and the size line belong to the RAW file only; a HEIF or JPEG photo has neither. VoiceOver reads the row as label and value, with "px" spoken as "pixels". At the largest text sizes the value goes under the label, as the other rows do.
- **If decision 52 falls back to the camera's own thumbnail (b),** strings 146 and 147 are replaced by string 244, which says who made the preview. Exactly one pair ships.
- **The Honesty entry's place:** in the screen's first section, directly after "The RAW Is Never Changed", which it qualifies. The place is confirmed in the Honesty review with the wording.
- **If neither maker passes its gate,** #131 does not ship: no row, no size line, no Honesty entry, and none of strings 145 to 147, 243 and 244.

## 20. Photo Details on iPad (issue 140)

No change to how Photo Details looks.

- **The problem:** on iPad, with Photo Details open as a system sheet over the viewer, the viewer's elements stay in the accessibility tree beside the sheet, and the audit reports them. Hiding the presenter is ignored while a system sheet is up. 1.0.0 ships with a scoped audit exception.
- **The design:** where the width is regular (iPad, and the iPhone Duo's inner display if it shows the same), Photo Details is presented by the viewer itself, inside the viewer's own full-screen cover: a card of the system form sheet's size and corner radius over a dimmed viewer. The viewer behind is hidden from assistive technologies and cannot be touched. Where the width is compact (iPhone) the system sheet stays, because it has no such finding there and system elements are used wherever they work.
- **The card behaves as the sheet did:** Done closes it; so do a tap outside it, Escape and VoiceOver's escape gesture. Focus moves to its title when it opens and returns to Photo Details in the viewer when it closes. It is modal for VoiceOver, Switch Control and the keyboard. With Reduce Motion it fades; otherwise it rises like a sheet. The privacy cover of section 10 covers it like the sheet.
- **First step:** run the audit again on the current iPadOS releases. If the system sheet no longer leaves the viewer in the tree on any supported release, nothing is built and the exception is removed.
- **If the card is built, its states** (added 2026-11-29):
  - *Which presenter:* chosen when Photo Details opens, from the width class at that moment, and kept until it closes. A window that becomes compact while the card is open (Split View, Stage Manager) keeps the card, at the window's width less the screen margin (`NopeSpace.m`) on each side; a window that becomes regular while the system sheet is open keeps the sheet.
  - *Size:* the system form sheet's width and corner radius, read from the system in the test and not typed in; the height is the content's, up to the window's height less the margin, and the content scrolls inside the card at large text sizes, as the sheet's does.
  - *Behind it:* the viewer under a black layer at the opacity the system uses behind a form sheet (read in the same test); in Night Mode the layer is black and the card keeps Night Mode's red on black. The viewer's own controls are not hittable, and its swipe down and paging are off while the card is up.
  - *Sideways and upright:* the same card, centered. *The keyboard:* Tab stays inside the card, with Done first.
  - *Loading and failure:* the card shows what the sheet shows today in each case; no state is added.
- **No string changes:** the card's title, rows and Done are the sheet's.

## 21. Small changes to words and states (issues 148, 149, 150)

Figure: [release-1.1/small-changes.svg](release-1.1/small-changes.svg), panels B and C.

- **Open in Photos (issue 148).** The buttons open Photos through an address Apple does not document. If iOS reports that it did not open, the viewer, or the camera for the Open Photos spot, says "Photos couldn't be opened." with the warning symbol (string 148), announced once to VoiceOver. The button stays: hiding it would leave no way to try again, and the message already says what happened.
  - *Where (added 2026-11-29).* In the viewer the message is one line directly above the row of actions, leading-aligned with them, in the warning color with the warning symbol (panel B); it takes its own line, so no action moves. On the camera it uses the banner that carries the "Not saved" messages (`CaptureFeedback`), in the same place and style. "Did not open" is the system's answer to the open call (its completion with `false`), and nothing else.
  - *How long.* It does not leave on a timer. It is removed when Photos next opens from either button, when the next photo is taken, and when the viewer is closed (the viewer's message) or opened (the camera's).
  - *Accessibility.* One announcement of string 148 when it appears; after that it is a static text element read in order before the actions. With Reduce Motion it appears and leaves with a fade, otherwise as the banner does today. Night Mode: red, with the symbol. The symbol and the words carry it, not the color.
- **Siri and Shortcuts (issue 149).** A self-timer that reaches zero while the photo cannot be taken answers that the timer finished and no photo was taken (string 149), not that it was canceled. A request that waits for a photo stops waiting after a limit and says that it cannot confirm the photo (string 150); the camera is then free for the next request. The limit is the exposure time plus a margin set from the timings of research step R3.
- **Live Activity (issue 150).** Each update carries a stale date a little after the next expected change: the next photo of an interval series, the end of a countdown. If the app's process has ended and the date passes, the activity stops showing its running state, stops counting down, and says that it may be out of date, with the last count it knew (strings 151 and 195 to 199). Opening the app ends the leftover activity, as today. How iOS draws a stale activity in each place (the Lock Screen, the Dynamic Island, the Apple Watch's Smart Stack) is a device check; the wording is used only where the app draws the text.

### 21.1 Siri and Shortcuts: each ending and its answer (issue 149)

Read from the code: a request that takes a photo after a delay waits for the countdown and then for the photo (`outcomeAfterCountdown`). The shot at zero is refused, with nothing shown, when the camera is running but a photo is still being taken or saved, or Compare is open. The Apple Watch's shutter goes through the same request, so it gets the same two fixes.

| How it ended | Siri and Shortcuts say | Photos Saved | The watch says |
| --- | --- | --- | --- |
| The person canceled the countdown | "The timer was canceled. No photo was taken." (today's) | 0 | "Timer canceled. No photo taken." (today's) |
| The countdown reached zero and the shot was refused | String 149 | 0 | "The camera was busy. No photo taken." (today's; true in each case that refuses the shot; decided by the owner on 2026-11-29, plan, decision 68: no new sentence on the watch) |
| The camera stopped during the countdown | The camera's own sentence, as today | 0 | As today |
| The wait ran out before the photo was taken and saved | String 150 | 0, meaning none confirmed | String 194 |
| Anything else | As today | As today | As today |

- **How the two are told apart.** The countdown records how it ended: it reached zero, or it was canceled. "Refused" is: it reached zero, and no photo was started.
- **The limits.** The wait for the countdown ends at the delay plus the margin. The wait for the photos ends at, for each planned photo, its exposure time plus the save allowance, and the margin once. The exposure time is the manual shutter time when one is set, and otherwise the longest the camera may choose for that lens. Provisional values until research step R3: a save allowance of 5 seconds for each photo and a margin of 10 seconds. R3 replaces them with twice the slowest press-to-saved time it measures, rounded up to a whole second, and the values and their source are recorded beside the constants.
- **After a wait runs out.** The request ends, so the next request is not answered "still doing an earlier request". Nothing is canceled: if the photo is still being taken, the camera stays busy, a new photo request is answered "nope. is already taking a photo." as today, and a request that takes no photo (the light, stopping a series) is carried out. If the photo is saved later, the camera screen shows it as usual; no second answer is sent.
- **The watch.** The watch's result for a wait that ran out is new (string 194), shown as a warning with the triangle. A watch app that is older than the phone app shows its existing "Update the app on your phone and watch" for it, as for any message it cannot read.
- **Accessibility.** The answers are spoken by Siri and shown by Shortcuts; the app draws nothing new on the phone. On the watch, string 194 is the status line's text and its VoiceOver label, announced once as other results are.

### 21.2 Live Activity: the stale date and the out-of-date state (issue 150)

Read from the code: iOS shows the activity only while the app is not on screen, and the camera stops then. What people see is a countdown, a paused series, photos being saved, saving paused, or how the run ended. Panel C shows the Lock Screen layout before and after the stale date.

**The stale date, by phase.** The margin is 30 seconds, provisional until device check 23.

| Phase | The next expected change | Stale date |
| --- | --- | --- |
| Counting down | The countdown's end | The countdown's end plus the margin |
| Running (the app is open, or covered by Control Center or an alert) | The next update, which is sent at most every 30 seconds, or the next photo of an interval series if that is later | The later of the two, plus the margin |
| Saving (the app left; iOS gives a short time to finish) | Each photo saved, then the end of saving or "Saving paused" | 60 seconds after each update |
| Paused, a series that stops after a time | The series' end time | The end time plus the margin |
| Paused, a series with a set number of photos; Saving paused | Nothing, until the app is opened | 10 minutes after the app left the screen (decided by the owner on 2026-11-29; plan, decision 66). If iOS has ended the app by then, "Open nope. to continue" would no longer be true; the out-of-date lines are true either way |
| Finished, stopped, failed | Nothing: the activity is ended and iOS removes it after two minutes, as today | None |

When the device's clock changes, the stale date is worked out again with the other dates, as the countdown's end is today.

**What the out-of-date activity shows.** The system tells the views that the content is stale; the views draw from the last content they were given.

| Place | Current (today) | Out of date |
| --- | --- | --- |
| Lock Screen and banner | The symbol; the title; the status line; the signing line; the progress bar; Stop when it applies | The symbol and the title, unchanged. Under the title: the triangle with "May be out of date" in the warning color; the last count (strings 195 to 199); "Open nope. to check. Photos already saved are in Photos." No countdown, no progress bar, no Stop |
| Dynamic Island, expanded | The same parts | The same out-of-date lines; the trailing count is replaced by the triangle; no Stop |
| Dynamic Island, compact | The symbol, and the countdown or the count | The symbol, and the triangle in place of the countdown or the count |
| Dynamic Island, minimal | The symbol | The symbol, unchanged |
| Apple Watch Smart Stack | Drawn by the system from the layouts above | To confirm in device check 23 |

- **The last count** is the one sentence that fits what the activity last knew: photos taken of a series with a set number (string 195); photos taken of a series that stops after a time, or of a burst (196); frames of an Astro run or a focus bracket (197); photos saved, when the activity was saving (198); and "No photo saved when last updated" for a self-timer or a start delay that had saved nothing (199).
- **No Stop** in the out-of-date state: Stop runs in the app, and the state exists because the app may no longer be running. Tapping the activity opens the app, as always.
- **Night Mode:** the out-of-date lines are Night Mode's red on black with the triangle; there is no amber in Night Mode. **Themes:** the Live Activity keeps the system's colors or Night Mode's, as today.
- **VoiceOver** reads the Lock Screen layout as one element: the title, "Warning", "May be out of date", the last count, and the last sentence. The compact triangle's label is the same text. Nothing is announced when the date passes: the app is not running, and the system does not announce it.
- **Largest text:** each line wraps; nothing is cut off. With no Stop button the lines have the row's full width. **Right to left:** as the current layout, mirrored; the triangle is not mirrored.
- **The preview hook.** The Debug-only Live Activity gallery shows each phase a second time in its out-of-date state, so the UI tests can read and audit it.

## 22. Changes without a screen

These issues change tests, CI, the release steps or internal behavior. Their designs are in the plan.

| Issue | What | Plan |
| --- | --- | --- |
| 141, 153 | The Live Activity explanation reported as clipped text in Settings; the audit exception that covers it | 3.19 |
| 146, 147, 151 | UI tests that do not run, are skipped, or fail on iPad or iOS 26 | 3.23, 3.24, 3.28 |
| 154 | A late hardware button release after a canceled hold | 3.30 |
| 155 | The release steps for the App Store record | 3.31 |
| 157, 158, 159 | Shorter UI test shards, flaky tests, one retry | 3.32 to 3.34 |
| 160, 161, 162 | TestFlight and the store page from CI, and UI tests on demand | 3.35 to 3.37; figure [release-1.1/ci-release.svg](release-1.1/ci-release.svg) |
| 163, 164 | Simulator setup on the iOS 26 and watchOS 26 jobs, and two tests that fail on iOS 26.5 | 3.38 |
| 165 | The C2PA framework's minimum OS version, and the archive check | 3.39 |
| 187 | One command for every test, run locally before CI | 3.40 |
| 182 | Live aids staying off after the overlays are rebuilt: fixed in 1.0.0, confirmed here | 3.60 |
| 58, 81, 126, 145 | Device checks carried over from 1.0.0 | 3.61 |
| 199 | Four unit tests that do not finish on the iOS 26 runner | The plan, with group W |

### 22.1 Shorter UI shards: what "the same audit coverage" means (issue 157)

The measurements are research step R14, and the order of the cuts is the plan's (3.32). Three things are fixed here so that the builder does not have to choose them.

**The audit coverage table.** It is in `docs/TESTING.md`, under "Audit coverage", between two marker comments so a script can read it. One row is one audited state:

| Column | Values |
| --- | --- |
| Screen | The screen or sheet, by the name its navigation title or its design section uses: "Settings › Formats", "Photo Details", "Camera" |
| State | What is on it when it is audited: "default", "scrolled to the end", "Burst running", "Notice shown" |
| Text size | default, or largest |
| Layout | left to right, or right to left |
| Appearance | dark, light, or Night Mode (and, after group T2, a theme's name) |
| Device | iPhone, iPad, or both |
| Checks | all, or the ones left out with the reason's section in `docs/TESTING.md` ("no contrast: Contrast findings set aside by measurement") |
| Test | `Class/testName` of the one test that audits this state |

**The check,** `scripts/check-audit-coverage.sh`, run in `repo-checks` and by `scripts/run-all-tests.sh`, with its own test `scripts/test-check-audit-coverage.sh`:

1. every test named in the table exists in `App/NopeAppUITests/` or `App/NopeWatchUITests/`, and its body, or a helper it calls in the same file, calls one of the audit helpers;
2. every test that calls an audit helper is named in at least one row, so no audit runs unlisted;
3. no two rows are the same state, so an audit that was meant to be removed as a duplicate is seen;
4. every row of the baseline is still in the table. The baseline, `scripts/audit-coverage-baseline.txt`, is the table as first written, before any audit is moved or removed: the screen, state, text size, layout, appearance, device and checks of each row, without the test's name. A row leaves the baseline only in a commit that says why (the screen was removed, as Burst Limit is).

"The same audit coverage" is rule 4: after the work, each state that was audited before is still audited, with the same checks, by some test. Which test does it may change.

**The first commit** of the work writes the table and the baseline from the tests as they are, and changes no test. The cuts come after it.

**Opening a Settings page directly (R14's cut X3).** The Debug-only launch argument `-NopeSimulatedSettingsPage <page>` opens Settings on that page at launch; `<page>` is the identifier of the row that opens it (`settings.formats`, `settings.details`, and so on, the values of `SettingsPage`), or `settings` for the list. A second argument, `-NopeSimulatedSettingsRow <row identifier>`, scrolls that page to the row, as opening a search result does. An unknown value opens the camera and logs nothing. For each page, one test still opens it by tapping through Settings, and the coverage table's State column says "opened by tapping" for it; the tests that use the argument are the ones that only need the page's state.

## 23. Draft strings added on 2026-11-22

For the Honesty review, as section 6. Numbers continue from 121.

| # | Where | Text | H |
| --- | --- | --- | --- |
| 122 | Q, tile | Appearance | |
| 123 | Sheet, title and button | Appearance · Done | |
| 124 | Sheet, theme names; the tile's value | Standard · Hot Pink · Green · Red · Blue · Orange · Purple and Yellow · White · Gray · Custom | |
| 125 | Sheet, headings | Themes · Custom Colors | |
| 126 | Sheet, color rows | Background · Text and Buttons | |
| 127 | Sheet, footer | Themes change nope.'s colors only. Your photos are not changed. Night Mode keeps its own colors. Presets save the theme. | H |
| 128 | Sheet, footer, while Night Mode is on | Night Mode is on. The theme you choose shows when Night Mode is off. | |
| 129 | Q, tile, VoiceOver hint | Opens Appearance. | |
| 130 | Welcome, statement 2 | You can cryptographically sign each photo, so anyone can check that the file hasn't changed since it was signed. Signing is off until you turn it on. | H |
| 131 | Sign Each Photo, explanation | Adds a cryptographic signature to each photo. It lets anyone check that the photo hasn't changed since it was signed. The signature names Photivra Nope Camera and its version as the maker. It is not proof: anyone could make a file that says the same. | H |
| 132 | Honesty, Signing Is Your Choice | Photos aren't signed unless you turn on Sign Each Photo in Photivra Nope Camera's settings. A cryptographically signed photo lets anyone check that it hasn't changed since it was signed. The signature names the app and its version as the maker. It is not proof: anyone could make a file that says the same. It doesn't identify you or your device. | H |
| 133 | Store description, first sentence | Photivra Nope Camera takes photos with as little processing as the camera allows, can cryptographically sign each one, and keeps nothing that tracks you. | H |
| 134 | About, section heading | Feedback | |
| 135 | About, row | Send Feedback | |
| 136 | Its footer | Opens Mail with a message to hello@photivra.com. It starts with the app's version and your iOS version; you can edit or delete them. Photivra Nope Camera sends nothing itself. | H |
| 136b | The same footer, second paragraph (the support page's sentence) | If you write, your message and your email address are forwarded to us by Cloudflare Email Routing and stored by our email provider. We use them only to answer you. We delete messages after 1 year, and sooner if you ask. | H |
| 137 | Send Feedback, VoiceOver hint | Opens Mail. | |
| 138 | About, row | Report a Problem on GitHub | |
| 139 | Its footer | Opens in your browser. Issues are public and need a free GitHub account. Don't include personal information, and attach a photo only if you're willing to make it public: a photo can carry its location and other details. | H |
| 140 | The mail draft: subject, and the two lines | Photivra Nope Camera feedback · Photivra Nope Camera %1$@ (%2$@) · iOS %@ (iPadOS %@ on iPad) | |
| 141 | About, when the mail link did not open | Mail didn't open. You can write to this address from any mail app. Touch and hold the address to copy it. | |
| 142 | Level, VoiceOver, pointing up and level | Pointing straight up, level | |
| 143 | Level, VoiceOver, pointing up and tilted | Pointing up, not level | |
| 144 | Level, explanation | A horizon bar, or a two-axis level when you point straight down or straight up. On iPhone, you feel a tap when it's level. Uses the motion sensors only while it shows. | |
| 145 | Photo Details, What's in This Photo, row and value | Preview for file browsers · JPEG, %lld px | H |
| 146 | Its explanation | The preview is a small processed picture that nope. makes from the same RAW data, so Finder and Files can show a thumbnail. The RAW data is not changed by it. | H |
| 147 | Honesty, an entry | A Preview Inside RAW Files · Each RAW file holds a small preview picture, made from the same RAW data, so file browsers can show a thumbnail. The preview is processed; the RAW data is not. The preview holds no details of its own, and a signature covers it with the rest of the file. | H |
| 148 | Viewer and camera, when Photos did not open | Photos couldn't be opened. | H |
| 149 | Siri and Shortcuts, the timer reached zero and the photo could not be taken | The timer finished, but the photo couldn't be taken. No photo was taken. | H |
| 150 | Siri and Shortcuts, the wait for a photo ran out | nope. didn't finish taking the photo in time. Open nope. to see whether it was saved. | H |
| 151 | Live Activity, out of date: the label, and the last sentence. The last count between them is one of strings 195 to 199 (section 21.2) | May be out of date · Open nope. to check. Photos already saved are in Photos. | H |

Notes:

- **122 to 129.** The theme names are plain color words. "Purple and Yellow" follows decision 50.
- **130 to 133** follow section 16. 131 and 132 are written by the naming rule of section 24 (2026-11-29), so group M builds 131 once and group K's sweep does not change it again. 133 changes `store/metadata/en-US/description.txt`; the promotional text ("Signing if you want it.") is short and stays.
- **136, 139, 136b** are the support page's wording (`site/content/support.json`). 136b names how mail to the address is handled; it is reviewed with the site's sentence. The About screen uses the full name.
- **140** is not shown in the app: it is the text of the draft. "iOS" or "iPadOS" comes from the system, not from joined fragments.
- **146 and 147** say "that nope. makes" only if decision 52 is (a). With (b) they say "made by the camera from the same capture".
- **149 and 150** replace "The timer was canceled. No photo was taken." only for the cases named; a canceled timer keeps that answer.
- **151** is used where the app draws the activity's text; what iOS adds to a stale activity is recorded in device check 23.

## 24. Sections added on 2026-11-28

Sections 25 to 37 were added on 2026-11-28 for the issues that joined the milestone after 1.0.0 was released: issues 163 to 184, 187 and 188, and five carried over from 1.0.0 (58, 81, 104, 126, 145). The figures of these sections are self-contained HTML pages in [release-1.1/](release-1.1/) (inline CSS and SVG, no scripts, fonts or other requests), drawn in the look of the 1.0.0 set and of the SVG figures above. They are sketches, as the others are.

Evidence note for these sections: today's behavior was read from the code of the released 1.0.0 (branch `release-1.0.0`). Nothing was built, run or measured for them. What iOS or watchOS does is marked "to confirm" with the check that settles it.

Three rules apply to every section below.

- **Names (issue 183, section 35).** Settings, the guide, the Honesty screen and every document name the app "Photivra Nope Camera" on first use in a passage and "the app" after it. "nope." stays where the brand mark stands alone: the Home Screen name, the wordmark, the camera screen's own branding, and quotes of a Siri phrase or a permission prompt. The strings of section 38 are written this way. The earlier draft strings that name the app in Settings, Honesty or guide text are reworded by the same rule when they are built: strings 2, 5, 6, 34, 103, 107a, 114 to 116, 118 to 121, 127, 131, 132 and 146. (Of these, 115, 116, 118 to 121, 131 and 132 were rewritten in their tables on 2026-11-29.) Strings 106, 150 and 151 (the viewer, a Siri answer, the Live Activity) are not Settings or Honesty text; they say "the app" where that reads well, and are checked in the Honesty review.
- **Q, the quick menu.** Its tiles stay fixed and button-opened, with no editing in place, no reordering and no swipe. One section changes Q: section 33 changes the value text of the Presets tile, and needs owner sign-off before build. No other section adds, removes, moves or edits a tile; the Light Meter (section 36) is opened from Pro Tools, not from Q.
- **Burst Limit is removed (issue 180, section 32).** No figure or string below shows it, and the figures of 1.0.0 that do (`screens/burst-count-*`, and the Burst Limit sections of [finish-1.0.md](finish-1.0.md) and [BURST.md](BURST.md)) are removed when the removal is built, so that only the current set is kept.

| Section | Issue | What | Figure |
| --- | --- | --- | --- |
| 25 | 169 | Camera rows: gaps, tile insets and the edge fade | [camera-rows.html](release-1.1/camera-rows.html) |
| 26 | 170, 171, 181 | Apple Watch: connecting, one status at a time, Start Burst | [watch-status.html](release-1.1/watch-status.html) |
| 27 | 172 | Shooting Modes | [shooting-modes.html](release-1.1/shooting-modes.html) |
| 28 | 173 | Settings rows: one alignment rule | [settings-rows.html](release-1.1/settings-rows.html) |
| 29 | 178 | Show Steady Hint | [settings-rows.html](release-1.1/settings-rows.html), panel D |
| 30 | 166, 174, 175 | Clean view: the swipe area, the guide page, the bars | [clean-view.html](release-1.1/clean-view.html) |
| 31 | 176 | Night Mode: the app's own time and battery | [night-status.html](release-1.1/night-status.html) |
| 32 | 180 | Burst without a Burst Limit | none |
| 33 | 167 | Q: the Presets tile at the same size as the others | [presets-tile.html](release-1.1/presets-tile.html) |
| 34 | 168 | Honesty: the App Store's totals | none |
| 35 | 183 | The pronunciation, and the full name in Settings and the documents | none |
| 36 | 184 | Light Meter (go or no-go after research) | [light-meter.html](release-1.1/light-meter.html) |
| 37 | 179 | What capture speed and battery work shows on screen (37.1, Monochrome, removed) | |
| 38 | | Draft strings 152 to 190 | |

## 25. Camera rows: gaps, tile insets and the edge fade (issue 169)

Figure: [release-1.1/camera-rows.html](release-1.1/camera-rows.html).

### 25.1 What exists

`DriveStrip.swift` lays the drive words out in a row with `NopeSpace.xxs` (4 pt) between them where they fit and with no spacing in the scrolling row it falls back to (`ViewThatFits`). A word's visible capsule is as wide as its padded text, so neighbors touch. A manual readout shows its value at the tile's full width; a five-digit ISO reaches both edges. A row that scrolls is cut at the screen's edge with no sign that more follows.

### 25.2 The rules

- **Drive words.** The gap between the visible shapes of two neighboring drive words is `NopeSpace.xs` (8 pt), in the fitted row and in the scrolling row, at every text size, upright, sideways and on iPad. The gap is never reduced to make the row fit: a row that does not fit scrolls, as today, and the selected word is scrolled into view, as today. Each word keeps its 44 pt target; targets may meet, shapes may not.
- **Readouts and setting tiles.** Text keeps `NopeSpace.xs` (8 pt) from each side of its tile, and never less than `NopeSpace.xxs` (4 pt). A value that does not fit is handled in this order: (1) shown in full; (2) scaled down, to 85% at most (`minimumScaleFactor(0.85)`); (3) the unit word moves up beside the mode letter ("M ISO" above "12,096"), so the number is whole. A value is never cut, rounded or abbreviated. VoiceOver reads the same label and value in all three forms.
- **The edge fade.** A row that scrolls is clipped at its container's edge. At an edge with content beyond it, the content fades out over `NopeSize.edgeFade` (16 pt, a new token) by an alpha mask; at an edge with nothing beyond it there is no fade. The fade follows scrolling. With Reduce Transparency it is a plain clip. The mask has no color of its own, so it is the same in Night Mode and in every theme. Right to left it is mirrored.
- **Where.** The drive strip and the manual readout row, and any other row of the camera screen that scrolls sideways. Not Q.
  - In 1.0.0 one row of the camera screen scrolls: the drive strip's fallback row (`DriveStrip.swift`, its `ScrollView`). The manual readout row does not scroll, so today it gets the inset rule and no fade; the modifier is applied to it only if a later change makes it scroll.
  - If a layout scrolls a row down a column instead of sideways, the fade is on the top and bottom edges by the same rule (`edgeFade(axis: .vertical)`); the modifier takes the axis for that.
- **What the fade does not change.** A word under the fade keeps its full 44 pt target and can be tapped; the fade is not a control, takes no touches and has no label. The selected word is scrolled fully clear of the fade, so its filled capsule is never drawn half faded. With Increase Contrast the fade stays (it marks hidden content and hides no state); a word's outline fades with the word.
- **The states of a row:** fits (no scrolling, no fade); scrolls, at the start (a fade at the trailing edge only); in the middle (both edges); at the end (the leading edge only). A row whose content exactly fills its container has no fade.

### 25.3 Build notes

- One modifier, `edgeFade(axis:)`, in a new `NopeUI/EdgeFade.swift`, with its rule as a pure function (`EdgeFadeRule.edges(offset:contentLength:containerLength:)` returning the leading and trailing fade) so that it is unit tested without a screen. The scroll position comes from `onScrollGeometryChange`.
- The readout's three forms are one layout (`ReadoutValueLayout`) that measures and picks; no string is built by joining fragments.
- `NopeSize.edgeFade` is added to `DesignTokens.swift` and [tokens.md](tokens.md) at integration (the token files are another group's in that wave).

### 25.4 Accessibility

The scroll rows keep their order and their labels. The fade is decoration and is hidden from assistive technologies. Nothing here is conveyed by the fade alone: VoiceOver reads every word of the row whether or not it is in view. Audits run at the default and the largest text size, in Night Mode and right to left.

## 26. Apple Watch: connecting, one status at a time, Start Burst (issues 170, 171, 181)

Figure: [release-1.1/watch-status.html](release-1.1/watch-status.html). **Issue 171 asks for these comps to be approved by the owner before the build: decision 56. Approved 2026-11-28: (a), layout A as drawn; layout B only as the 40 mm fallback.** Section 26.7 completes the approved design, and 26.8 is the test rule of issue 198, which is fixed before the layouts of issue 171 are built.

### 26.1 What exists

`RemoteShutterView.swift` stacks the status line, the last result as a second line of the same weight, the main button and the Delay picker in one scrolling column. After a photo, leaving the camera on the phone shows a warning and "Saved, not signed" together; the disabled Take Photo looks close to enabled; and Delay is cut by the bottom edge. The watch asks the phone for its status only when its own session reports a change or the app becomes active, and the phone sends its status only when the camera's status changes (issue 170). Take Photo sends one photo per tap, so a burst cannot be taken from the watch (issue 181).

### 26.2 One status at a time (issue 171)

- **The status line** is the current state and nothing else: connecting, can't reach, a camera problem, ready, a countdown, taking, a running burst, saving. It is `headline` weight with its symbol, in the plain color, or in amber with the warning symbol for a warning.
- **The instruction** for a state that needs one is a second, smaller line under the main button ("Open the app on your phone."), not a second warning above it. The warning says what is wrong; the instruction says what to do.
- **The main button** when it cannot be used is drawn as an outline with a dimmed label (at least 3:1, decision 51), not as a filled button, so that it reads as unavailable at a glance. It keeps its label, and VoiceOver reads it as dimmed with the instruction as its hint.
- **The last result** is a small chip in the bottom bar: a symbol and the time since the photo ("Just now", "1 min", "2 min"). Teal with the seal for saved and signed; plain with an info mark for saved without a signature by choice; plain with the timer symbol for Timer canceled, as in 1.0.0 (the person's own action is not a warning); amber with the warning symbol for every other result. It never appears as a status line. It is removed 30 minutes after the photo and when the watch app starts again.
- **A tap on the chip** opens a sheet: "Last Photo", the time since it, the result in words, and for an unsigned photo the reason the phone reported (`lastUnsignedReason`: turned off, not available, failed), with where to see more. Strings 165 and 166.
- **Layout A (approved, decision 56).** The status line, the main button, the instruction when there is one, and a bottom bar (`ToolbarItemGroup(placement: .bottomBar)`) with Delay on the leading side (the timer symbol and its value; a tap opens the picker as today) and the chip on the trailing side. Nothing scrolls at the default text size on 40 mm to 49 mm, so no control is cut. To confirm on the 40 mm Simulator as the first step of the build: that the bottom bar holds a labeled Delay item.
- **Layout B (the 40 mm fallback only).** No bottom bar. The first screen is exactly the status line, the main button and the instruction (the column's minimum height is the screen's), and scrolling shows the last result as a dated line and then Delay. Used only if the check above fails.
- At the largest text sizes both layouts scroll, as today. Always On keeps the status line and the button's outline.

### 26.3 The states and their words

| State | Status line | Instruction under the button | Main button |
| --- | --- | --- | --- |
| Connecting | Connecting… | | Take Photo, unavailable |
| Phone not reachable | Can't reach your phone (warning) | Unlock it and open the app. | Take Photo, unavailable |
| Camera not running | Camera not available (warning) | Open the app on your phone. | Take Photo, unavailable |
| Camera access not asked | Camera access needed (warning) | Open the app on your phone to allow it. | Take Photo, unavailable |
| Camera access declined | Camera access is off (warning) | Turn it on in your phone's Settings app. | Take Photo, unavailable |
| No usable camera | No camera to use (warning) | Your phone has no camera the app can use. | Take Photo, unavailable |
| Different versions | Update the app on your phone and watch (warning) | | Take Photo, unavailable |
| Ready | Camera ready | | Take Photo |
| Countdown | Photo in 3 seconds | | Cancel Timer |
| Taking or saving | Taking photo… | | Take Photo, unavailable |
| Ready, in Burst | Burst ready | With a Delay: Burst after 10 seconds. Tap Stop to end. | Start Burst |
| Countdown, in Burst | Burst in 7 seconds | | Cancel Timer |
| Burst running | Burst, with the phone's count below it ("12 photos") | | Stop |
| Burst stopped, saving | Saving 12 photos… | | Start Burst, unavailable |

The watch says "the app": the watch app is the remote for Photivra Nope Camera, the sentences have to fit a 40 mm screen, and "nope." in a sentence is what issue 183 removes.

### 26.4 Connecting faster (issue 170)

- **Phone.** `PhoneWatchSession` sends the current status at once when the watch becomes reachable (`sessionReachabilityDidChange`) and when activation completes, if the camera screen is serving.
- **Watch.** While the status is Connecting or a can't-reach warning and the app is active, the watch asks again after 1, 2 and 4 seconds and then every 5 seconds. The schedule stops when the phone answers, when the app is no longer active and when the screen is off. A request that fails or times out moves to Connecting and is asked again; only the session reporting the phone unreachable shows "Can't reach your phone".
- The schedule is a value type in `NopeCore` (`WatchRetrySchedule`) driven by `NopeClock`, so that it is unit tested with the fake clock.
- No new screen: figure panel 2.

### 26.5 Start Burst from the watch (issue 181; decided by the owner)

- **The button.** While the phone's camera is in Burst, the watch's main button is **Start Burst**. A tap starts a burst on the phone exactly as the phone's Start Burst does (`BurstStart.started`), and the button becomes **Stop**. A tap on Stop ends the burst after the photo being taken. Stop on the phone, the phone's shutter and a hardware button end it too. In every other mode the button is unchanged.
- **While it runs** the watch shows the running count from the phone. At the end the chip carries the result, and its sheet the phone's summary ("12 photos saved · 4.9 seconds · 2.4 a second"), with whether every photo was signed.
- **Delay.** With a watch Delay set, Start Burst starts the countdown on the phone, shown and announced as today, with Cancel Timer; then the burst runs until Stop. The instruction line says so before the tap.
- **Link lost.** A burst started from the watch is watched by the phone: when the watch stops being reachable, the phone keeps the burst running for a grace period of 5 seconds (provisional; set by device check 30) and then ends it as Stop does. If the watch is reachable again within the period, the burst continues. The usual limits (`maximumBurstFrames`, storage) always apply, the photos already taken are saved, and the phone's own Stop always works. The burst card on the phone says why it ended (string 168).
  - *On the watch (added 2026-11-29; panels 21 and 22).* When the watch's session reports the phone unreachable while the watch shows a burst it started, the status line is "Can't reach your phone" with the warning symbol, the main button is Stop, unavailable (the outline), and the instruction is string 250: "The burst ends on your phone if the watch stays out of reach." The sentence gives no number, so it stays true whatever length device check 30 sets. The watch keeps asking by the schedule of 26.4. When the phone answers within the grace period, the watch shows the running burst again with the phone's count. When it answers after it, the watch shows what the phone reports (Saving, then Burst ready), the chip carries the burst's result, and its sheet ends with string 168.
  - *On the phone.* The burst card shows its usual summary for a burst ended by Stop, and string 168 as one more line under it, in the plain color with the info mark: the photos are saved, so it is not a warning. VoiceOver announces the summary and then the sentence, once. The grace period is one constant, `WatchBurstGuard.gracePeriod`, read by the guard and by its tests; no string holds its length.
- **Protocol.** Two commands, `startBurst(delay:)` and `stopBurst`, and in `PhoneUpdate` whether the camera is in Burst, the running count and the summary. `WatchMessageCoding.version` becomes 2; a phone and a watch of different versions show "Update the app on your phone and watch", as today.
- **VoiceOver** names the button "Start Burst" and "Stop Burst", announces the start, and announces the count at the end, not during the burst.

### 26.6 Accessibility

One status element marked as updating often, as today; the chip is a button named for its result and age ("Last photo, 2 minutes ago, saved and signed"); the instruction is the button's hint and is not read twice. Amber and teal are never the only sign: each has its symbol and words. Audits run on 40 mm and 49 mm at the default and the largest text size, right to left.

### 26.7 The approved design, completed (decision 56)

Added 2026-11-29. Figure: panels 21 to 29 of [release-1.1/watch-status.html](release-1.1/watch-status.html). Everything here follows from the approved comps; the new words are strings 250 to 254 (section 39.4), drafts until the Honesty review.

- **Sizes.** The comps are drawn at one size. The build is laid out and tested at 40 mm (162 × 197 pt), the smallest case the tests run on, at 41 mm (176 × 215 pt) and at 49 mm (205 × 251 pt). At the default text size no state of the table in 26.3 scrolls on any of them. The tallest states are those with a status of two lines or more and an instruction of two lines: Camera access is off (panel 12), Burst ready with a Delay (panel 14), Update the app on your phone and watch (three status lines at 40 mm), and the link lost during a burst (panel 21). If one of them does not fit at 40 mm, the builder does not shorten a sentence or change a size: the measurement is put to the design lead.
- **Type and measures.** The status line is `headline` with its symbol (`StatusLineView`, which is `body` today; 26.2). The instruction is `footnote` in the secondary color, centered under the button, at most two lines at the default size on 40 mm. The main button is full width and at least 56 pt tall (`RemoteShutterView.buttonMinHeight`), with a `headline` label that may wrap. The burst's count is `title2`, bold, with monospaced digits, on its own line between the status line and Stop. The chip is `footnote`, semibold, with its symbol. The bottom bar is the system's.
- **Every state at the largest text size** (panels 28 and 29). When the text size is an accessibility size, layout A does not use the bottom bar: Delay and the last result become full-width rows at the end of the scrolling column. The order is the same in every state: the status line, the burst's count if any, the main button, the instruction, the last result (its symbol and "Last photo", with the age and, on a second line, the result in words), then Delay with its value. Each row is a button; the last result row opens the sheet. Nothing is cut or shortened; a line wraps as often as it must. The status line and the top of the main button are on the first screen in every state.
- **Right to left** (panel 27). The layout mirrors: the status symbol leads on the right, Delay leads on the right of the bottom bar and the chip trails on the left; the sheet's close button and the Delay list's checkmark follow the system. Symbols are not flipped, except the chevron of a row at the largest text size. Ages, counts and durations come from the system's formatters.
- **The Last Photo sheet** (panels 10, 22, 23 and 24). From the top: the system's close button; the title, "Last Photo" (string 163) or "Last Burst" (string 253); the age, "Just now" under a minute (string 161) and "%@ ago" after it (string 163); the result with its symbol, in the chip's color; then the lines of the table. The sheet scrolls when its text is longer than the screen, with the Digital Crown as well as by touch. It is closed by its button, by the system's swipe and by VoiceOver's escape gesture, and focus returns to the chip. It is not closed by a new result: its text is replaced, and VoiceOver announces the new result as it does on the main screen.

  | Result | Symbol and color | Lines after the result |
  | --- | --- | --- |
  | Saved and signed | Seal, teal | None |
  | Saved, not signed; signing is off | Info mark, plain | String 166, first sentence |
  | Saved, not signed; signing was not available | Warning, amber | String 166, second |
  | Saved, not signed; signing failed | Warning, amber | String 166, third |
  | Photos saved and signed (a bracket) | Seal, teal | None |
  | Photos saved, not all signed | Warning, amber | The reason the phone reported, by string 166 |
  | A burst, every photo signed | Seal, teal | The summary (string 165); string 168 if the lost link ended it |
  | A burst, not every photo signed | By the reason: info mark and plain if signing is off, otherwise warning and amber | The summary; the reason by string 166; string 168 if it applies |
  | Not saved | Warning, amber | None: the sentence says where to look |
  | Timer canceled | Timer, plain | None |
  | The camera was busy; No photo taken | Warning, amber | None |

- **The chip after a burst** (panel 18) shows the count and the age: "12 · now", "12 · 1 min" (string 251). If that does not fit beside Delay on 40 mm, the count is dropped and the chip is the symbol and the age, as for a photo; the count is in the sheet either way. VoiceOver: string 252.
- **A burst running** (panel 16). The status line is "Burst", the count is the phone's and changes only when the phone reports it, and Stop is a filled button with the stop symbol. The watch plays the haptics it plays for Take Photo: one on the tap that starts, one with the result. VoiceOver announces "Burst started" and, with the result, "Burst ended. 12 photos saved." (string 254); it does not read each count: the count is part of the one status element ("Burst, 12 photos"), which stays marked as updating often, as today, so a change does not interrupt.
- **The link lost during a burst:** 26.5, and panels 21 and 22.
- **Always On** (panels 25 and 26). The app draws no second design. With the wrist down (`isLuminanceReduced`) the same elements stay, dimmed by the system, with two changes: the main button is drawn as its outline in every state, so no large filled area stays lit; and a running burst shows "Burst" without its count, because the count is not updated while the wrist is down and a stale number would be wrong. A countdown is as in 1.0.0: the text and Cancel Timer stay, and the taps on the wrist continue (`docs/design/watch.html`, "Always On"); how often the system redraws it is device check 29. The chip's age changes once a minute, which Always On allows. Raising the wrist shows the current state at once. Nothing on this screen needs hiding for privacy: it shows no photo and no detail of one.
- **Comps to redraw at integration:** `docs/design/watch.html` and `screens/watch-*` gain these states, and lose the 1.0.0 screens that show the result as a second status line.

### 26.8 The largest text size in the watch UI tests (issue 198)

Fixed first, before any layout of issue 171 is built, so that the new layouts are proven at the size they claim.

- **What exists.** `testTheLargestTextSizeScrollsToEveryControl` and `testTheDelayListAtTheLargestTextSize` launch with `-UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityXXXL`. In the CI run of pull request 89 their helper found every control hittable at once and never swiped, on watchOS 26 and 27.2. Either the size was not applied (an assumption: watchOS may not accept that argument, or that category), or `isHittable` is true for a control that is off the screen. The kept screenshots (`watch-largest-*`) show which.
- **How the size is applied.** In this order, stopping at the first that the proof below accepts: (1) the launch argument with the largest category the watch's own Settings offer for that case size, read from the Simulator's Text Size screen and recorded in `docs/TESTING.md`; (2) the Simulator's own text-size setting, set by the test script before the run and restored after it; (3) a debug-only launch argument of the watch app, `-NopeSimulatedTextSize <name>`, which sets `dynamicTypeSize` on the root view, as `-NopeSimulatedPhone` sets the phone. Whichever is used is named in `docs/TESTING.md`, and is the one way every watch test applies a text size.
- **How it is proven.** Each test that claims the largest size first asserts it: the status line's frame is taller than the same element's frame in a launch at the default size in the same test (measured, not typed in), and, in Debug builds, the root view's accessibility value names the size in use. A run in which the size was not applied fails with that message; it does not pass quietly.
- **Reaching a control.** The helper stops trusting `isHittable` alone: a control is reached when it exists and its frame lies inside the app window's frame. The helper swipes until then, fails after ten swipes, and returns how many swipes it made. On 40 mm at the largest size the last control of the column (Delay) needs at least one swipe: the test asserts a count of one or more, so a layout that stops scrolling, or a size that stops being applied, fails. The same assertion is made for the last option of the Delay list.
- **Which states.** At the largest size, on 40 mm and 49 mm: every state of 26.3 passes the audit on its first screen; the unreachable state, the countdown and the running burst are also scrolled to their last control and audited there; the Last Photo sheet is opened from its row and scrolled to its last line. Right to left gets the same helper.
- **Accessibility of the fix itself:** none; no interface changes. The debug argument exists only in Debug builds.

## 27. Shooting Modes (issue 172)

Figure: [release-1.1/shooting-modes.html](release-1.1/shooting-modes.html).

- **The row.** Settings › Camera gains a navigation row, Shooting Modes, after Focus on Faces, with the value "All" or "5 of 6" and the explanation "Choose the modes in the camera's row."
- **The page** lists the six modes in the row's order, each with a one-line description (string 170) and a switch. All are on by default. **Single has no switch: it shows the value "Always Shown"**, with the footer "Single is always shown, so the camera always has a mode." A value in place of a switch is the pattern section 2 uses for a setting that cannot be changed; a disabled switch that is on reads as a fault.
- **What hiding does.** A hidden mode leaves the camera's row and nothing else. Its settings are kept. It stays available where it is reachable today without the row: Siri and Shortcuts, the watch's Delay, Live Activities. The order of the row never changes, and the row cannot be edited on the camera screen.
- **The current mode.** Hiding the mode the camera is in switches the camera to Single. An interval or astro series that is running continues to its end. A mode chosen from elsewhere while it is hidden (a preset, Shortcuts) is shown in the row while it is the current mode, and leaves the row when another is chosen: the row always shows the mode the camera is in.
- **With only Single shown** the row stays, with its one word, so the layout does not change (panel D).
- **Stored** as `NopeSettings.hiddenDriveModes`, a set that can never hold Single, with the other settings: it survives updates, is cleared by Factory Defaults, is part of the Lock Screen camera's settings copy, and is not stored in presets (applying a preset never changes which controls exist).
- **Search:** "modes", "hide", "drive", and each mode's name.
- **VoiceOver** reads each switch with the mode's name, its description as the hint and its state; Single reads "Single, always shown". On the camera, the row's order follows the visible modes.
- The rule that decides the row (`DriveModeVisibility.shown(hidden:current:)`) is a pure function in `NopeCore`.
- **A mode this device does not offer** (added 2026-11-29). Bracket and Astro are offered only where the device supports them (`DriveWord.offered`). The page lists the modes this device offers, and the value counts those: "All" when none of them is hidden, otherwise "4 of 5". A stored choice for a mode the device does not offer is kept and not shown. The Lock Screen camera reads the same set from its settings copy.
- **VoiceOver values:** the row reads "Shooting Modes, 5 of 6", then its explanation; nothing is announced when a switch changes beyond the switch's own state. Hiding the current mode from Settings switches the camera silently: the camera is not on screen, and the row says the mode when the person returns.
- **Largest text size and right to left:** each mode's description wraps under its name and the switch stays on the first line; "Always Shown" moves under Single by the rule of section 28.
- **Changed 2026-12-05 (issue 214, section 45):** Astro leaves the camera's row and becomes a switch in Interval Shooting, so the page lists five modes at most ("All" or "4 of 5"), and string 170 loses its Astro part. The group that builds this page reads the modes from the row's own list, so nothing in its rule changes.

## 28. Settings rows: one alignment rule (issue 173)

Figure: [release-1.1/settings-rows.html](release-1.1/settings-rows.html), panels A to C.

- **A navigation row with a value** (Fast Shutter, Viewfinder Overlays, Shooting Modes and the rest): the title is at the leading edge; the value and the chevron are on the title's first baseline at the trailing edge; the explanation and any note run under the title at the row's full text width. The chevron is centered on the title's first line, not on the row.
- **A row with a choice** (Pinch, Dim After): the choice is a menu on the trailing side (`Picker` with the menu style), its value on the title's first baseline and its mark at the same trailing edge as a chevron. Every section does it the same way. (Corrected 2026-11-29: in the released 1.0.0, Pinch, Dim After and Burst Limit are already menu pickers, `pickerStyle(.menu)`, whose label holds the title and the explanation; what the issue reports is where the system puts the menu's value for such a label. The choices and their words do not change: Switch Lenses and Off for Pinch, and Dim After's own list. Panel A of the figure draws this: the menus' values and the chevron sit at the middle of their rows, below the title's line. It is a sketch from the code, not a capture.)
- **Two shared edges:** every row's title and explanation start at the same leading edge, and every value's mark ends at the same trailing edge.
- **At the largest text sizes** the value moves under the title, leading-aligned, as the system does; the chevron stays on the title's first line.
- **Build:** one component, `SettingsValueRow`, in a new `NopeUI/SettingsRows.swift`, used by `pageRow` and by the choice rows; `PinchSettingRow` and `DimAfterSettingRow` become uses of it. The Burst Limit row is not converted: it is removed (section 32).
- **Accessibility:** a row is one element, read as title, value, then explanation, as today. A menu row has the system's button trait and "double-tap to choose" behavior.

## 29. Show Steady Hint (issue 178)

Figure: [release-1.1/settings-rows.html](release-1.1/settings-rows.html), panel D.

- **Decided (owner):** a switch in Settings only, on by default. No tile in Q.
- **The row:** Settings › Screen, after Show Processed Marker: "Show Steady Hint", with the explanation "Shows “Hold it steady or use a tripod.” when the shutter is slow for hand-holding." (string 172).
- **Off** hides only that hint on the camera screen. The readout, Photo Details and every warning are unchanged, and so is the tripod advice in Bracket Settings and on the comparison screen, which are instructions.
- **Stored** as `NopeSettings.showsSteadyHint`, kept across updates, turned on by Factory Defaults, with the scope and the Shortcuts availability of Show Processed Marker (whatever that switch has, this one has). `CameraModel.showsSteadyHint` gains the setting as a condition; the rule that decides when a shutter is slow is not changed.
- **Search:** tripod, steady, shake, blur, hint.

## 30. Clean view: the swipe area, the guide page, the bars (issues 166, 174, 175)

Figure: [release-1.1/clean-view.html](release-1.1/clean-view.html).

### 30.1 The swipe in the empty area (issue 166)

- A vertical swipe of at least 60 pt that is more vertical than horizontal, the same rule as on the picture (`ViewfinderGestures.swipeDistance`), also toggles clean view when it starts in the empty area below the picture, or beside it in the column layout: down hides the controls, up shows them.
- **Never on a control.** The gesture is on a layer behind the controls, so a touch that starts on the shutter, Q, Last Photo, a drive word, a lens or any other control is that control's. Nothing about any control changes.
- **A margin of 24 pt** at the bottom edge is left out, for the system's Home gesture.
- **Off** in the scrolling layout at the largest text sizes, as the picture's swipe is; off while Q is open; never on Q or its tiles.
- VoiceOver, Voice Control and Switch Control keep the Hide Controls and Show Controls buttons. The swipe is a shortcut only.
- **What the empty area is.** Everything of the camera screen outside the picture that is not a control: the space around and between the controls in the rows below the picture (or in the column beside it), and, in clean view, the whole shutter row apart from the shutter and Show Controls. The band above the picture is not part of it (the status line, and the system's own swipes from the top edge). A touch that starts in a row's gap between two controls counts; one that starts on a control's 44 pt target does not, even outside its visible shape.
- **The same result as on the picture.** The swipe sends the same action as the picture's (`setCleanView`), so the animation, the Reduce Motion behavior, the haptic and the VoiceOver announcement, where the picture's swipe has them, are the same; nothing new is announced. A sideways drag, or one shorter than 60 pt, does nothing, and the drive strip still scrolls sideways under a drag that starts on it.
- **Also off:** while a dial, the exposure control or a mode card is open over the rows (the touch is theirs), and while a sheet is presented. In the Lock Screen camera it works as in the app.

### 30.2 The status bar and the Home indicator (issue 175)

- While clean view is on, the camera screen hides the status bar (`statusBarHidden`) and the Home indicator (`persistentSystemOverlays(.hidden)`). Both return when the controls return, and on every other screen.
- One pure rule decides both, shared with Night Mode (section 31): `SystemBarsRule` in `NopeCore`. On the camera screen the bars are hidden when clean view or Night Mode is on; in the Last Photo viewer, when Night Mode is on.
- **The picture does not move.** The camera's layout keeps the top inset it had with the status bar showing (the larger of the remembered inset and the current one), so nothing shifts on a device whose safe area changes when the bar hides. The change is the system's fade; with Reduce Motion nothing slides.
- Warnings about the photo stay where they are and do not move into the space the bar leaves.
- Start in Clean View opens with the bars hidden. iPad: the same, in Split View and Stage Manager where the system allows it (device check 31).
- What iOS always shows stays: the Dynamic Island and the camera-in-use dot. The system's swipes keep working.
- **The rule, in full.** `SystemBarsRule` takes the screen (camera or viewer), clean view and Night Mode, and returns two values: whether the status bar is hidden, and whether the Home indicator is asked to hide.

  | Screen | Clean view | Night Mode | Status bar | Home indicator |
  | --- | --- | --- | --- | --- |
  | Camera | off | off | shown | shown |
  | Camera | on | off | hidden | hidden |
  | Camera | off | on | hidden, with the indicator of section 31 | hidden, as in 1.0.0 |
  | Camera | on | on | hidden, with the indicator of section 31 | hidden |
  | Viewer | either | off | shown | shown |
  | Viewer | either | on | hidden, with the indicator of section 31 | hidden, as in 1.0.0 |

  Every other screen is outside the rule and keeps what 1.0.0 does. A sheet over the camera (Settings, Presets, Appearance, Photo Details) does not set the bars itself; on iPhone the system is expected to keep the camera's choice while a sheet is over it (to confirm on the Simulator in the first build step, `SystemBarsUITests`). A full-screen cover (Pro Tools, Compare) shows the system's status bar as in 1.0.0, in Night Mode too.
- **The Home indicator is asked to hide, not hidden outright.** `persistentSystemOverlays(.hidden)` is a request: iOS fades the indicator a moment after the last touch and shows it again when the screen is touched, as it already does in Night Mode in 1.0.0. The app never defers the system's edge gestures (`defersSystemGestures` is not used), so one swipe up from the bottom edge goes Home, as always. How long the fade takes, and that the first swipe works, are confirmed by eye in device check 31. A UI test cannot see the Home indicator: the rule's unit tests and the device check cover it.
- **The kept top inset** is remembered for the window's current size and orientation and forgotten when either changes, so a rotated iPad or a resized window never keeps a stale inset. On a device whose safe area does not change when the bar hides (a Dynamic Island or a notch), nothing needs keeping and nothing is added.
- **Assistive technologies.** Hiding the status bar removes the system's time, signal and battery from VoiceOver's elements on that screen. In Night Mode the app's own indicator reads the time and battery (section 31); in clean view without Night Mode nothing replaces them, by design: clean view shows the picture and the shutter. Notification Center and Control Center stay reachable from the top edge, and Home and the App Switcher from the bottom edge, with VoiceOver's own edge gestures; that is the system's behavior and is confirmed in device check 31 with VoiceOver on. Voice Control and Switch Control are not affected: neither bar is one of the app's controls.
- **States:** Start in Clean View (hidden from the first frame of the camera; the launch screen itself shows the system's bar, as it must); leaving the app and returning (the rule is applied again; nothing is stored); the Lock Screen camera (the same rule; what iOS allows there is device check 32); iPad in a resizable window, where iPadOS may keep its own window controls and bar (nothing is forced; the picture still does not move); first run, camera access declined and no camera (not the camera screen's ready state: the bars show).

### 30.3 The guide page (issue 174)

- A page, "Hide the Controls", after Lenses, so that the two pages about gestures on the picture are together: page 5 of 8. The page order is the enum's order; its raw values are not stored (`GuideInvitation` stores one Boolean).
- Text (string 174): "Swipe down on the picture, or on the empty space below it, to hide everything except the shutter. Swipe up to bring the controls back. While the controls are hidden, the status bar is hidden too. Hide Controls in the Quick Menu and the Show Controls button do the same. Warnings about the photo always show. With VoiceOver or Switch Control, use the Hide Controls and Show Controls buttons."
- The words "or on the empty space below it" ship only with issue 166, and the status bar sentence only with issue 175: the page describes what the same release does. Each form is a whole string, never a sentence joined on: string 174 with both, string 213 without issue 166, string 214 without issue 175, and with neither the text is string 213 without its third sentence.
- The page's title is a heading, its text one element, then the link, then the page number, as on the other pages. The illustration is decoration and is hidden from VoiceOver, as the others are. The link has the guide's existing hint and closes the guide before Settings opens at the row.
- In the column layout the empty space is beside the picture, not below it; the page's words stay "below it", because the guide's illustration and the phone's upright layout are the common case, and the Hide Controls button is named for everything else.
- A link, "Start in Clean View", to its Settings row, through the page's existing `link`.
- The illustration, in the guide's style: the picture with a downward arrow and the shutter below it; legible at the largest text size, in light and dark, red in Night Mode.
- The guide's page count changes from 7 to 8 in the UI tests, `docs/TESTING.md` and the support page.

## 31. Night Mode: the app's own time and battery (issue 176)

Figure: [release-1.1/night-status.html](release-1.1/night-status.html).

- **Decided (owner):** Night Mode hides the status bar and shows the app's own time, in the person's 12- or 24-hour format, and battery, in steps of 5% with the charging state, in red.
- **Where the bar hides:** the camera screen and the Last Photo viewer, the screens where Night Mode already hides the Home indicator. It returns when Night Mode turns off. Clean view hides it too (section 30); either is enough.
- **The indicator** is drawn in the band the status bar leaves: the time at the leading side, the battery at the trailing side, beside the Dynamic Island, where the system showed them. It covers no part of the picture and no warning, and nothing else moves.
  - Time: `Date.FormatStyle` with hour and minute, which follows the 12- or 24-hour setting; updated on the minute (`TimelineView(.everyMinute)`).
  - Battery: the percentage and a battery outline filled to the level, from `DeviceStatus.battery` (the level iOS reports, in steps of 5%), and a bolt while charging. Where the level is unknown (the Simulator), the battery part is not shown.
  - Color and size: Night Mode's text red, `caption` weight semibold, digits monospaced so the time does not shift. It stays red in Low Power Mode and at a low charge; the existing Battery Low warning is separate and unchanged.
  - No signal strength: an app cannot read it.
- **Only in Night Mode.** In clean view without Night Mode the bar is hidden and no time is shown. In clean view with Night Mode the indicator stays.
- **VoiceOver** reads one element, first on the screen: "10:42 PM, battery 45 percent, charging" (string 175). It is not marked as updating often.
- **Sideways and iPad:** the same two corners of the window.
- **The Lock Screen camera** uses the same screen, so the same rule; what iOS allows there is device check 32.
- **Build:** `SystemBarsRule` and `NightStatus` (the label and the fill, from a time and a `BatteryReading`) in `NopeCore`; a new `NopeUI/NightStatusIndicator.swift`. The viewer's two lines are added by the group that has `PhotoViewer.swift` in that wave.

The states and measures, so that nothing is left to the build:

- **The two parts.** Leading: the time. Trailing: the percentage, then the bolt while charging, then the battery outline. Right to left the two sides swap, as the system's bar does, and the trailing group keeps its order mirrored.
- **The battery outline:** 24 by 12 pt with a 3.5 pt corner and a 1 pt line, a 2 by 4 pt cap on its end, and an inner bar inset 2 pt whose width is the level's share of the inside, never under 2 pt while the level is above 0. Outline, bar, bolt (`bolt.fill`) and text are all the night text red. It scales with the text (`@ScaledMetric`, relative to `caption`).
- **The level shown** is the reported level as a percentage rounded to the nearest 5; a level above 0 that would round to 0 shows 5%. iOS reports the level in steps of 5% today, so the rounding only makes the rule exact for the unit tests.

  | Battery | Shown | VoiceOver (string 175) |
  | --- | --- | --- |
  | 45%, not plugged in | 10:42 PM · 45% and the outline | "10:42 PM, battery 45 percent" |
  | 80%, plugged in | 22:42 · 80%, the bolt and the outline | "22:42, battery 80 percent, charging" |
  | 100%, plugged in | 100%, the bolt and the full outline: iOS reports plugged in, not whether it is still charging, and the bolt means plugged in, as in the system's bar | "…, battery 100 percent, charging" |
  | 10% or less, not plugged in | The same red, no other color, no blinking. The Battery Low warning, where 1.0.0 shows it, is separate and unchanged | As the first row |
  | Low Power Mode | No sign of its own: the system marks it with yellow, which Night Mode cannot show. The Battery Low warning names Low Power Mode where it shows | As the first row |
  | Level unknown (the Simulator), or a device without a battery | The time alone; no percentage, bolt or outline, and no placeholder | "10:42 PM" |

- **Time:** the locale's short time with hour and minute ("10:42 PM", "22:42"), following the person's 12- or 24-hour setting even when it differs from the locale's default, with the locale's own digits. It changes on the minute and when the system's clock, time zone or 12- or 24-hour setting changes. No seconds and no date.
- **Where it sits.** Inside the band above the picture that the status bar leaves (the kept top inset of section 30.2), centered on that band's height, which on a phone with a Dynamic Island or a notch is the island's center line (by eye, device check 32). On such a phone (a top inset of 44 pt or more in the upright window) each part is centered in the outer third of the width on its side, clear of the island and of the screen's rounded corners. On iPad, and on a phone without an island or notch, the time is `NopeSpace.m` (16 pt) from the leading edge and the battery the same from the trailing edge. The indicator is never drawn over the picture, a warning or a control, and takes no taps.
- **Held sideways on iPhone** the camera's interface stays upright in the window and its controls turn in place (`UprightUnit`, as in 1.0.0); the indicator does not turn and stays in the same band, as the system's bar does for this app. On iPad it is at the top of the window in every orientation and window size.
- **Text size.** `caption` semibold with monospaced digits, following Dynamic Type up to `xxxLarge`. The band's height is the system's and does not grow, so above that size, and wherever a part would be wider than its third or taller than the band, the part is scaled down to fit and never wraps or moves into the picture; at the accessibility sizes a touch and hold shows it in the Large Content Viewer, with the words of string 175.
- **With clean view:** unchanged; it is the one thing besides the picture, the shutter, Show Controls and warnings that clean view shows in Night Mode (panel D).
- **With a theme (section 13):** Night Mode draws with Standard's night colors, so the indicator is the same red on black whatever theme is chosen.
- **Under other things:** a sheet over the camera leaves the indicator showing in the band above the sheet's top edge on iPhone; the privacy cover of section 10 covers it with everything else; a full-screen cover (Pro Tools, Compare) is not the camera screen, so it shows the system's bar as in 1.0.0 and no indicator.
- **When it appears and goes:** with Night Mode, at once, with the fade the rest of Night Mode uses and no movement; Reduce Motion needs nothing more. Turning Night Mode on from Control Center or from Q is the same.
- **VoiceOver and the others.** One static element, first in the camera screen's order, with string 175 as its label and no value, hint or action; not a button. It is not announced when the minute changes. Voice Control shows no name for it (nothing to activate). Differentiate Without Color: charging is the bolt, the level is the number and the bar.
- **Battery use.** The time is drawn by `TimelineView(.everyMinute)` only while the indicator is on screen; the battery comes from the reading the app already refreshes when iOS reports a change (`DeviceStatus`). Nothing polls.

## 32. Burst without a Burst Limit (issue 180)

No figure: a setting is removed.

- **Decided (owner):** the Burst Limit setting is removed. Start Burst stays. Siri and Shortcuts keep their own photo count.
- **Burst then works one way:** hold the shutter for a burst and let go to stop; a tap takes one photo. Start Burst (the button, the VoiceOver action, Voice Control, and the watch by section 26.5) starts a burst that the shutter, Stop or a hardware release ends.
- **Removed:** the Settings row and its search entry, `NopeSettings.burstLimit`, `BurstLimit`, `BurstStart.limited` with its progress and result fields ("n of m" on the burst card and in VoiceOver).
- **People who set a limit in 1.0.0:** the stored value is ignored and deleted at first launch. Nothing else changes for them except that a press no longer takes a fixed count. CHANGELOG, under Removed, says so and names what to use: hold, or Start Burst.
- **The Accessibility screen's sentence** is one string today: "Timer sets a self-timer of 3 or 10 seconds. In Burst, hold the shutter, use Start Burst, or set a Burst Limit so one press takes the series. VoiceOver says each second of the countdown." It becomes: "Timer sets a self-timer of 3 or 10 seconds. In Burst, hold the shutter, or use Start Burst to take photos without holding. VoiceOver says each second of the countdown." (string 173; only the middle sentence changes). The accessibility page of the site is updated with it (its sentences are checked against that screen).
- **Every mention** goes: the Honesty and Localizable strings, `docs/ARCHITECTURE.md`, `docs/BUILDING-AN-INTERFACE.md`, `docs/TESTING.md`, the guide, the support page, the store text, and the design files named in section 24.
- **What takes its place, by surface** (added 2026-11-29). Nothing new is added anywhere: each surface keeps what it has without a limit.

  | Surface | With a limit in 1.0.0 | In 1.1.0 |
  | --- | --- | --- |
  | Burst card, before a burst | "Fast burst · 10 photos", "A press takes 10 photos. Press again to stop." | The card without a limit, as today: the speed, and Start Burst |
  | Burst card, running and after | "3 of 10", "Press to stop", "4 of 10 photos saved" | "Photos taken: 12", and the summary "12 photos saved" with the time and the rate, as today |
  | Shutter, VoiceOver | "Burst, fast, 10 photos."; "Double tap to take 10 photos. Double tap again to stop." | The value and the hint without a limit, as today; Start Burst stays a VoiceOver action |
  | Accessibility screen | "…or set a Burst Limit so one press takes the series." | String 173 |
  | Settings and its search | The Burst Limit row and its search entry | No row and no entry; no other row takes its keywords |
  | Siri and Shortcuts | A request's own photo count (`BurstStart.counted`) | Unchanged: the count is the request's, never the setting's, and its answers do not change |
  | Apple Watch | Take Photo took one photo in Burst, whatever the limit | Start Burst and Stop (section 26.5); the limit's case in `WatchTests` goes |
  | Lock Screen camera | The limit, from the settings copy | Hold, or Start Burst; the key leaves the copy |
  | Live Activity for a burst | The count taken | Unchanged |

- **Strings removed** from the catalogs with their comments: the row's title, its choices and its explanation; the two shutter values and the hint with a count; the two card titles with a count and "A press takes %lld photos. Press again to stop."; "%1$lld of %2$lld"; "Press to stop"; and "%1$lld of %2$lld photos saved" in the Honesty catalog. The translator comments of the strings that stay no longer name Burst Limit.
- **The stored value** is removed from the app's settings and from the Lock Screen camera's settings copy at the first launch of 1.1.0, before the camera starts. A preset saved in 1.0.0 can hold a limit (`SettingsPresets`): the preset still opens and applies, the limit in it is ignored, and it is not written when the preset is saved again. Nothing tells the person at launch: the change is in "What's New" and the CHANGELOG, not in an alert.

## 33. Q: the Presets tile at the same size as the others (issue 167)

Figure: [release-1.1/presets-tile.html](release-1.1/presets-tile.html). **Needs owner sign-off before build, as every change to Q does (decision 57).**

- **The cause:** the value "None Saved" does not fit beside the tile's symbol at the default text size, so `QuickTileGrid` puts the symbol above the value and the tile grows by a line.
- **The change:** the tile's value is "None" when no preset is saved, and "2 Saved" as today when some are. Nothing else about the tile changes: its place, its symbol, what it opens.
- VoiceOver's value stays in full: "None saved", "2 saved". The Presets row in Settings keeps "None Saved"; the tile and the row get their own strings (today they share one).
- At larger text sizes the existing rule applies: names and values wrap only between words, nothing is cut, and the symbol may go above the value where it must.
- If "None" still does not fit on a supported device, the tile's spacing is not changed without a second sign-off: the test's measurement is recorded and put to the owner.
- **In the code** the tile and the row already have their own functions (`QuickControlsText.saved` in `QuickControls.swift`, `PresetText.savedCount` in `PresetsScreen.swift`) that share one catalog entry. Only the tile's function changes, and the Settings row needs no edit. "None" gets a catalog key of its own with a translator comment that names the Presets tile, because the bare word may be translated differently elsewhere. The tile's VoiceOver value is set apart from its shown value ("None saved", "%lld saved", string 178), with plural rules.
- **States:** no preset ("None"); one ("1 Saved"); several ("2 Saved"). Night Mode, right to left and the accessibility list show the same value text.
- **With the Appearance tile.** Presets and Appearance share the last row of Q, and a row is as tall as its tallest tile, so this issue's equal heights also depend on the Appearance tile's value (13.10, "Its value, and the tile's height").

## 34. Honesty: the App Store's totals (issue 168)

- One sentence beside the Share with App Developers line on the Honesty screen, the same as the privacy policy's: "The App Store gives the developer totals from Apple's own records, such as how many times the app was viewed in the store and downloaded. The app itself sends nothing." (string 176).
- Search keywords: "App Store", "downloads".
- Kept in step with the policy: the site check that compares the policy's sentences gains this one.

## 35. The pronunciation, and the full name (issue 183)

- **Decided (owner):** documents and Settings say "Photivra Nope Camera"; "nope." is for branding only. The pronunciation is written "Photivra (foh-TIV-ruh, /foʊˈtɪvɹə/)".
- **One string, used unchanged** (string 177), as a short line of its own directly under the full name: on the About screen; on the site's home page under the app's name, and on the support page; and as the second line of the App Store description. A site check compares the three sources, so they cannot drift.
- **VoiceOver:** on the About screen the line is hidden from assistive technologies, because the name is read on the line above it. On the site the respelling is text and the IPA is marked `lang="en-fonipa"`.
- **The sweep:** every Settings row title, explanation and footer, the guide, the Honesty screen's explanations, and the documents follow the rule of section 24. Where the full name makes a tight string too long, the sentence is shortened; it does not go back to "nope.".
- **Kept as "nope.":** the Home Screen name, the wordmark, the camera screen's branding, Siri phrases and permission prompts (they quote the name the person says or sees under the icon).
- **The watch** says "the app" (section 26.3).
- Every changed string is checked at the largest text size and on the 40 mm watch; translator comments are updated; UI tests that match the text are updated with it.
- AGENTS.md, "Name and wordmark", is brought in step: the sentence "the rest of the interface keeps "nope."" becomes "Settings, the guide and the Honesty screen use the full name too; the camera screen's branding, Siri phrases and permission prompts keep "nope."" (plan, 3.57).
- **Which screens the rule covers** (made exact 2026-11-29, for the localization check). The rule is about sentences, not screens: a sentence that names the app says "Photivra Nope Camera" wherever it is shown, and that includes the Honesty catalog's sentences on the Welcome screen ("nope. never connects to the internet…"), in the camera's sheets (Astro Settings, Bracket Settings, Interval Settings), in the viewer and in Photo Details. "nope." stays only as the wordmark (the Welcome screen's and the camera's), under the icon, and inside a quoted Siri phrase or permission prompt. The check's allowed list is those cases and no others. Confirmed by the owner on 2026-11-29 (plan, decision 64).
- Exception for 1.1.0 (owner, 2026-12-07): the strings in `App/Shared` (Siri answers, Shortcuts descriptions, the Live Activity and the Open nope. control) keep "nope."; issue #227 rewords them in 1.2.0.

### 35.1 The Astro sentence (issue 197)

Part of group K's sweep in 1.1.0 (decided by the owner on 2026-11-29; plan, decision 61). **The wording below was approved by the owner on 2026-11-29 (plan, decision 62).** It is read once more in the built app with the other Honesty strings (decision 26).

- **Today** (`AstroText.honesty` in `AstroControls.swift`, the Honesty catalog; shown at the head of Astro Settings): "nope. takes single RAW frames one after another and saves each one as its own photo. It doesn't stack, merge or process them: stack them in other software."
- **What is true** (read from the code on `int-1.1.0`; issue 197 gives the lines). Astro is offered only on a lens that can capture Bayer RAW, and each frame is one exposure. Each frame is saved with the save settings unchanged, so in the formats the person chose: with RAW off, the saved file is a HEIF or JPEG copy that the app developed. "RAW frames" and "doesn't … process them" are then both false.
- **Approved** (string 255): "Photivra Nope Camera takes single frames one after another and saves each one as its own photo, in the formats you chose. It never stacks or merges them: stack them in other software." It is the issue's sentence with the full name, by the rule above: it is Honesty text in a sheet, not branding.
- **Considered and not chosen:** (b) two sentences chosen by the formats, keeping "RAW frames" and "doesn't process them" while RAW is the only format: more exact in that one case, but two strings to review and translate, and "doesn't process them" is still wrong for RAW with a copy; (c) naming the capture, "each frame is one RAW exposure, saved in the formats you chose": true, but it invites the reading that the saved file is RAW.
- **With it:**
  - the string's translator comment becomes: "Explains the night sky (astro) helper. Must not claim more than the English: each frame is a single exposure saved on its own, in the formats the person chose (RAW, HEIF or JPEG), and frames are never combined. Do not say the frames are RAW or unprocessed. Honesty wording: a fluent human must review every translation before release.";
  - the comment on the word "Astro", which is one key used in `AstroControls.swift`, `DriveStrip.swift` and `SettingsSearch.swift`, says "which takes a series of single frames for stacking in other software";
  - the comment on the Live Activity's title in `App/Shared/SeriesActivity.swift` says "which takes a series of single frames";
  - the manual topic `astro` goes back to quoting the string with `{ui:…}` ([manual-1.1.md](manual-1.1.md), section 19);
  - the UI and unit tests that match the sentence are updated, and a unit test asserts that an Astro frame is saved in exactly the chosen formats, for RAW only, RAW with a copy, and a copy only.
- **Not changed:** the code's own documentation that says the helper captures "single Bayer RAW frames" (`AstroHelper.swift`, `docs/ARCHITECTURE.md`) describes the capture and is true.
- **Looked at for the same fault** (2026-11-29): the Burst, Bracket and Interval sentences, the Lock Screen camera's text, the Siri answers and the watch's strings make no claim about RAW. One other sentence does: the format chip's explanation on the camera, "Each photo is one frame from the sensor, saved as RAW with as little processing as this phone allows. HEIF and JPEG copies are developed from it.", is shown on any lens that captures RAW; whether it is also shown when RAW is not among the chosen formats, where "saved as RAW" would be false, is checked in `FormatChip.swift` by group K, and the sentence is reworded in K's sweep if so (decided by the owner on 2026-11-29; plan, decision 65). The reworded sentence is Honesty text: K drafts it by the pattern of string 255 (what is saved follows the chosen formats; one frame, never merged), adds a unit test for which sentence shows with RAW on and off, and it is read in the Honesty review.

## 36. Light Meter (issue 184)

Figure: [release-1.1/light-meter.html](release-1.1/light-meter.html). **Changed by the owner on 2026-11-29: there is no research phase and no feature flag. This feature is built in 1.1.0 and is on by default; section 40 gives its default and the device check that can still take it out, and holds wherever this section says "if R…", "only if" or "if built".** Decision 59: built, opened from Pro Tools, no tile in Q.

### 36.1 What it is, and what it is not

- **What it measures:** the light reflected from the scene, as the camera's own exposure meter reads it through the selected lens. The app already receives this reading: the camera reports how far the current exposure is from the meter's (`exposureOffset`, in stops), and the app already shows that number on the dial. From the current ISO, shutter time, the lens's fixed aperture and that offset, the scene's exposure value follows by arithmetic: EV at ISO 100 = log2(N² / t) − log2(ISO / 100) + offset, with the sign as `AutoShutter` already uses it.
- **Whole scene or a spot:** the Metering choices the app already has (Whole Frame, Center, Spot) apply. Spot is the area iOS meters around the focus and exposure point. iOS does not say how large it is; it is not a one-degree spot, and the design does not call it one.
- **What it is not:** it is not an incident meter (it does not measure the light falling on the subject), and it assumes an average scene, as every reflected meter does: snow, backlight or a dark stage mislead it. It is not calibrated against a reference by Apple's documentation or by the project. Flash is not measured. Below and above the camera's range it has no reading.
- **What it adds:** no image processing, no saved data, nothing written to a photo, no network.

### 36.2 On the camera: the meter scale

- With the Manual bar open and the shutter or the ISO set by hand, a scale from −3 to +3 stops in thirds shows under the readouts, with a marker and the number ("+1.3"). Beyond 3 stops the marker stays at the end and the number keeps counting ("+4.7 ›").
- Within a sixth of a stop of 0 the marker is teal: the exposure matches the meter, a fact the app reads from the camera.
- In full auto the scale is not shown: the camera already exposes to the meter.
- VoiceOver: "Meter, 1.3 stops over", "Meter, 2 stops under", "Matches the meter" (string 181); not announced as it changes, read on focus.

### 36.3 The Light Meter sheet

- **Opened from Pro Tools:** a row "Light Meter" under Metering. Not from Q.
- **The reading:** "EV 8.9", "at ISO 100 · reflected light", over the live picture with the metered area outlined. Hold keeps the reading; Resume returns to live.
- **For This Photo** (only when a manual value is set): the current values and the offset, then one line per manual value that would bring the meter to 0 by changing that value alone ("1/640 s at ISO 400", "ISO 160 at 1/250 s"), each with Use, which sets that manual value. A value the lens cannot reach is shown without Use.
- **For Another Camera:** Film or Sensor ISO (25 to 6400 in thirds), then either Aperture (f/1 to f/32 in thirds) or Shutter (30 s to 1/8000 s in thirds) chosen by the person, and the other one worked out: the nearest third of a stop in large type and the exact value under it. These choices are kept for the session only.
- **Out of range:** "Too dark to meter" or "Too bright to meter" with the warning symbol, and no number, when the camera is at the end of its range and the offset cannot reach the meter.
- **What This Measures:** the limits of 36.1 in plain words on the sheet itself (string 180), and an entry on the Honesty screen.
- **Accuracy** is stated only as R16 measured it, for the devices tested ("within about a third of a stop of a reference meter on the devices tested", only if that is what was measured). Until then the sheet says it is not calibrated against a reference.

### 36.4 Build notes and accessibility

- The arithmetic is a value type in `NopeCore` (`LightMeter`): EV from a reading; a shutter or an aperture for a given ISO; the nearest third of a stop from the standard series; the suggestions. Unit tested against a table of known exposures (ISO 100, f/16, 1/125 s is EV 15).
- The sheet is a new `NopeUI/LightMeterSheet.swift`; the scale a new `NopeUI/MeterScale.swift`. It reads `ManualControlsModel`'s reading; no new hardware call.
- Every value has a label and a unit for VoiceOver; the scale is one adjustable-free element with its value; Use buttons name what they set ("Use 1/640 second"). Teal and amber always come with words. Night Mode: red. Audits at the default and the largest text size.

### 36.5 States and details the build needs

Added 2026-11-29 by the audit of the build groups.

- **The row in Pro Tools** is a navigation row, "Light Meter", in the section that holds Metering: after the Metering menu, or first in that section on a device with one metering choice. It pushes the Light Meter page inside the Pro Tools sheet (the back button of the figure).

| State of the page | What it shows |
| --- | --- |
| Full auto (no manual shutter or ISO) | The reading, Metering, For Another Camera, What This Measures. No For This Photo |
| A manual shutter or ISO | The same, with For This Photo above For Another Camera |
| Held | The reading and every value worked out from it stay as they were, with "Held" beside the reading; the button reads Resume. The live picture keeps running |
| Out of range | String 182 with the warning symbol in place of the number. For This Photo and For Another Camera are not shown |
| The camera is not running (starting, in use by another app, paused) | The camera's own message in the picture's place (`SessionStatusView`), no reading, and neither of the two sections |

- **Metering** on the page is the app's Metering setting itself, the menu Pro Tools has; changing it here changes it there.
- **For Another Camera: which value is worked out.** A segmented row, Calculate, with Shutter and Aperture (string 246); Shutter at the start of a session, with ISO 100 and f/8. The value that is worked out is in large type and has no menu; the other two are menus. A result outside 30 s to 1/8000 s, or f/1 to f/32, is shown as the exact value alone, without the "nearest third" line.
- **Use** reads "Use 1/640 second" to VoiceOver (string 246, with the value spoken in full). After Use, the suggestions are worked out again from the new value.
- **The scale's number** has one decimal, in the system's number format, always with its sign, and "0" when it matches. The scale is a number line and is not mirrored right to left: under is at the same end in every language; its label and number follow the layout direction. Differentiate Without Color: the match is also the number "0" and the words "Matches the meter", never the teal alone.
- **At the accessibility text sizes,** where the Manual bar becomes a list (`ManualControlsList.swift`), the scale is a row of that list: "Meter" with the number as its value and the same VoiceOver words.
- **The accuracy sentence** follows What This Measures and has one of two forms, filled from R16's table (string 247): within half a stop on every lens and light, the first; within one stop, the second. Without a go there is no sheet, so there is no third form.
- **If R16's second gate fails** (the reading does not keep updating with a manual shutter and ISO): the scale, For This Photo and strings 181 and 183 are not built, and with a manual shutter or ISO the page shows string 248 in place of the reading.
- **The privacy cover** (section 10) is drawn over this page's live picture whenever the app is not active.
- **The Honesty entry** (string 189) has the heading "The Light Meter" and is the last entry of the screen's first section; the place is confirmed in the Honesty review with the wording.
- **If it is not built** (R16 is a no-go, or decision 59 is (c)): no row, no page, no scale, no Honesty entry, none of strings 179 to 183, 189 and 246 to 248, and no mention in the store text or Help, which are gated on the same result ([marketing-1.1.md](marketing-1.1.md), M14; [manual-1.1.md](manual-1.1.md)).

## 37. Monochrome copies, and what capture speed shows on screen

**Changed by the owner on 2026-11-29: there is no research phase and no feature flag. This feature is built in 1.1.0 and is on by default; section 40 gives its default and the device check that can still take it out, and holds wherever this section says "if R…", "only if" or "if built".** Every part of the plan's 3.56 is built, the idle pause included; zero shutter lag is 37.4.

### 37.1 Monochrome (issue 188) — removed

Removed 2026-11-28 by the owner; #188 is closed (not planned).

### 37.2 What capture speed and battery work shows on screen (issues 179, 104)

Most of this work has no screen: it is measured and built by the plan (3.56). Three things are visible.

- **The burst summary** keeps reporting the rate actually reached. No wording changes.
- **"Camera paused"** (built only if R15 shows that pausing saves at least a fifth of the idle camera's measured power): after 3 minutes (provisional, set from R15) with no touch, photo, hardware press or watch request, and never during a countdown, a burst, a bracket, a series, a save or while the watch app is in use, the session stops and the picture's place shows the pause symbol and "Camera paused to save battery. Tap to resume." (string 190). Any touch, a watch request or a Siri request resumes it; a hardware button only if the check of 37.3 allows it. The touch or press that resumes takes no photo, and VoiceOver says so in the hint. Keep Screen On does not prevent the pause; a running series does.
- **Zero shutter lag** is not designed here. It is a go or no-go for the owner after R15 (decision 58), because it can save a frame from just before the press.

Nothing in this work changes a file: one full-resolution RAW photo for each frame, the same save path, the same checks and signature.

- **Burst previews (decided by the owner on 2026-12-05).** Each frame of a burst gets a screen-size preview, so the viewer can show every frame at once; the burst's last frame, which the Last Photo spot shows, keeps its full-size preview of up to 3072 px on its long side. A preview is only for the screen and is never part of a saved file.

### 37.3 The paused camera, in full, and what else is visible

Added 2026-11-29 by the audit of the build groups. Everything here is built only if the pause passes its gate (plan, 4.3).

- **One more case of a message the app already has.** Whenever the camera is not running, the app shows a symbol and a sentence in the middle of the picture, on solid black (`SessionStatusView`; BUILD-SPEC.md, 3.7, figure `camera-paused`): another app has the camera, the device is cooling down, and so on. The idle pause is drawn in the same place with the same layout: the `pause.circle` symbol above the sentence of string 190. The controls around the picture look as they do in those states. No new figure is needed.
- **What resumes it:** a touch anywhere on the camera screen, a request from the watch, or a Siri or Shortcuts request. The camera then starts as it does when the app comes back from the background.
- **The hardware buttons: a correction to 37.2.** The app takes the volume buttons and the Camera Control only while the camera runs (`CameraModel.handlesHardwareButtons`) and leaves them to the system at other times, as AVKit asks of an app that cannot respond to them. While the camera is paused, a volume button therefore changes the volume and the app does not receive the press. "A hardware button resumes it" is built, and said anywhere, only if device check 28 records that a press reaches the app while the camera is stopped. String 190 says "Tap to resume.", which is true in both cases.
- **A touch that resumes does nothing else:** the control under it is not pressed and no photo is taken. A watch, Siri or Shortcuts request for a photo resumes the camera and is then carried out, with the wait and the answers of a request that finds the camera starting (section 21, strings 149 and 150).
- **Never paused:** during a countdown, a burst, a bracket, a series or a save; while the watch app is in use; while Compare or the Light Meter page (section 36) is open; and while VoiceOver, Switch Control or Voice Control is running (decided by the owner on 2026-11-29; plan, decision 73). Their gestures do not reach the app as touches, a person who shoots with the volume buttons could not resume without the screen, and nothing important may disappear on a timer (AGENTS.md, "Motion and timing"). **Changed by the owner on 2026-12-05:** Voice Control no longer prevents the pause. The camera may pause while Voice Control is running, because the message's button has the Voice Control name "Resume" (string 245), and saying it resumes the camera and takes no photo. VoiceOver and Switch Control still never pause.
- **Assistive technologies and the paused camera.** The camera never pauses while VoiceOver, Switch Control or Voice Control is running, and turning one of them on while it is paused resumes it. The message is still a complete element, because the audit and Full Keyboard Access reach it: one button whose label is the sentence and whose hint is "Resumes the camera. Doesn't take a photo." (string 190); Voice Control's name for it is "Resume" (string 245). **Changed 2026-12-05:** for Voice Control, read this with the change above: the camera can be paused with Voice Control on, turning Voice Control on does not resume it, and "Resume" does.
- **Night Mode, the largest text sizes, right to left, Reduce Motion:** as the other messages in that place: red on black, wrapping, no animation.
- **The Lock Screen camera** follows the same rule and shows the same message.
- **Nowhere else.** The pause has no setting, no Honesty entry and no store text. Help has one topic behind the same gate ([manual-1.1.md](manual-1.1.md), `camera-paused`). If the gate fails, strings 190 and 245, the view, the rule and the topic are all left out.
- **The other parts of the plan's 3.56 add no screen, word or setting.** With signing during a burst (part 3), a frame counts as saved only when its signature is written, so the burst card's count of photos still saving covers it, and no "signing" state is shown. A lower preview rate (part 6) adds no words; the existing heat and battery warnings are unchanged.
- **Checked against the Honesty rule** (single-frame Bayer RAW, never multi-frame capture): every part of 3.56 keeps one capture for each photo and merges nothing. Two points go to the owner and are not settled here. Zero shutter lag is decision 58. And overlapping requests (part 1): if R15 finds that iOS offers overlap for RAW only through its responsive capture option, and Apple's documentation, read and cited in R15, says that option requires zero shutter lag, then part 1 is part of decision 58 and is not built without it.

### 37.4 Zero shutter lag (issue 179; decision 58, decided by the owner on 2026-11-29)

**On wherever iOS offers it, but only where the saved file stays the same single Bayer RAW frame, not merged and not processed. Where an interface of iOS would merge or process frames, it stays off on that path.** There is no setting for it and no flag.

- **What it is.** With zero shutter lag the camera keeps its most recent frames in memory while the viewfinder runs, and at the press it can hand over the frame from the moment of the press in place of one exposed a moment later. The photo is still one exposure. The frames it does not use are never saved, never leave memory and are dropped as the next ones arrive.
- **The rule at run time** (in `NopeCapture/CapturePolicy.swift`, as plain values `NopeCore` can test with a fake):
  1. The photo output reports that it supports zero shutter lag for the session as the app configures it. If not: off.
  2. The request is the app's ordinary request for one Bayer RAW photo. It is off for a bracket, a flash photo, a long exposure, Astro, manual exposure and any request for which the system's documentation says it does not apply or is ignored; the builder reads and cites that list from Apple's documentation in the code and in `docs/research/capture-and-file-settings.md`.
  3. For each photo, the resolved settings the camera reports are checked before the photo is accepted: one photo expected, its format Bayer RAW, and nothing processed, deferred, proxy or made from more than one frame. If a path ever reports otherwise, the photo is not saved as if it were a single frame (the save fails closed, as for an unexpected tag), and zero shutter lag is off on that path for the rest of the session.
  4. Nothing else about the request changes: no quality setting is lowered to get it, no ProRAW, no lower resolution.
- **To confirm, and by what:** that iOS offers zero shutter lag for a Bayer RAW request at all is not known; it was R15's question. If it is not offered, rule 1 leaves it off everywhere, nothing is shown, and string 290 is not in the build. If it is, device check 39 proves that each file is the same single frame.
- **What a person sees.** Nothing new on the camera: no chip, no switch, no message. The Honesty screen says it (string 290), and Photo Details says nothing new, because the file is the same kind of file.
- **Honesty text** (drafts, for the Honesty review): string 290 for zero shutter lag, built only if rule 1 can ever be true on a supported iPhone; string 291 for the idle pause.
- **Overlapping requests** (the plan's 3.56, part 1) follow rules 1 to 4 in the same way: they are used only where each photo's resolved settings are still one Bayer RAW photo.
- **Tests.** Unit, with the fake hardware: each of rules 1 to 3 turning it off; a resolved photo that is not a single Bayer frame is refused and turns it off for the session; the request is otherwise identical with it on and off. The fixture test of 3.56 (the RAW bytes and the tags identical). No UI test, because nothing is shown. Device check 39.
- **Accessibility:** nothing is shown, so nothing is added. The idle pause is 37.3.

## 38. Draft strings added on 2026-11-28

For the Honesty review, as sections 6 and 23. Numbers continue from 151. Written by the naming rule of section 24.

| # | Where | Text | H |
| --- | --- | --- | --- |
| 152 | Watch, status | Camera ready · Burst ready · Connecting… · Taking photo… | |
| 153 | Watch, warnings | Can't reach your phone · Camera not available · Camera access needed · Camera access is off · No camera to use · Update the app on your phone and watch | |
| 154 | Watch, instructions | Unlock it and open the app. · Open the app on your phone. · Open the app on your phone to allow it. · Turn it on in your phone's Settings app. · Your phone has no camera the app can use. | |
| 155 | Watch, countdowns | Photo in %@ · Burst in %@ | |
| 156 | Watch, a running burst | Burst · %lld photos · Saving %lld photos… | H |
| 157 | Watch, buttons | Take Photo · Start Burst · Stop · Cancel Timer | |
| 158 | Watch, VoiceOver, the burst button | Start Burst · Stop Burst | |
| 159 | Watch, instruction with a Delay in Burst | Burst after %@. Tap Stop to end. | |
| 160 | Watch, bottom bar | Delay · Off | |
| 161 | Watch, the chip's age | Just now · %lld min | |
| 162 | Watch, the chip, VoiceOver | Last photo, %@ ago, %@ | |
| 163 | Watch, sheet title and age | Last Photo · %@ ago | |
| 164 | Watch, results (the sheet and VoiceOver) | Saved and signed · Saved, not signed · Photos saved and signed · Photos saved, not all signed · Not saved. Your phone shows why. · Timer canceled. No photo taken. · The camera was busy. No photo taken. · No photo taken. | H |
| 165 | Watch, sheet, the burst's summary | %lld photos saved · %@ · %@ a second | H |
| 166 | Watch, sheet, why a photo is not signed | Sign Each Photo is off in the app's settings on your phone. · Signing wasn't available for this photo. Open the photo on your phone for details. · Signing failed, so the photo was saved without a signature. Open the photo on your phone for details. | H |
| 167 | Watch, VoiceOver, the main button when unavailable | Dimmed. %@ (the instruction) | |
| 168 | Phone, burst card, and the watch's sheet | The burst ended because the watch lost its connection. | H |
| 169 | Settings › Camera, row, values and explanation | Shooting Modes · All · %1$lld of %2$lld · Choose the modes in the camera's row. | |
| 170 | Shooting Modes, descriptions | Single: One photo for each press. · Timer: Counts down, then takes the photo. · Burst: Takes photos while you hold the shutter. · Bracket: Takes a set that differs in exposure or focus. · Interval: Takes photos at a set interval, as a series. · Astro: Long exposures for the night sky. | |
| 171 | Shooting Modes, Single's value and the footers | Always Shown · Single is always shown, so the camera always has a mode. · A hidden mode leaves the camera's row only. Its settings are kept. Siri, Shortcuts and the watch work as before. | H |
| 172 | Settings › Screen, row and explanation | Show Steady Hint · Shows “Hold it steady or use a tripod.” when the shutter is slow for hand-holding. | |
| 173 | Accessibility screen, Timer and Burst (one string; the middle sentence is the change) | Timer sets a self-timer of 3 or 10 seconds. In Burst, hold the shutter, or use Start Burst to take photos without holding. VoiceOver says each second of the countdown. | |
| 174 | Guide, page title, text and link | Hide the Controls · (the text of section 30.3) · Start in Clean View | |
| 175 | Night Mode indicator, VoiceOver | %1$@, battery %2$lld percent · %1$@, battery %2$lld percent, charging · %@ (the time alone, when the level is unknown) | |
| 176 | Honesty, beside Share with App Developers | The App Store gives the developer totals from Apple's own records, such as how many times the app was viewed in the store and downloaded. The app itself sends nothing. | H |
| 177 | About, the site and the store description | Photivra (foh-TIV-ruh, /foʊˈtɪvɹə/) | |
| 178 | Q, the Presets tile's value, and VoiceOver | None · %lld Saved · None saved · %lld saved | |
| 179 | Pro Tools row; the sheet's title, reading, headings, rows and buttons | Light Meter · EV %@ · at ISO 100 · reflected light · For This Photo · For Another Camera · What This Measures · Film or Sensor ISO · Aperture · Shutter · Nearest third of a stop. Exact: %@. · Hold · Resume · Use | |
| 180 | Light Meter, What This Measures, and the Honesty entry | The light reflected from the scene, as the camera's own exposure meter reads it through the selected lens. It assumes an average scene: snow, backlight or a dark stage can mislead it. It is not an incident meter and is not calibrated against a reference. Flash isn't measured. | H |
| 181 | Meter scale, label and VoiceOver | Meter · Meter, %@ stops over · Meter, %@ stops under · Matches the meter | |
| 182 | Light Meter, out of range | Too dark to meter · Too bright to meter · The meter is at the end of its range, so no value is shown. | H |
| 183 | Light Meter, the suggestions' footer | Each line changes one manual value so the meter reads 0. A value this lens can't reach is shown without Use. | |
| 184 | HEIF and JPEG Copies, Look, name and note | Monochrome · Monochrome makes the HEIF or JPEG copy black and white when the copy is developed from the RAW data. The camera's sensor always records color: the RAW file keeps it, and is not changed. | H |
| 185 | Camera, status line chip | Mono copy | |
| 186 | Photo Details, rows | Look · Monochrome · Color Data · None (gray only) · Gray, stored as RGB | H |
| 187 | Photo Details, note | Made from the color data when the copy was developed. The RAW file from the same press holds the color data. | H |
| 188 | Honesty, an entry (only if built) | Monochrome Copies · The camera's sensor always records color. A Monochrome copy is made black and white when Photivra Nope Camera develops it from the RAW data. The RAW file is not changed. | H |
| 189 | Honesty, an entry (only if built) | The Light Meter · (string 180, and the accuracy sentence that R16 supports) | H |
| 190 | Camera, paused (only if built) | Camera paused to save battery. Tap to resume. · VoiceOver hint: Resumes the camera. Doesn't take a photo. | H |

Notes:

- **152 to 168** replace the watch's strings in `WatchText.swift` and the watch catalog. "the app" follows section 26.3; decision 56 approves the wording with the comps.
- **156 and 165** show the phone's own count and summary; the watch does not count for itself.
- **166:** the three reasons are the three the phone reports. The second says no more than the phone reported.
- **161 to 163:** under a minute the chip and the sheet say "Just now", and VoiceOver uses string 252, because "%@ ago" has no form for it. After a burst the chip and the sheet use strings 251 and 253.
- **171:** "Siri, Shortcuts and the watch work as before" is checked against the build before it ships.
- **177** is used unchanged in all three places.
- **178:** needs owner sign-off before build (decision 57).
- **180, 182, 189** ship only if R16 is a go; an accuracy sentence is added only as measured.
- **184 to 188** are withdrawn with #188 (removed 2026-11-28).
- **190** ships only if the pause is built (section 37.2).

## 39. Draft strings added on 2026-11-29

For the Honesty review, as sections 6, 23 and 38. Numbers continue from 190. Written by the naming rule of section 24. Each part below belongs to a set of build groups and has its own range of numbers, so that numbers are never used twice; unused numbers in a range stay unused.

### 39.1 Groups A, U, Y, W, X, J, P and H (strings 191 to 209)

| # | Where | Text | H |
| --- | --- | --- | --- |
| 191 | Settings, the Lock Screen camera notice: the button while its retry runs (section 9.3) | Trying… | |
| 192 | The same notice: VoiceOver's hint for Try Again | Sends your settings to the Lock Screen camera again. | H |
| 193 | The same notice: VoiceOver, when a retry did not get through | The Lock Screen camera still hasn't received your settings. | H |
| 194 | Apple Watch, the result when the wait for the photo ran out (section 21.1) | Can't confirm the photo. Check your phone. | H |
| 195 | Live Activity, out of date: the last count of a series with a set number of photos (section 21.2) | %lld of %lld photos taken when last updated | H |
| 196 | The same, for a series that stops after a time, and for a burst | %lld photos taken when last updated | H |
| 197 | The same, for an Astro run and a focus bracket | %lld of %lld frames taken when last updated | H |
| 198 | The same, when the activity was saving | %lld of %lld photos saved when last updated | H |
| 199 | The same, for a self-timer or a start delay that had saved nothing | No photo saved when last updated | H |

Groups A, U, Y, W and X add no string: their work is in tests, scripts and documents. Group J adds none (string 121 is group K's). Strings 200 to 209 are unused.

### 39.2 Groups T1, T2, R, B, S, N, Z and CV (strings 210 to 229)

| # | Where | Text | H |
| --- | --- | --- | --- |
| 210 | Appearance sheet, under the Custom Colors rows, while Night Mode is on (only if the rows are unavailable then: 13.10) | Turn off Night Mode to choose custom colors. | |
| 211 | Guide, the Q and Settings page, its text (replaces "Tap Q to open the Quick Menu. Everything else is in Settings.") | Tap Q to open the Quick Menu. Its last tile, Appearance, changes the app's colors. Everything else is in Settings. | |
| 212 | Presets, what a preset holds (replaces the sentence of 1.0.0) | A preset holds every setting: photos, privacy, camera, the app's colors, and the lens, exposure and drive mode. A preset that includes Location still asks for location access. | |
| 213 | Guide, Hide the Controls, its text if issue 166 is not in the release | Swipe down on the picture to hide everything except the shutter. Swipe up to bring the controls back. While the controls are hidden, the status bar is hidden too. Hide Controls in the Quick Menu and the Show Controls button do the same. Warnings about the photo always show. With VoiceOver or Switch Control, use the Hide Controls and Show Controls buttons. | |
| 214 | Guide, Hide the Controls, its text if issue 175 is not in the release | Swipe down on the picture, or on the empty space below it, to hide everything except the shutter. Swipe up to bring the controls back. Hide Controls in the Quick Menu and the Show Controls button do the same. Warnings about the photo always show. With VoiceOver or Switch Control, use the Hide Controls and Show Controls buttons. | |

Notes:

- **210** is built: the color rows are unavailable in Night Mode (13.10; decided by the owner on 2026-11-29).
- **211** describes Q only as a button that opens the menu, and names the one tile this release adds; it ships only with the tile.
- **212** is not an Honesty-catalog string in 1.0.0 and stays in the same catalog; "the app's colors" ships only with the themes.
- **213 and 214** are the whole-string forms of string 174 for a release without one of the two issues (30.3). With both issues, which is the plan, string 174 is used and these two are not.
- **127, as built.** By the naming rule of section 24 the sheet's footer reads: "Themes change the app's colors only. Your photos are not changed. Night Mode keeps its own colors. Presets save the theme." The sheet is the app's own screen and names the app nowhere else, so "the app" stands without the full name before it; the Honesty review confirms.
- **Groups R, B, S, N and Z add no string.** Group N's strings are 142 to 144, group Z's is 175, the Presets tile's are 178, and the theme names and the sheet's other words are 122 to 129.

### 39.3 Groups C, D, E, F, G, I, L, CP and LM (strings 230 to 249)

| # | Where | Text | H |
| --- | --- | --- | --- |
| 230 | Honesty, What iOS May Still Do: the heading of string 6's entry | The Shutter Sound | H |
| 231 | Accessibility page, the Shutter Sound pointer row: its values and VoiceOver hint | Off · On · Always On · Opens Shutter Sound in Settings. | |
| 232 | Shutter Sound, the explanation of string 5 on iPad | On this iPad, iOS always plays the shutter sound. The app can't turn it off. | H |
| 233 | Settings › Camera, row and its choices | Half-Press · Off · Focus and Exposure · Focus | |
| 234 | Its explanation | A light press on the Camera Control locks focus, or focus and exposure, while you hold it. Press all the way to take the photo. Let go to unlock. A light press does nothing while focus is locked on the screen or Manual Controls are on. | |
| 235 | The value and reasons where it can't be used | Not Available · This iPhone has no Camera Control. · This iPad has no Camera Control. · (Lock Screen camera, only if R6 finds no light press there) The Lock Screen camera doesn't receive a light press. | |
| 236 | VoiceOver, a lock of focus alone or exposure alone | Focus locked · Focus unlocked · Exposure locked · Exposure unlocked | |
| 237 | Accessibility page, Focus and Exposure Lock | With Half-Press on in Settings › Camera, a light press on the Camera Control locks while you hold it. Lock on the screen does the same without the Camera Control. | |
| 238 | As Saved, a RAW pair whose files hold a location (the plural of 31b) | These files include their location. · Share · Cancel | H |
| 239 | Summary, while the copy is made; when it could not be made | Making the copy… · Not shared: the copy couldn't be made. · Close | H |
| 240 | Share step, under Continue before a choice | Choose one to continue. | |
| 241 | Neutral File Names, explanation, if Photos does not keep the app's name (R7) | A copy's name includes the date and time only when the file itself holds them. With this on, every shared copy gets a random name. | H |
| 242 | Share step and summary, the file name row, VoiceOver | File name, random · File name, with the date and time | H |
| 243 | Photo Details, the RAW file's size with a preview | %1$@, of which preview %2$@ | H |
| 244 | Strings 146 and 147 if the camera makes the preview (decision 52 (b)) | The preview is a small processed picture that the camera makes from the same capture, so Finder and Files can show a thumbnail. The RAW data is not changed by it. · A Preview Inside RAW Files · Each RAW file holds a small preview picture, made by the camera from the same capture, so file browsers can show a thumbnail. The preview is processed; the RAW data is not. The preview holds no details of its own, and a signature covers it with the rest of the file. | H |
| 245 | Camera, paused: Voice Control name (built; with Voice Control on, saying it resumes the paused camera, by the owner's answer of 2026-12-05) | Resume | |
| 246 | Light Meter page: a held reading; the choice of the worked-out value; VoiceOver, Use | Held · Calculate · Shutter · Aperture · Use %@ | |
| 247 | Light Meter, the accuracy sentence (one of two, by R16) | On the devices tested, readings were within about %@ of a stop of a reference meter. · Readings are approximate. On the devices tested, they were within about %@ of a stop of a reference meter. | H |
| 248 | Light Meter, with a manual shutter or ISO, only if R16's second gate fails | No reading with a manual shutter or ISO. Set both to Auto to meter. | H |

Notes:

- **230 to 232** are for group C (section 2). 232 is the iPad form of string 5, written by the naming rule of section 24; string 5 becomes "On this iPhone, iOS always plays the shutter sound. The app can't turn it off." by the same rule.
- **233 to 237** are for group F (section 3A) and ship only if R6 is a go. Camera Control is Apple's name. 236 joins the existing "Focus and exposure locked" and "Focus and exposure unlocked"; the exposure pair is for a lens with fixed focus.
- **238 to 242** are for group G (sections 7.7 and 8). 238 is a plural form of 31b in the catalog, not a second key. 241 is string 25 without its last clause; exactly one of the two ships, by R7.
- **243 and 244** are for group L (section 19). 244 is used in place of 146 and 147 only if decision 52 falls back to (b); "holds no details of its own" then stands only if R11 found no tag off the allowlist in the camera's thumbnail.
- **245** is for group CP (section 37.3) and ships only with string 190.
- **246 to 248** are for group LM (section 36.5) and ship only if R16 is a go. 247 is filled with the spread R16 measured, as a fraction of a stop; the sentence "not calibrated against a reference" of string 180 stays in both cases, because a comparison is not a calibration. 249 is not used.

### 39.4 Groups M, O, K, V and SE (strings 250 to 269)

| # | Where | Text | H |
| --- | --- | --- | --- |
| 250 | Watch, instruction when the link is lost during a burst the watch started | The burst ends on your phone if the watch stays out of reach. | H |
| 251 | Watch, the chip after a burst: the count and the age, and the age under a minute | %1$lld · %2$@ · now | |
| 252 | Watch, the chip, VoiceOver: a photo under a minute old; a burst under a minute old; a burst | Last photo, just now, %@ · Last burst, %1$lld photos, just now, %2$@ · Last burst, %1$lld photos, %2$@ ago, %3$@ | |
| 253 | Watch, the sheet's title after a burst | Last Burst | |
| 254 | Watch, VoiceOver, a burst's start and end | Burst started · Burst ended. %lld photos saved. | H |
| 255 | Astro Settings, the sentence at its head (issue 197) | Photivra Nope Camera takes single frames one after another and saves each one as its own photo, in the formats you chose. It never stacks or merges them: stack them in other software. | H |

Notes:

- **250** gives no number of seconds: the grace period is provisional until device check 30 (section 26.5).
- **251 and 252** are whole strings with placeholders, not joined fragments; the ages come from the system's formatters. "now" is used only in the burst chip, where "Just now" does not fit beside the count.
- **254:** the count is the phone's count of saved photos, sent with the result; the watch does not count.
- **255** replaces the 1.0.0 sentence, which says "RAW frames" (section 35.1). Approved by the owner on 2026-11-29; read again in the built app with the other Honesty strings.
- **No new string** was needed for groups M, O and SE: issue 196 has no words; the cards and states added to sections 14, 20 and 21 reuse strings 137, 141 and 148 and the existing "Opens in your browser."; section 32's table removes strings. String 173 was completed in place (section 38), and strings 115, 116, 118 to 121, 131 and 132 were rewritten in place by the naming rule (sections 6 and 23).

### 39.5 The manual groups MT, MA, MW, ML, MP and MS (strings 270 to 289)

The manual's own strings are in [manual-1.1.md](manual-1.1.md); only strings that belong in the app's catalogs and are not listed there go here.

None is added here. The strings of the reader and of the help links are R1 to R30 in [manual-1.1.md](manual-1.1.md), section 20.2, with their own numbers; one of them, R8 ("Help is part of the app. It works without a connection. It describes version %@."), is an H string and is read in the Honesty review with the strings of this document. The site-only sentences of the manual's pages are in section 20.6 there, and the store and home page text in [marketing-1.1.md](marketing-1.1.md). Numbers 270 to 289 stay unused.

### 39.6 No research phase (strings 290 to 299; added 2026-11-29)

| # | Where | Text | H |
| --- | --- | --- | --- |
| 290 | Honesty, an entry (only if iOS offers zero shutter lag for the app's RAW capture on a supported iPhone; section 37.4) | The Moment of the Press · Where iOS offers it, the camera keeps its most recent frames in memory, so a photo can be the frame from the moment you pressed. That frame was captured a moment before the press was registered. Each photo is still one frame from the sensor, never merged. Photivra Nope Camera turns this off wherever iOS would merge or process frames. | H |
| 291 | Honesty, an entry on the idle pause | When the Camera Pauses · After 3 minutes without a touch, the app pauses the camera to save battery. It never pauses during a series or a save, and a touch resumes it without taking a photo. | H |
| 292 | Neutral File Names, explanation (in place of string 25 in 1.1.0) | A copy's name includes the date and time only when the file itself holds them. With this on, every shared copy gets a random name, and the app gives each photo it saves to Photos a random name too. Photos may show or keep a name of its own. | H |
| 293 | Light Meter, the accuracy sentence until device check 33 gives a number | Readings are approximate. | H |

Notes:

- **290** is checked word for word against device check 39: "a moment" stands only if the frame is from no more than about half a second before the press.
- **291:** the period is the one the build uses; if the pause is removed in code, the entry goes with it.
- **292** replaces string 25, which says what Photos keeps; 25 is for a later release, after device check 13. String 241 is not used: the app does name its saves to Photos.
- **293** is what the build carries until device check 33, which is made in the first sitting with the phone, before the build is final (plan, decision 81); string 247 then replaces it by the thresholds, with the measured number, or 293 stays if no number can be stated.
- Not used in 1.1.0: string 3 (Shutter Sound, "It follows the iPhone's ringer and volume"; 3b is used) and string 120's "checks that each change arrived" (the Honesty entry on the Lock Screen camera says: "The Lock Screen camera uses a copy of your settings. Photivra Nope Camera sends it each change, and Settings tells you when it knows one has not arrived.").

## 40. No research phase: what is built, and its default (the owner, 2026-11-29)

The owner decided on 2026-11-29 that 1.1.0 has no research phase ("Just do them in 1.1 no research needed"), that every feature the research gated is on by default ("Do them. All on."), and that none has a flag ("No special on/off feature flag to test them"). The plan's section 4.5 has the full table with each device check and what passes. This section is the design's side of it: for each place where a section above waited for a result, the default the design lead chose, by one rule: **a single unprocessed frame, and nothing said that is not verified, so the build carries the wording that claims less.** Where this section and an earlier one differ, this one holds.

| Section | What waited | The default that is built |
| --- | --- | --- |
| 2, Shutter Sound | String 3 or 3b (R2) | String 3b. String 3 is not in the build. iPad: 3b. A burst with the sound on: the system's sound for each photo. The setting itself stays off by default, as decided on 2026-11-21 and confirmed on 2026-11-29 (plan, decision 82) |
| 3, capture status | Whether to build step 3 (decision 8); the limit (decision 10); the preview's source (decision 12) | Step 3 is built (3.4, "Step 3"). At most two photos wait at sizes up to 12 MP and one at larger sizes; the count on the spot and the shutter at the limit are as 3.4 draws them. The preview is the photo's own from the camera, or the neutral Saving tile; never a viewfinder frame |
| 3A, Half-Press | Go or no-go (R6) | Built, and on: Focus and Exposure by default, for everyone (plan, decision 83). No Camera Control: "Not Available" with string 235's reason. The Lock Screen camera does not use Half-Press in 1.1.0: its buttons work as in 1.0.0, and the row's explanation is unchanged because it names the Camera Control in the app. If iOS draws its own overlay over the pill, that is found in device check 10 and fixed there |
| 7, sharing a copy | Whether RAW is offered Without Optional Details (R9) | Offered. The copy is read back before it is shared, and a copy that fails is not shared (strings 34 and 239). The summary's row list is the one for RAW in 7.7 |
| 8, file names | Whether saves to Photos get the app's name (R7) | They do. The explanation is string 292 |
| 9, the Lock Screen copy | Whether the copy can be read back (R8) | The read-back is built and the notice's states are those of 9.3. A hand-off that cannot be read back shows nothing. The Honesty entry is the sentence in the note under 39.6, not string 120 |
| 10, the privacy cover | The signal (R10) | The cover whenever the scene is not active |
| 19, the DNG preview | Who makes the preview (R11, decision 52) | The app, from the same RAW data, as decided; strings 146, 147 and 243. The camera's own preview only as the fallback, with string 244 |
| 36, Light Meter | Go or no-go, and the accuracy sentence (R16) | Built: the Pro Tools row, the sheet of 36.3 and 36.5, the scale in manual exposure. No tile in Q. The accuracy sentence is string 293 until device check 33 gives a number; the Honesty entry (string 189) uses string 180 and that sentence |
| 37, capture speed | Every part's gate, zero shutter lag, the pause (R15) | Every part is built. Zero shutter lag by 37.4. The pause of 37.2 and 37.3 after 3 minutes; Honesty string 291 |

**No flags, in the design's terms.** None of these has a hidden, debug or build switch. Where a section above says a group builds something "behind one constant", that is a named value in the code, not a switch a person or a test can flip. The debug launch arguments the sections name (`-NopeSimulatedHandOff`, the simulated meter reading, the simulated light press, the simulated viewer drag) simulate hardware or a condition; none turns a feature on or off, and UI tests reach every feature through its real row, button or gesture.

**The watch's connection (issue 170, section 26.4)** is built with no research step either (plan, decision 84): the schedule as designed, its times named values in one place, measured in device check 29.

**When the checks are made (plan, decision 81):** in a first sitting with the phone, on a build from the Mac, before the final local run and the one CI run, so that a wording set by a check (the Light Meter's accuracy) and any fix are in the build that is released.

**If a device check fails,** the feature is fixed, or taken out of the release in code with its strings, its Help topic and its line in the store text; the tables of the manual and marketing designs already say what goes with each.

## 41. Sections added on 2026-12-05

Sections 42 to 49 were added on 2026-12-05 for the seven issues that joined the milestone after 2026-11-29 (issues 203, 209, 211, 213, 214, 215 and 216) and for the owner's wording of 2026-11-30 for HEIF and JPEG copies. Issue 211 (CI) has no interface and no section here: see the plan, section 3.69.

Evidence note for these sections: today's behavior was read from the code on `int-1.1.0` at `69d2a0b`. Nothing was built, run or measured. No figure was drawn: each change is a row or a section of an existing form, or a sentence, and is described in words; the screens are redrawn when the designs are built. The three rules of section 24 (names, Q, no Burst Limit) apply. Q is not changed by any of these sections.

| Section | Issue | What | Group |
| --- | --- | --- | --- |
| 42 | 203 | About: the version, the build and the source commit | AB |
| 43 | 209 | The copyright years | K |
| 44 | 213 | Interval: five options | IV |
| 45 | 214 | Astro inside Interval Shooting | IV |
| 46 | 215 | The site: the current page's underline | MS |
| 47 | 216 | "No AI image processing" | K |
| 48 | | HEIF and JPEG copies: "from the same single frame, with no frames merged" | K |
| 49 | | Draft strings 300 to 329 | |

## 42. About: the version, the build and the source commit (issue 203)

- **Today:** the About screen's first section has a Version row whose value is the version and the build number as "1.0.0 (6)", and the How to Use row. Nothing says which source the build was made from.
- **The Version row** keeps its place and label. Its value becomes "1.1.0 (build 7)" (string 300), so the second number is not taken for part of the version.
- **A new row, Built from Commit** (string 301), directly under Version. Its value is the short commit: the first seven characters of the hash, in the monospaced system font. The row is a link: tapping it hands `https://github.com/Photivra/nope-camera/commit/<full hash>` to the system, which opens it in the browser, as the Source Code row does. The app makes no request itself.
- **Under the row, the full hash** on its own line, as selectable text (`textSelection(.enabled)`, as the license text and the feedback address are), in the secondary text style and the monospaced font. It wraps at any character. This is how the commit "can be copied": by the system's own selection. The app has no clipboard code.
- **The section's footer** (string 304) says what the value is and what it is not: it is the commit recorded when the build was made, and it is not proof that the app on the device matches that source.
- **The three states:**

  | State | The row's value | Link | Under the row | Footer |
  | --- | --- | --- | --- | --- |
  | A commit, from a tree with no uncommitted changes (every App Store and TestFlight build) | `1a2b3c4` | Yes | The full hash | String 304 |
  | A commit, from a tree with uncommitted changes | "1a2b3c4, with uncommitted changes" (string 302) | Yes, to the commit | The full hash | String 304 |
  | No commit recorded (a build started from Xcode) | "Not recorded" (string 303) | No: the row is plain text | Nothing | String 305 |

- **Where the value comes from:** two keys of the bundle's Info.plist, filled from two build settings that the release script passes (plan, 3.67). A value that is not 40 lowercase hexadecimal characters is treated as not recorded, so the screen never builds a link from anything else. The Lock Screen camera, the controls and the watch app carry the same two keys, so each binary of a release can be matched; only the app has a screen that shows them.
- **Accessibility:**
  - VoiceOver reads the row as one element: label "Built from commit", value the short hash read character by character (the value's speech spells it out), the link trait, hint "Opens in your browser." (the existing string). With uncommitted changes the value ends "with uncommitted changes". Without a commit the row is static text: "Built from commit, not recorded".
  - The full hash is one element with no button trait; its label is the hash, spelled out.
  - Voice Control: "Built from Commit".
  - At the largest text size the value moves under the label by the rule of section 28, and the full hash wraps. Right to left: the hash and the address stay left to right.
  - Night Mode: red on black, like the rest of About. No state is shown by color.
- **Not changed:** the Send Feedback draft keeps its two lines (section 14). Settings search finds the row by "commit", "build" and "source" (added to the About entry's keywords at integration).
- **The manual:** the topic `about-and-licenses` gains two sentences, written by MW after the group is merged.

## 43. The copyright years (issue 209)

- **The rule:** "© 2026" while the last year is 2026; "© 2026–2027" and so on after it, with an en dash and no spaces around it. The first year never changes.
- **Which year is the last:** in the app, the store text and the repository's notices, the year of the release. It is a committed value that the release steps set and a repository check holds (plan, 3.68), not the date of the build: one commit always builds the same notice. The site alone follows the calendar: its footer is built with the year of the build date, and it is rebuilt each January 1 (pull request 210; [nope-site.md](nope-site.md), 14.4).
- **On the About screen:** one line at the foot of the first section, under the rows of section 42: "© 2026–2027" and the holder's name as `NOTICE` gives it (string 306). It is shown as written, not translated, as the license and notice texts are. The app reads the years and the holder from its bundled copy of `NOTICE`, whose line is "Copyright (C) 2026-2027" and the holder, with a plain hyphen, because that file is plain text shown exactly as written; the screen draws the sign and the en dash.
- **In the store text:** `copyright.txt` holds the years and the holder, without the sign, which the App Store adds. It changes only with a new version, which is what the issue asks.
- **In the README:** the same line as About, in "License".
- **Accessibility:** VoiceOver reads "Copyright 2026 to 2027" and the holder (an accessibility label; the en dash alone is read unevenly). The line wraps at the largest text size. Night Mode: red on black.
- **If the bundled line cannot be read** in the expected form, the screen shows the line as `NOTICE` has it, and a unit test over the bundled file fails, so it cannot ship.

## 44. Interval: five options (issue 213)

Interval shooting gets the safeguards Astro has, each as a setting of the Interval Shooting sheet. Astro's own behavior, values and screens are not changed by this section.

- **Today** (`IntervalSection` in `IntervalControls.swift`): Interval, Stop After, then Photos, or Hours, Minutes and the "At most" photo count, then Start or Stop; a footer with the schedule sentence and the Honesty sentences. A photo cut short by a pause is always taken again. Nothing is checked before each photo: a series that runs out of storage ends when a save fails.
- **The sheet with the options** (the rows marked "new"):

  | Section | Rows |
  | --- | --- |
  | (Astro, section 45) | Astro switch, where the device offers it |
  | Series | Interval · Stop After · Photos, or Hours and Minutes with "At most" · **Start Delay** (new) · the estimate line (new, while Show Estimate is on) · Start or Stop |
  | The Series' footer | The reason Start is unavailable, if any · the schedule sentence · the existing sentences |
  | **During the Series** (new; string 308) | **Stop When Battery Is Low** · **Check Storage Before Each Photo** · **Retake Interrupted Photos**, each a switch with its explanation under it |
  | **In This Sheet** (new) | **Show Estimate**, a switch |
  | | Done |

  Native controls only: `Picker` rows that push a list, as the sheet's other pickers do, and `Toggle` rows. Each switch's explanation is the row's second line and its VoiceOver hint, in the pattern of `ExplainedToggle`.
- **While a series runs,** every row but Stop is disabled, as the interval rows are today: the options of a running series do not change under it.
- **Start Delay** (strings 307, 309): Off, 3 seconds, 10 seconds; Off by default. The countdown is the self-timer's: the same numbers on the camera, the same announcements and haptics, and the shutter or Stop cancels it, which ends the series before its first photo. It counts again before the next photo when a paused series continues, as Astro's does, so returning to the phone does not shake a frame. For a series that stops after a time, the time starts at the first photo, after the delay; a delay on continuing counts inside the time, and if the time is up during it the series ends as finished. The interval card shows the countdown in place of its progress while it counts.
- **Stop When Battery Is Low** (strings 310, 311): off by default, so a series behaves as in 1.0.0 until the person chooses it. Before each photo, at 10% or less and not charging, the series ends. The level is Astro's (`AstroModel.stopBatteryLevel`), read from the code into the explanation so the number is not typed twice. Charging: no stop.
- **Check Storage Before Each Photo** (strings 312, 313): on by default. Before each photo, if the next photo's files might not fit (the upper estimate), the series ends, and every photo taken is already saved. This is new behavior for Interval, and is named in the release notes. Off: nothing is checked, and a photo that does not fit fails to save, which ends the series as it does today.
- **Retake Interrupted Photos** (strings 314, 315): on by default, which is today's behavior. Off: a photo cut short by a pause (a call, another app, leaving the app) is not taken again; it is counted as missed, and the series continues with its next photo on schedule. A missed photo uses its place: a series of 10 with one missed saves 9.
- **Show Estimate** (strings 316 to 319): on by default. One line above Start, identifier `IntervalEstimate`:
  - a series that stops after a number of photos: the least time it runs (the interval times one less than the count; longer if a photo takes longer than the interval) and the most storage it can need;
  - a series that stops after a time: the most photos it can take and the most storage; the existing "At most" row stays;
  - when the free storage is smaller than the estimate: a second sentence with how many photos fit now (string 318), in the warning style with its symbol, never by color alone; with Check Storage on, the series will stop there, and the sentence says so;
  - when the free storage or the photo size is not known (before the camera is ready; the Lock Screen camera): no line.

  Off: the line is not shown; nothing else changes. The estimate is the same calculation as Astro's (`PhotoSizeEstimate` for the selected formats and lens), an upper bound, and the words say "up to" and "at least".
- **How a series can now end, and what is said** (strings 320, 321). The running card, the end announcement, the Live Activity and the watch's last result each carry the reason and the missed count:

  | End | Card and announcement |
  | --- | --- |
  | Finished, none missed | As today |
  | Finished, some missed | The count taken and the count missed |
  | Stopped: the battery is low | "Interval series stopped: the battery is low." and the photos saved |
  | Stopped: storage is full | "Interval series stopped: storage is full." and the photos saved |
  | Canceled during the start delay | As a canceled self-timer today; no photo |
  | Stopped by the person, the camera stopped, a photo failed | As today |

- **In the Lock Screen camera,** which cannot read the battery or the free storage, Stop When Battery Is Low, Check Storage Before Each Photo and the estimate line are not shown and the two tests are not made (AGENTS.md, "Progressive enhancement"). Start Delay and Retake Interrupted Photos work there.
- **Presets** store the five options with the series. A preset or stored settings from 1.0.0 read the defaults above. Factory Defaults sets them.
- **Siri and Shortcuts:** `StartIntervalIntent`'s parameters do not change. A series started from it uses the stored options; with a start delay, Siri's answer is the existing "started" answer, given when the countdown begins.
- **Q:** not changed.
- **Accessibility:** each switch reads its title, its state and its explanation as the hint. Start Delay reads its value. The estimate is one element, announced when it changes only if VoiceOver's focus is on it. The countdown is announced as the self-timer's is. At the largest text size every explanation wraps and no value is cut (section 28's rule for the pickers). Right to left, Night Mode and Increase Contrast need nothing more. No state is shown by color alone.
- **The manual:** the topic `interval` lists each option and its default (MW, after the group is merged).

## 45. Astro inside Interval Shooting (issue 214)

Decided by the owner on the issue: Astro is a switch in Interval Shooting; turning it on shows Astro's settings in place of the interval ones; the sheet's title stays "Interval Shooting".

- **Today:** the camera's row lists Astro beside Single, Timer, Burst, Bracket and Interval, and choosing Astro again opens Astro Settings, a sheet of its own. Astro is not a drive mode: it is the astro helper, which takes its frames back to back from the shutter.
- **The row** becomes Single, Timer, Burst, Bracket and Interval. Nothing else about it changes.
- **The switch** (strings 322, 323) is the first row of Interval Shooting, in a section of its own, shown only where the device offers Astro (`deviceOffersAstro`), and disabled with its reason where the selected lens cannot use it. It is first, and not below Start as the issue first proposed, because turning it on replaces the rows below it: a switch placed under them would move away from the finger.
- **Astro off:** the sheet is section 44's.
- **Astro on:** under the switch, in place of the Series, During the Series and In This Sheet sections: the Honesty sentence (string 255), Frames and Start Delay, the exposure section, the estimate and the tripod tip, exactly as Astro Settings has them today, then Done. There is no Start: Astro starts from the shutter, and one sentence says so where Start was (string 324).
- **Turning it on** does what choosing the row's word did: manual controls on, the starting exposure, the light off, Single, bracketing off, Night Mode on. **Turning it off** undoes what the helper did, by today's rules, and the interval rows return with their values untouched. Astro's Start Delay and Interval's Start Delay are two stored values with the same label; each is shown only in its own state.
- **On the camera while Astro is on:** the row shows Interval as selected; choosing Interval again opens the sheet, which shows Astro's settings. The status line and the mode pill say Astro, as today. The card above the row is Astro's, as today, and its settings action opens the same sheet.
- **While a series or a run is going,** the switch is disabled, with the reason under it (the existing "can start when" sentences' pattern).
- **Presets, Siri and Shortcuts, the Live Activity, the watch:** not changed. A preset that turns Astro on shows Interval selected in the row. The Siri answer that says Astro blocks an interval series points to the sheet (string 325). The sentence under a disabled Start, "Turn off Astro to start interval shooting.", is removed: Start is not on screen while Astro is on.
- **Shooting Modes (section 27)** lists the modes of the row, so it lists five at most, and Astro is no longer one of them; string 170 loses its Astro part. What hiding Interval does to Astro was decided by the owner on 2026-12-05 (the plan's decision 87): the switch is hidden with Interval, and Interval's description says it includes Astro (string 326).
- **Help:** the sheet has one "?". It opens the topic `interval`, and `astro` while the switch is on.
- **Accessibility:** the switch reads "Astro", its state and its explanation. When it changes, the rows below are replaced without moving VoiceOver's focus from the switch, and nothing is announced beyond the switch's state: the person reads on to find the new rows. With Reduce Motion the rows are replaced with a crossfade. Audits run on both states, at the default and the largest text size, in Night Mode and right to left, on iPhone and iPad.

## 46. The site: the current page's underline (issue 215)

- **Today:** `a[aria-current="page"]` is underlined 0.1875em thick with the default `text-decoration-skip-ink: auto`, so the bar is cut at every descender: under "Support" at each "p", under "Accessibility" at the "y".
- **The design:** for `a[aria-current="page"]` only, `text-decoration-skip-ink: none` and `text-underline-offset: 0.3em`, with the thickness unchanged. The bar is then one piece under the whole word, starts below the descenders (in Inter a descender reaches about a quarter of an em below the baseline; calculated from the font's metrics, and confirmed in the visual check), and stays about three times as thick as an ordinary link's 1 px line at the header's text size. Ordinary links keep `skip-ink: auto` and their 0.2em offset.
- **Not a border or a shadow:** a text decoration stays with the text when a label wraps and in forced-colors modes, and needs no change to the link's box or its 44 pt target.
- **States:** hover and focus are unchanged; the focus ring's offset clears the bar. Light and dark use the text color, as now. The home link, which has no underline, is unchanged.
- **Accessibility:** the current page is still marked by `aria-current="page"`; the bar is the visible sign and does not depend on color.

## 47. "No AI image processing" (issue 216)

- **The headline** (string 327), always with its scope: "No AI image processing in your RAW photos." It may stand in the store's text, on one screenshot's caption and on the site's home page, where the marketing design places claims. It is never shortened to "No AI" or "No AI image processing".
- **The Honesty entry** (string 328), on the Honesty screen with the entries on what the app never does, and word for word on the site; the manual's Honesty topic quotes it. Its heading is "No AI Image Processing"; in the entry the scope is carried by the first sentence, "adds no AI image processing".
- **What the entry may say, and why string 328 differs from the issue's draft.** The app saves two kinds of HEIF and JPEG, and the entry speaks of each separately:
  - **A copy,** on a lens that can save RAW: developed by the app from the same single frame as the RAW, with no frames merged (section 48).
  - **A photo from a lens that cannot save RAW** (marked Processed): the phone processes it before the app receives it. The app cannot turn that off, and cannot say what that processing includes, so the entry does not call such a photo "one frame".

  The issue's draft says of all JPEG and HEIF photos both that they are one frame and that they go through the phone's processing; each half is true of one kind only. The owner chose string 328, split by source, on 2026-12-05 (the plan's decision 88); the issue's draft is not used.
- **Never claimed:** that a HEIF or JPEG is free of AI processing; that the phone uses no AI; anything about other apps.
- **Focus on Faces** is the system's focus and exposure following a face, off by default, with its own entry; it is not image processing and the entry does not mention it.
- **Kept true by a check,** not by memory: the repository check and the archive check of the plan's section 3.73. The claim's row in `docs/store/README.md` names them as its proof.
- **Accessibility:** the entry is text like the others on the Honesty screen; search finds it by "AI" and "machine learning".

## 48. HEIF and JPEG copies: "from the same single frame, with no frames merged" (the owner, 2026-11-30)

- **The sentence** (string 329) replaces today's "developed by the app from the same RAW" wherever a text says how copies are made: the store description's RAW group, the README's status paragraph, the site's home page (the statement taken from the description), and the Help topics `unprocessed` and `look`.
- **Its scope:** copies the app develops, on a lens that can save RAW, whether the RAW is saved with them or not. It is not said of a photo from a lens marked Processed; the texts that carry it already say that case separately.
- **Its proof:** the unit test of the plan's section 3.74. The sentence is written only for the cases the test covers.
- **With section 47:** the Honesty entry's sentence about copies uses the same words, so one review covers both.

## 49. Draft strings added on 2026-12-05

Drafts for the Honesty review; "H" marks the strings that go in `Honesty.xcstrings`. English only (plan, section 1). Placeholders are whole-sentence placeholders, not joined fragments; durations, sizes and percentages come from the system's formatters.

| # | Where | Text | H |
| --- | --- | --- | --- |
| 300 | About, the Version row's value | %1$@ (build %2$@) | |
| 301 | About, row | Built from Commit | |
| 302 | About, the row's value from a tree with uncommitted changes | %@, with uncommitted changes | H |
| 303 | About, the row's value with no commit | Not recorded | |
| 304 | About, footer under the row | The source commit recorded when this build was made. It opens on GitHub in your browser. It is not proof that the app on your device matches that source. | H |
| 305 | About, footer with no commit | This build did not record a source commit. | H |
| 306 | About and the README, the copyright line (shown as written, not translated) | © 2026–2027 and the holder's name, as `NOTICE` gives it | |
| 307 | Interval Shooting, picker (the label Astro Settings already uses) | Start Delay | |
| 308 | Interval Shooting, section headers | During the Series · In This Sheet | |
| 309 | Start Delay, explanation; the choice for none | Counts down before the first photo, and again when a paused series continues. · Off | |
| 310 | Interval Shooting, switch | Stop When Battery Is Low | |
| 311 | Its explanation | Stops the series before the next photo when the battery is at %@ or less and not charging. | H |
| 312 | Interval Shooting, switch | Check Storage Before Each Photo | |
| 313 | Its explanation | Stops the series before a photo that might not fit. Off: a photo that doesn't fit isn't saved, and the series ends there. | H |
| 314 | Interval Shooting, switch | Retake Interrupted Photos | |
| 315 | Its explanation | A photo cut short by a call, or by leaving the app, is taken again when the series continues. Off: it is skipped and counted as missed. | H |
| 316 | Interval Shooting, switch | Show Estimate | |
| 317 | The estimate, a series that stops after a number of photos | Runs for at least %1$@. Needs up to %2$@ of storage. | H |
| 318 | The estimate, a series that stops after a time; the second sentence when the free storage is smaller, with Check Storage on, and with it off | Takes at most %1$lld photos. Needs up to %2$@ of storage. · About %lld photos fit in the free storage now. The series stops there. · About %lld photos fit in the free storage now. | H |
| 319 | The interval card, progress with missed photos; paused | %1$lld of %2$lld photos taken, %3$lld missed · Paused: %1$lld of %2$lld photos taken, %3$lld missed | H |
| 320 | The end of a series, VoiceOver and the card: missed photos | Interval series finished. Photos saved: %1$lld. Missed: %2$lld. | H |
| 321 | The end of a series: the two new reasons | Interval series stopped: the battery is low. Photos saved: %lld · Interval series stopped: storage is full. Photos saved: %lld | H |
| 322 | Interval Shooting, switch (the existing name) | Astro | |
| 323 | Its explanation; the reason when the selected lens cannot use it | Long exposures for the night sky, taken back to back. · Astro isn't available on this lens. | |
| 324 | Interval Shooting with Astro on, where Start was | Astro starts from the shutter button. | |
| 325 | Siri and Shortcuts, the answer when Astro blocks an interval series (in place of "Astro is on. Turn it off to start interval shooting.") | Astro is on. Turn it off in Interval Shooting to start a series. | |
| 326 | Shooting Modes, Interval's description (in place of string 170's Interval and Astro parts; by decision 87) | Interval: Takes photos at a set interval, as a series. Includes Astro. | |
| 327 | The store text, one screenshot caption, the site's home page | No AI image processing in your RAW photos. | H |
| 328 | Honesty, an entry; the site, word for word | No AI Image Processing · Photivra Nope Camera adds no AI image processing. It has no machine-learning models, no AI enhancement and no generated pixels. A RAW photo is one frame from the sensor. A HEIF or JPEG copy is developed by the app from that same single frame, with no frames merged. On a lens that can't save RAW, the phone processes the photo before the app receives it; the app can't turn that off or say what it includes. The comparison shot is the phone's fully processed photo, on purpose. | H |
| 329 | The store description, the README, the site's home page, Help (`unprocessed`, `look`) | You can also save HEIF or JPEG, or save them in place of the RAW: the app develops each copy from the same single frame, with no frames merged, and with noise reduction, sharpening and local tone mapping turned off. | H |

Notes:

- **300:** "build" is lowercase inside the value; the number is the build number as stored, not formatted with separators.
- **302 and 304** are H strings because they say what the screen knows about the build. Neither says "verified", "matches" or "official".
- **306** is not a catalog string: the years and the holder come from the bundled notice. It is listed so that the Honesty review reads it.
- **311:** the placeholder is the level formatted as a percentage ("10%"), from the same value the code tests.
- **313** says "might not fit" because the test uses the upper estimate of a photo's size.
- **317 and 318:** "at least", "at most", "up to" and "about" are the claims; none is exact. The time in 317 is the interval times one less than the count.
- **319 to 321** follow the existing interval and Astro strings ("%1$lld of %2$lld photos taken", "Astro stopped: storage is full. Frames saved: %lld"); with no missed photo the existing strings are used unchanged.
- **323** reuses the description Astro had on the Shooting Modes page (string 170), which no longer lists it.
- **326** is used: decision 87 was decided as (a) on 2026-12-05.
- **328, the issue's own draft,** not used (decision 88, decided 2026-12-05) and kept here only as the record of what was compared, with the app's name by the rule of section 35: "Photivra Nope Camera adds no AI image processing. It has no machine-learning models, no AI enhancement and no generated pixels. RAW photos are one frame from the sensor. JPEG and HEIF photos are one frame too, but they still go through the phone's standard image processing, which the app doesn't control. The comparison shot is the phone's fully processed photo, on purpose."
- **329** keeps the description's existing sentence and adds the owner's words; it stands in the RAW group, after the statements on lenses that can and cannot save RAW, which give it its scope.
- **No new string** for issue 215 (the site's style) or issue 211 (CI).
