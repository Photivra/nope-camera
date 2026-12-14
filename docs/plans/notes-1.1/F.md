# Group F: Half-Press (#130)

Removed from 1.1.0 by owner decision on 2026-12-05 (the fail path of device check 10: no public API delivers the Camera Control's light press). Branch `n110-F` is not merged; `n110-F-remove` removes the manual topic `half-press`, its fact and its gate. These notes describe the unmerged branch, kept as history.

Branch `n110-F`, from `int-1.1.0` at `ef47fc6` (E merged; E and F both change `CameraModel+Drive.swift`). Plan: [1.1.0.md](../1.1.0.md), 3.8, 5.4, 5.10 and section 6 (#130); design: [release-1.1.md](../../design/release-1.1.md), section 3A and section 40. Built with no research gate and no flag.

The default is Focus and Exposure for everyone, people who update from 1.0.0 included, and Factory Defaults sets it (decision 83). The older line "default Off" in 3.8 is out of date; the code follows decision 83 through one constant, `HalfPress.standard`.

## What changed

### `NopeCore`

- New `HalfPress.swift`: `HalfPress` (`off`, `focusAndExposure`, `focus`; stored by raw value), `HalfPressLock` (what is locked: both, focus, or exposure alone on a lens with fixed focus), `LightPressPhase`, `HalfPressRule` (the rule table and the locked `DeviceControls`) and `HalfPressModel` (the choice, whether the device has a Camera Control, and the current lock).
- New `CameraModel+HalfPress.swift`: `CameraModel.lightPress(_:)`. A light press locks with the camera's own `.locked` focus and exposure modes, holding the person's controls apart (`ManualControlsModel.holdsControls`, as the focus bracket does), so no setting changes. Release or cancel unlocks. A full press while it is held takes the photo with the lock, which then ends once that photo's exposure has started (`beginPending`), or when the press's work ends without a photo (a canceled countdown, a failed photo). In a held burst the lock lasts until the light press is let go. A lens or mode change, the camera stopping, Manual Controls turning on, leaving the foreground, the buttons being given back and `cancelShutterHolds()` each end it.
- A light press does nothing while: the buttons aren't the app's, the camera can't take a photo, the viewer is open, a countdown or series runs, Manual Controls are on, focus is locked on the screen, the astro helper is on, or a focus bracket is on or its range is being edited.
- `CameraModel+Drive.swift`: `handleShutter` passes each hardware event to the lock after handling it; `cancelShutterHolds()` and `hardwareButtonsTurnedOff()` end the lock.
- `NopeSettings.halfPress` (key `NopeSettings.halfPress`), `setHalfPress(_:)`, `reload()`; in `presetExcludedKeys`; `restore(metadata:assistant:shutterSound:halfPress:)`.

### `NopeUI`

- New `HalfPressSettingRow.swift`: the strings (233 to 237), the menu row (one explanation for every choice), "Not Available" with the reason on a device without a Camera Control (a value, never a dimmed menu; the stored choice is kept), and the VoiceOver announcements (once on lock, once when let go without a photo).
- `StatePills.swift`: while a light press holds the lock, the lock pill reads "AE/AF", "AF-L" or "AE-L" and is a status with no action, also in clean view (decision 75). A pill with no actions is drawn as a label, not a button.
- `SettingsSearch.swift`: `SettingsID.halfPress` in Camera after Shutter Sound and before Burst Limit, its title and keywords.
- `SettingsScreen.swift`: the row; `AccessibilitySettingsView.swift`: string 237 in Focus and Exposure Lock on a device with a Camera Control, after the tap-to-focus sentence it refers to ("Lock on the screen") and before the VoiceOver sentence.
- No haptic is added: the Camera Control gives its own.

### App

- `NopeApp.swift`: sets the choice from Settings, reads `AVCaptureSession.supportsControls` for whether the device has a Camera Control, and announces the lock.
- `NopeCaptureExtension.swift`: reads `supportsControls` for the Settings row only; the Lock Screen camera sends no light press in 1.1.0 (design section 40), so its choice stays Off in the model.
- New `DebugTools/SimulatedLightPress.swift` (Debug only): `-NopeSimulatedLightPress` with the notify names `com.photivra.nope.debug.simulatedLightPress.press` and `.release`; `-NopeSimulatedNoCameraControl`.

## Hand-overs to the integrator

Lines in files outside group F's list, each small:

- `Sources/NopeCore/CameraModel.swift` (E): `public let halfPress = HalfPressModel()` after `bracketing`, and `halfPressExposureStarted()` in `beginPending` after `returnedPhotoCount += 1`.
- `Sources/NopeCore/SettingsPresets.swift` (G): `replaceSettings` keeps Half-Press with Shutter Sound (`halfPress: keepsShutterSound ? halfPress : nil`), so a saved preset never changes it and Factory Defaults sets the default.
- `Tests/NopeCoreTests/ShutterSoundTests.swift` (C): `presetExcludedKeys.count` is now `assistantKeys.count + 2`.
- `Tests/NopeCoreTests/SettingsPresetsTests.swift`: `halfPress` added to `notSettings`.
- `Tests/NopeUITests/ManualCoverageTests.swift`: `settings.halfPress` added to `awaitingTopics` while the topic's gate is pending.

## For MW (manual)

- `manual/facts.json`, `halfPress.default`: the text is "Off"; the code's default is Focus and Exposure (decision 83). Its `compare` sentence also says "default Off".
- `manual/en-US/half-press.md`: "It is {fact:halfPress.default} until you turn it on" and "Turn it on" no longer match a default that is on. The topic says the setting is "shown as not available" without a Camera Control, which matches.
- `Tests/NopeUITests/ManualFactsTests.swift`: the comment "The Half-Press setting doesn't exist in code yet" is out of date; the case stays `.pending` while the gate `half-press` is pending.
- The CHANGELOG and What's New need the note near the top, after Shutter Sound (decision 83).

## Open questions

1. No public API delivers the light press. In the iOS 27.2 SDK, `AVCaptureEvent` has only `phase`, `AVCaptureEventInteraction` gives the full presses, and SwiftUI's `onCameraCaptureEvent` has no light-press variant. `AVCaptureSessionControlsDelegate` reports the system overlay for `AVCaptureControl`s, whose lifetime is not a press and release, and adding controls changes the app. So on a device nothing calls `lightPress(_:)` today; only the Debug simulation does, while the setting describes the feature as working. Recommended: the plan's fail path for device check 10 (remove the row, strings 233 to 237 and the Help topic) unless the owner wants it kept built and inert until an API exists.
2. `supportsControls` as "has a Camera Control" is an assumption from its header ("only supported on platforms with necessary hardware") until device check 10.
3. The plan's "Settings or a sheet open" block is not known to the camera model and isn't applied; the astro helper and the focus bracket block the light press, since each sets its own focus or exposure.
4. An accessibility audit finding that is not fixed: at the default text size, with string 237 scrolled to the middle of the iPhone 18 Pro Simulator's screen (iOS 27.2), the audit reports it as "Dynamic Type font sizes are partially unsupported", every time. The row is built exactly like the page's other rows. Neither removing its identifier nor moving it within the section changed this. The audits that walk every Settings page, `testTheAccessibilityPageExplainsTheFade` and the audit at the largest text size all pass, and the sentence is taller at the largest size. `testTheAccessibilityPageSaysWhatALightPressDoes` audits Dynamic Type at the largest size only, as the Shutter Sound tests on this page do, and checks that the sentence grows. No exception was added to the audit. Recommended: decide with the open question 1 outcome; if the sentence ships, look at the audit's screenshot with the owner before setting the finding aside.
