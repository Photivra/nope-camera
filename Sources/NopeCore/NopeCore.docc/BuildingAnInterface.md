# Building an interface

Write a minimal interface for an app built on the package: it renders the camera state and sends intents.

## Overview

The package has no interface of its own. Any interface (minimal, accessibility-first,
iPad-specific or experimental) talks to the camera the same way: it observes a ``CameraModel`` and sends it ``CameraIntent`` values. It needs nothing
from `NopeCapture`, `NopeDevelop` or `NopeSigning`.

### Render every state

Switch over ``CameraModel/state`` and give each ``CameraState`` case a presentation. Each case's
documentation says how to present it. This text-only interface is compiled and run by
`BuildingAnInterfaceExampleTests` in `Tests/NopeCoreTests`, so it stays correct:

```swift
@MainActor
struct TextInterface {
    let model: CameraModel

    func render() -> String {
        switch model.state {
        case .starting: "Starting"
        case .needsPermission: "Press Allow to use the camera"
        case .permissionDenied: "Camera access is off"
        case .unavailable: "No camera"
        case .ready(let capabilities): "\(capabilities.lenses.count) lens(es)"
        }
    }

    func appear() async { await model.send(.start) }
    func pressAllow() async { await model.send(.requestPermission) }
}
```

### Send intents, not commands

Send ``CameraIntent/start`` once when the interface appears, and
``CameraIntent/requestPermission`` only when the person presses a button. Send
``CameraIntent/selectLens(_:)`` when the person picks a lens and ``CameraIntent/capture`` from
the shutter. The model decides what happens next. Disable the lens controls while
``CameraModel/lensChangeBlocker`` is not `nil` (its value says why); the model ignores a lens
change then anyway.

While the interface is visible, run ``CameraModel/observeEvents()`` (in SwiftUI, a second
`.task`), so interruptions and heat reach ``CameraModel/sessionStatus``.

### Show the camera

In the ready state, render:

- the lenses from the capabilities, with ``CameraModel/selectedLensID`` marked;
- ``CameraModel/captureFormat``: say plainly when it is the processed fallback;
- ``CameraModel/sessionStatus``: each case's documentation says what to show;
- ``CameraModel/captureStatus``: announce each result. A saved photo's
  ``SavedPhoto/signature`` must be shown: never present an unsigned photo as signed;
- a viewfinder for ``CameraModel/previewSource``. `NopeCore` can't show video, so the app target
  gives your interface a view for the handle; the standard app uses `AVCaptureVideoPreviewLayer`.

Enable the shutter only when ``CameraModel/canCapture`` is `true`.

### Offer manual controls

Manual controls are off by default and stay hidden until the person turns them on. A control
that turns them on or off, such as a Manual Controls button, calls
``CameraModel/setManualControls(_:settings:)``, which stores the "Manual controls" option
(``NopeSettings/showsManualControls``) and turns them on or off at once, including after the
astro helper turned them on. An interface that also lets the option change elsewhere sends
``ManualControlIntent/setEnabled(_:)`` when it changes. While ``ManualControlsModel/isEnabled``
is `true`, read ``CameraModel/manual``:

- show every ``ManualControl`` in the same order, with ``ManualControlsModel/availability(of:)``
  for each: adjustable, fixed (such as a fixed aperture), blocked, or not available;
- show ``ManualControlsModel/value(of:)``, marked Manual or Auto with
  ``ManualSettings/isManual(_:)``;
- draw sliders over ``ManualControlsModel/scale(for:)``, and make each control a VoiceOver
  adjustable element that sends ``ManualControlIntent/step(_:by:)``;
- offer ``ManualControlsModel/exposureModes`` and send ``ManualControlIntent/setExposureMode(_:)``;
- offer "Set All Controls to Auto" (``ManualControlIntent/allAuto``) whenever ``ManualSettings/isAutomatic`` is
  `false`.

Run ``ManualControlsModel/observeReadings()`` in another `.task`, so the values the camera is
using reach the interface. In full auto the readings drive the fast shutter rule and the hints,
so run it whether or not manual controls are on.

### Offer the full-auto aids

These work with manual controls off, and never change a manual setting
(``AutoControlIntent``):

- tap to focus: send ``AutoControlIntent/focusAndExpose(at:)`` with the tapped point divided by
  the viewfinder's size (``FramePoint/normalized(locationX:locationY:width:height:)``), and draw
  a focus mark at ``ManualControlsModel/focusTarget``; offer a lock button that sends
  ``AutoControlIntent/lockFocusAndExposure(at:)`` and, once
  ``FocusTarget/isLocked``, ``AutoControlIntent/unlockFocusAndExposure``. Show these only where
  ``ManualCapabilities/supportsTapToFocus``;
