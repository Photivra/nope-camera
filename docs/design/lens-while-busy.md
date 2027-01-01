# Lens controls while the camera is busy

**Changed in 1.2.0 (issue #303, the maintainer's decision of 2026-12-15):** the lens controls are no longer drawn dimmed in any busy state. They are disabled at once and ignore taps, as before, but keep their normal look; only the shutter shows that a photo or series is in progress. Section 2, "Not drawn dimmed", replaces the dimming table of 1.0.0 and 1.1.0, and section 4 follows it. The rest of this file is the design of 2026-11-18.

Status: accepted 2026-11-18, every decision in section 8 as recommended (decision 6: the hint; decision 7: the new sentence). No drawing changes: the disabled state of every button type is already in [design-system.html](design-system.html) and [tokens.md](tokens.md) ("Button types").

The problem (issue 96): the lens can be changed while a photo or a series is being taken. The model gets one rule, `CameraModel.canChangeLens`, false while a photo is taken or saved, during a countdown, a burst, a bracket, an interval series, an Astro run and while the compare view is open. This file says what the interface does while that rule is false.

Sources: issue 96, the code as of release branch 1.0.0 (`App/NopeUI/CameraReadyView.swift`, `LensRow.swift`, `FocusAids.swift`, `DriveStrip.swift`, `NopeButtonStyles.swift`, `Sources/NopeCore/CameraModel+Shortcuts.swift`, `App/NopeApp/Intents/ShortcutDialog.swift`), [tokens.md](tokens.md), [ACCESSIBILITY.md](ACCESSIBILITY.md).

Evidence note: everything below about the code was read from the code. Nothing here was tried on a device; section 7 lists the device checks.

## 1. The controls

| Control | Where | Layouts |
| --- | --- | --- |
| Lens buttons (`LensButtons`) | Lens row; top of the control column | Stacked, sideways iPhone, column (iPad, iPhone Duo inner display, wide windows) |
| Lens rows (`LensRows`), Front included | Scrolling layout | Accessibility text sizes |
| Switch Camera (`CameraFlipButton`) | End of the lens row; bottom of the column | All but the scrolling layout |
| "Switch to Ultra Wide" (`CloseUpSuggestion`) | The close-up hint on the picture | All |

In clean view the lens controls are already hidden; that does not change. The compare view is a full-screen cover, so no lens control can be reached while it is open; the rule still applies underneath.

## 2. The rule: disabled, never hidden

While `canChangeLens` is false, every control in section 1 is **disabled and stays where it is**. Nothing is hidden or moved, in any state.

- **The lens in use stays full strength.** The selected lens keeps its white fill at full opacity, as the selected drive word does while the drive is busy (`DriveStrip`). It shows which lens the photo or series is using. Pressing it does nothing, as today.
- **The other lenses and Switch Camera** are disabled and keep their normal look (1.2.0, issue 303). In 1.0.0 and 1.1.0 they took the disabled state, the disabled color on the dimmed fill (issue 142). Switch Camera keeps its selected look while a front lens is in use (issue 295).
- **The close-up hint stays.** Its sentence and Dismiss are unchanged; only "Switch to Ultra Wide" is disabled, and it keeps its look. The hint is not removed and shown again, so VoiceOver does not repeat it.
- **Nothing is announced** when the controls become unavailable or available again. It would be spoken on every photo.

Why not hidden: the lens row sets the height of the control band and the column, so hiding it moves the drive strip, Manual Controls or the picture; a control that vanishes takes VoiceOver, Switch Control and keyboard focus with it; and the lens in use would no longer be shown during a series. The dials and readouts are hidden during a series because they give the picture to the running mode's card. The lens row gives nothing back by leaving.

### Not drawn dimmed (1.2.0)

The controls are disabled at the same moment in every state (`LensBusyState.isDisabled`), and in no state are they drawn dimmed (`LensBusyState.isDrawnDimmed` is `false` for every `LensChangeBlocker`): a single photo, a long exposure and its save, a countdown, a burst, a bracket, an interval series, an Astro run and the compare view. The 0.5 s delay of 1.0.0 (`NopeMotion.busyDimDelay`) and its timer are removed.

Why (issue 303): in low light on full auto a photo often lasts longer than 0.5 s, so the lens row and Switch Camera changed during each photo. The maintainer chose that only the shutter shows progress. The shutter's in-progress look is unchanged from 1.1.0: Stop during a series, the running mode's card, the countdown number, and "Saving…" on Last Photo.

**The accessibility exception.** A control that looks enabled but ignores a tap is a deliberate exception to "no status by color alone" and to the disabled look of [tokens.md](tokens.md), for the length of a capture, because the lens row blinking on every photo was worse, and the screen already says in words and shapes that photos are being taken. The controls are still reported as unavailable: they keep `.disabled`, so VoiceOver reads "dimmed", Voice Control, Switch Control and Full Keyboard Access can't activate them, and during a series the hint "The camera is taking photos. Try again when it's done." stays. Nothing moves or is hidden.

## 3. A press on a disabled lens control

**Nothing.** No hint, no sound, no haptic.

- The screen already says why: the Stop square on the shutter, the running mode's card, the countdown number, or "Saving…" on Last Photo.
- A haptic moves the device during an exposure.
- A hint over the picture during a series covers what is being photographed, and would have to leave on a timer, which the app does not do.
- No new string is needed.

## 4. Accessibility

| | Behavior |
| --- | --- |
| VoiceOver | Disabled controls read with the system's "dimmed": "Telephoto, 5×, dimmed, button". The lens in use reads as today: "Wide, 1×, selected, button". Focus stays on a control that becomes dimmed. Hint on dimmed lenses, Switch Camera and "Switch to Ultra Wide" during a countdown, burst, interval series or Astro run: the existing sentence "The camera is taking photos. Try again when it's done." (already used for presets, already translated). No hint for a single photo or a bracket. A lens without RAW keeps its own hint when not dimmed |
| Large Content Viewer | Unchanged: a long press on a dimmed lens button still shows its label. Device check |
| Voice Control | Names are unchanged. "Tap Telephoto" on a dimmed button does nothing, as for any disabled button |
| Switch Control, Full Keyboard Access | Dimmed controls are skipped by the system; the lens in use stays in the group, so the group and the scanning order stay. Device check |
| Largest text sizes | Scrolling layout: the lens rows stay in the list, dimmed, the row in use full strength. No row is added or removed, so nothing moves under a finger or under focus |
| Column, iPad | The same rule for the vertical lens group and for Switch Camera at the bottom of the column |
| iPhone Duo | The same on both displays. Folding or unfolding during a series keeps the dimmed state |
| Night mode | The disabled controls keep Night Mode's normal colors; the lens in use stays filled red (1.2.0, issue 303) |
| Increase Contrast | The disabled controls keep their normal Increase Contrast look (1.2.0, issue 303) |
| Reduce Motion | Nothing changes on the controls, so nothing moves or fades |
| State not by color alone | The disabled trait, and the reason in words on the shutter, the card or Last Photo. The controls' look doesn't change (the exception in section 2) |

## 5. Siri and Shortcuts

After the fix, a request never changes the lens while `canChangeLens` is false.

| Request | Busy answer today | Change |
| --- | --- | --- |
| Switch Lens | "nope. is already taking a photo." | New: **"nope. is busy. The lens didn't change."** True in every busy state, the compare view included, and it says what happened to the request. One new string in the launch languages |
| Take Photo or Take Bracket with a lens | "nope. is already taking a photo." | No wording change. The lens is no longer switched first, so the answer is now true: nothing changed and no extra photo is taken |
| Set Photo Size, Apply Preset | Unchanged | None |

The Apple Watch cannot change the lens; nothing changes there.

## 6. Not in this change

- The lens controls while Astro is on but idle, and a lens change turning a bracket off: unchanged.
- The pinch between lenses (`pinch-lens.md` on branch `design-pinch-lens`, proposed separately) must use the same `canChangeLens` rule if it is built.

## 7. Tests

Unit (`NopeCoreTests`), with the gated simulated backend:

1. `canChangeLens` is false in each state: capturing, saving, countdown, burst, bracket, interval series (during a frame and during a wait), Astro run, compare view; true again after each ends, is stopped or fails.
2. `selectLens` in each of those states changes nothing: the same lens, no session restart, the photo or series completes with one lens.
3. Shortcuts: Switch Lens returns busy in each state; Take Photo and Take Bracket with a lens return busy without switching; a preset with a lens is refused.

Unit (`NopeAppUnitTests`, 1.2.0): `LensBusyTests` checks that `isDrawnDimmed` is `false` and the controls are disabled for every `LensChangeBlocker`, and that only a series gives the hint.

UI (`NopeAppUITests`), iPhone, iPad and iPhone Duo shards:

4. During a self-timer countdown: every lens button and Switch Camera exists; the lens in use is enabled and selected; the others and Switch Camera are not enabled; after Cancel Timer all are enabled. The lens row's frame is the same before, during and after.
5. The same during an interval series, at the default text size and at the largest (lens rows), in night mode and right to left, each with `performAccessibilityAudit()`.
6. The close-up hint during a countdown: the sentence and Dismiss are there, "Switch to Ultra Wide" is not enabled.
7. A press on a dimmed lens during the countdown: the selected lens is unchanged and the photo is taken.
8. Shortcut: Switch Lens during an interval series gives the new answer and the lens is unchanged.

Device checks (`docs/TESTING.md`):

1. A 1/60 s photo and a 10 s exposure: the lens row and Switch Camera don't change their look (1.2.0, issue 303).
2. A lens press during a long exposure, a burst and an interval series: nothing changes, and the photo or series ends normally.
3. VoiceOver reads "dimmed" and the hint; focus stays put. Switch Control and Full Keyboard Access skip the dimmed controls. The Large Content Viewer shows a dimmed lens.
4. Night mode in the dark: the shutter's in-progress look is clear on its own (1.2.0, issue 303).

## 8. Decisions for the owner

Each with the recommendation. Outcome, 2026-11-18: all eight accepted as recommended.

1. **Dimmed or hidden.** Recommended: dimmed and in place, in every state, for the lens buttons, the lens rows, Switch Camera and "Switch to Ultra Wide". Never hidden.
2. **The lens in use.** Recommended: it stays full strength and selected while the others are dimmed, as the drive strip does.
3. **A single photo.** Recommended: disabled at once, drawn dimmed only if the photo is still being taken or saved after 0.5 s, so a normal photo does not blink the row. Countdown, burst, interval and Astro dim at once.
4. **A press on a dimmed control.** Recommended: nothing. No hint, sound or haptic.
5. **The close-up hint.** Recommended: it stays, with only its "Switch to Ultra Wide" button dimmed.
6. **VoiceOver hint.** Recommended: reuse "The camera is taking photos. Try again when it's done." on dimmed lens controls during a countdown, burst, interval series or Astro run; no hint for a single photo. Alternative: no hint, "dimmed" only.
7. **Siri answer for Switch Lens.** Recommended: the new sentence "nope. is busy. The lens didn't change." Alternative: keep "nope. is already taking a photo." and add no string.
8. **Take Photo and Take Bracket with a lens.** Recommended: no wording change.

## 9. Photo Size while the camera is busy (1.1.0)

A new size for the selected lens restarts the camera, as a lens change does, and the backend
refuses a photo whose size isn't the one the camera was started with. Changing Photo Size in
Settings during a burst or a focus bracket therefore failed the frames it had left (item 51 of
the 1.1.0 release bugs). The same rule now covers the size, with one difference for a single
photo.

- **The rule** is `CameraModel.photoSizeChangeBlocker`: `runningSeries` during a countdown, burst,
  interval series, Astro run or focus bracket, the waits and the last save included;
  `takingPhoto` while one photo or exposure bracket is taken or saved; otherwise `nil`. Siri and
  Shortcuts' Set Photo Size answers busy whenever it isn't `nil`, as before.
- **Settings › Photo Size** dims every size row during a series and shows, above them, "The camera
  is taking photos. You can change the photo size when it's done.", which is also the rows'
  VoiceOver hint. A size page open when a series starts closes back to the Photo Size page. For a
  single photo nothing is dimmed, so a normal photo doesn't make the rows blink.
- **The model never restarts the camera while it is busy.** A size that arrives then (a choice made
  during a single photo, or a settings reload) waits, the newest replacing an older one, and is
  applied once the camera is free and the app is in the foreground (the camera never starts from
  the background); a series that begins first keeps it waiting, and a size set back to the one
  in use cancels it. `photoSizes`
  stays the size the camera runs with, so a restart for heat or an error during a series still
  matches the series' photos.
- **Contrast.** The dimmed rows are the shared settings row, whose disabled color is measured
  against the 3:1 floor (`testStartDelayRowMeetsTheDisabledFloorWhileASeriesRuns`); the audit
  sets disabled controls aside, so the Photo Size rows aren't measured on their own.
- **Astro** needs a Bayer RAW lens, which offers no size choice, so the selected lens's size
  can't change during an Astro run; another lens's size is kept at once and restarts nothing.
- **Other settings.** The session's configuration is the lens, the size and the format, and the
  format follows the lens (`CapturePolicy.sessionConfiguration(for:)`, `CaptureFormat(for:)`).
  The other settings the camera screen applies (manual controls, Fast Shutter, Focus on Faces,
  clean view, flash, light, Shutter Sound, the save settings) don't restart the camera; presets
  are refused while busy (`isBusyForPresets`).

Tests: `PhotoSizeWhileBusyTests` (each busy state, the waiting size, the newest wins, a change
set back, another lens, a stopped series, a restart during a series), `PhotoSizeBusyTests`, and
`PhotoSizeWhileBusyUITests` (dimmed with the reason during a countdown at the default and largest
text sizes, in Night Mode and right to left, with the audit; a size page that closes when a series
starts, and the sizes enabled again when it ends).
