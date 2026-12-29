# What a light press on the Camera Control changes

Status: accepted 2026-12-27 (the maintainer's decision), for 1.3.0: a setting chooses what the Camera Control changes, it is off by default, and it works in Photo and Video.

Evidence note: what the button can do is taken from Apple's documentation, cited below. The code is unit-tested with a fake button. Nothing here was tried on a device; section 6 lists what is unproven.

## 1. What Apple offers

From Apple's article "Enhancing your app experience with the Camera Control", the `AVCaptureControl` and `AVCaptureIndexPicker` references, and the Human Interface Guidelines' "Camera Control" page:

- A light press shows an overlay with one control of the app's. A slide along the button changes it. A light double press lists the app's controls, to choose another.
- A control is an `AVCaptureSlider` (a number in a range) or an `AVCaptureIndexPicker` (one of a list of titled options), with a short title and an SF Symbol.
- A session takes controls where `AVCaptureSession.supportsControls` is true, up to `maxControlsCount`, and shows them only when it has a controls delegate.
- A control can be turned off (`isEnabled`); the guidelines ask for that rather than removing a control that can't be used at the moment.
- The full press is not a control: it reaches the app as a capture event, which the app already uses as its shutter ([Buttons and a keyboard](../../manual/en-US/buttons.md)).
- iPad has no Camera Control.

## 2. The setting

Settings › Camera › **Camera Control**, after Pinch. The row shows "Off", or how many settings are on ("2 of 5"), over the line "Choose what a light press on the Camera Control changes." It is shown only where the session supports controls.

The page has one switch per setting, each with a line that says what it does:

| Switch | Line |
| --- | --- |
| Exposure Compensation | Makes the picture brighter or darker. |
| ISO | Sets the ISO while Manual Controls are on. |
| Shutter | Sets the shutter speed while Manual Controls are on. |
| Aperture | Sets the aperture while Manual Controls are on, on a lens that can change it. |
| Lens | Switches between the rear lenses. |

Under the list: "Press the Camera Control lightly to show a setting, and slide to change it. Press lightly twice to choose another setting." and "A full press still takes the photo, or starts and stops a video. The settings are the same in Photo and Video."

- **Only what the device can use.** The row is shown where the session supports controls (`CaptureControlsModel.isSupported`). On the page, Aperture has a switch only where a lens has a variable aperture, and Lens only where there is a choice of lenses (`CameraControlOffer`); the row's count is of the switches listed. A switch left on by a preset from another device is kept, not counted, and adds no picker.
- **Off by default.** Every switch is off (`FactorySettingsConfig`), so a light press changes nothing until the person chooses.
- **One choice for Photo and Video.** There is no second list.
- **Stored as a setting**: in presets, Factory Defaults and the Lock Screen camera's copy (`NopeSettings.captureControlItems`).
- **No Honesty text.** The page describes a button; it makes no claim about a file or its processing.

## 3. What the button shows

Every setting is an index picker with the steps of the control on the screen (`ManualCapabilities.scale(for:)`) and the same value texts (`ControlText.value`), so the button and the screen can't disagree and the button introduces no value the screen doesn't have. The lens picker lists the lens group (`CameraSwitch.lensGroup`) with the lens buttons' labels.

When each picker exists (`CameraModel.captureControlPickers()`):

| Picker | Exists | Can be changed |
| --- | --- | --- |
| Exposure Compensation | The lens has the control | The camera runs and manual exposure doesn't block it |
| ISO, Shutter, Aperture | Manual Controls are on and the control can be set on this lens | The camera runs |
| Lens | Two or more lenses in the group, and the lens in use is one of them | The camera runs and the lens may change (no series, no recording that keeps it) |

While the controls are locked (Lock Controls), no picker can be changed; a full press still works (the maintainer's decision of 2026-12-28). A picker that exists but can't be changed is turned off, not removed. Pickers are replaced only when the set or their options change (a lens change, Manual Controls on or off, Photo to Video); otherwise only the selection and the enabled state are updated.

A pick is performed with the intents the screen uses (`ManualControlIntent.setValue`, `AutoControlIntent.setExposureCompensation`, `CameraIntent.selectLens`), so every rule of those applies. A pick of the option the picker already shows is ignored.

## 4. Where the code is

- `NopeCore`: `CaptureControlItem`, `CaptureControlPicker`, `CaptureControlsModel`, `CameraModel+CaptureControls` (the rules), `CaptureControlsBackend` (what a capture backend implements). It holds no interface text: the app passes `CaptureControlLabels`.
- `NopeCapture`: `CaptureControlsHardware` and the backend's forwarding; `SystemCaptureControls` holds the `AVCaptureIndexPicker`s and is the session's controls delegate. It needs a device, so it is excluded from the coverage gate.
- `NopeUI`: `CameraControlSettingsView` and `CameraControlText`; `CameraControlButton.labels` for the app and the Lock Screen camera.

## 5. Accessibility

The page is a list of standard switches; each description is the switch's VoiceOver hint. It is audited at the default and the largest text size and right to left (`CameraControlUITests`). The overlay is drawn by iOS.

## 6. Unproven until run on a device

The steps are in docs/TESTING.md, "Camera Control on a device". Open questions:

- Whether the overlay appears in the Photo and the Video session, and in the Lock Screen camera.
- How many pickers iOS takes (`maxControlsCount`), and which are left out with all five on.
- How usable the long lists are (ISO about 30 steps, shutter about 55). If they are not, a slider is the alternative for those two.
- Whether replacing the pickers pauses the viewfinder or drops a frame while recording.
- Whether setting a picker's selection from the app reports a pick.
- Whether "Exposure Compensation" fits as a picker's title.