- exposure compensation: while ``ManualControlsModel/canAdjustExposureCompensation``, send
  ``AutoControlIntent/setExposureCompensation(_:)`` or
  ``AutoControlIntent/stepExposureCompensation(by:)``;
- Close-Up: where ``ManualCapabilities/supportsNearFocusLimit``, send
  ``AutoControlIntent/setNearFocusLimit(_:)``;
- Far Focus: where ``ManualCapabilities/supportsFarFocusLimit``, send
  ``AutoControlIntent/setFarFocusLimit(_:)`` (it lifts the near limit, and Close-Up lifts it);
- send the person's ``NopeSettings/followsFaces`` with ``AutoControlIntent/setFollowsFaces(_:)``,
  their ``NopeSettings/smoothsPhotoFocus`` with ``AutoControlIntent/setSmoothsPhotoFocus(_:)`` (offer
  it where ``ManualCapabilities/supportsSmoothFocus``),
  their ``NopeSettings/stabilizesLens`` with ``CameraIntent/setLensStabilization(_:)`` (offer it
  where ``Lens/reportsStabilization``),
  their ``NopeSettings/captureControlItems`` with ``CameraIntent/setCaptureControlItems(_:)`` (offer
  it where ``CaptureControlsModel/isSupported``; set ``CaptureControlsModel/labels`` first, and run
  ``CameraModel/observeCaptureControls()`` and ``CameraModel/serveCaptureControlPicks()`` as tasks
  of the camera screen, so the capture button shows the pickers and its picks are performed),
  and their ``NopeSettings/photoSizes`` with ``CameraIntent/setPhotoSizes(_:)`` (offer a size
  only from ``Lens/photoSizeChoices``, and disable the size controls with a reason while
  ``CameraModel/photoSizeChangeBlocker`` is ``PhotoSizeChangeBlocker/runningSeries``; a size sent
  while the camera is busy waits until it is free);
- show "Hold it steady or use a tripod." while ``CameraModel/showsSteadyHint`` (it is only ever
  `true` in Photo with Manual Controls off; keep it at least two seconds once shown, so it can be
  read, but hide it at once in Video),
  and offer a button to switch to ``CameraModel/closeUpLens`` when it isn't `nil` (it follows the
  person's ``NopeSettings/showsCloseUpHint``);
- send the person's ``NopeSettings/fastShutter`` with ``AutoControlIntent/setFastShutter(_:)``. Clean view is ``CameraModel/isCleanView``, set with
``CameraIntent/setCleanView(_:)``; it never hides a warning that changes what the photo is, such
as the no-RAW badge;
- where the person's ``NopeSettings/offersControlsLock`` is on, offer a control that sends
  ``CameraIntent/setControlsLocked(_:)``. While ``CameraModel/areControlsLocked``, ignore touches
  except on the shutter and on the control that unlocks, which a touch must hold and VoiceOver,
  Voice Control and Switch Control activate as any button. The model disables the capture button's
  pickers meanwhile (``CameraModel/captureControlPickers()``); its full press still works. Unlock when the person turns the setting
  off.

### Test against a simulated backend

Create the model with a ``SimulatedCaptureBackend`` to drive every state without a camera:

```swift
let backend = SimulatedCaptureBackend(
    permission: .notDetermined,
    permissionAfterRequest: .authorized,
    capabilities: DeviceCapabilities(lenses: [Lens(id: "wide", kind: .wide, bayerRAWFormat: "bgg4")]),
    capturePreference: .bayerRAWWhereAvailable
)
let interface = TextInterface(
    model: CameraModel(driveOptions: configuration.drive, timingOptions: configuration.timing, backend: backend))
```

`configuration` is your app's ``NopeConfiguration``: the model takes its lists and limits
(``DriveOptions``) and its timings and warning thresholds (``TimingOptions``), and the package has
no default for either.

In a SwiftUI interface, pass the model to your root view and read ``CameraModel/state`` in
`body`; observation updates the view when the state changes.

### Read a full interface

Photivra Nope Camera's own interface, `NopeUI`, is built on this contract with the package's
stable tier only. It is app code, not part of the package: its views in `App/NopeUI/`, its
resources in `App/NopeUIResources/` (built as `NopeUIResources.bundle`), the values the app
passes to the package in `App/NopeUI/Configs/`, its unit tests in `App/NopeAppUnitTests/` (a test
target with no host app), and the wiring in `App/NopeApp/NopeApp.swift`. You can read how it is
set up as a reference for your own app; it is not part of the stable tier and changes with the
app in any release. <doc:BuildingYourOwnCamera> covers the rest of an app, and
`docs/BUILDING-AN-INTERFACE.md` in the repository lists what Photivra Nope Camera's app target
gives its interface.

License and permissions: to be written; awaiting legal review (decision 186).
