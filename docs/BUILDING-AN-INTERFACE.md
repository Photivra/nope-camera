# Building an interface

The package in this repository has no interface of its own: an app brings its own, built on
`NopeCore`. Photivra Nope Camera's interface, `NopeUI`, is app code in `App/NopeUI/`, and is one
such interface. You can write another (minimal, accessibility-first, iPad-specific or
experimental) without touching capture, privacy, signing or development code. This guide explains
how in plain English. The full walkthrough, with a compiled example, is the DocC article
"Building an interface" in `NopeCore`
([`Sources/NopeCore/NopeCore.docc/BuildingAnInterface.md`](../Sources/NopeCore/NopeCore.docc/BuildingAnInterface.md)).
How to set up the rest of an app (the package, the brand, the configuration and the wiring) is in
[BUILDING-YOUR-OWN-CAMERA.md](BUILDING-YOUR-OWN-CAMERA.md), with the example app,
[`Examples/ExampleCamera/`](../Examples/ExampleCamera/), whose camera screen is a small interface
on this contract.

## The contract

Your interface depends on `NopeCore` only. It does three things:

1. **Reads state.** `CameraModel.state` is a `CameraState`: `starting`, `needsPermission`,
   `permissionDenied`, `unavailable`, or `ready` with the device's `DeviceCapabilities`. The
   documentation of each case says how to present it.
2. **Sends intents.** Call `CameraModel.send(_:)` with a `CameraIntent`: `.start` when your
   interface appears, `.requestPermission` when the person presses your "Allow" button,
   `.selectLens(id)` when they pick a lens and `.capture` from your shutter. While it is
   visible, also run `CameraModel.observeEvents()` so interruptions and heat are applied.
   In the ready state, render `sessionStatus`, `captureStatus`, `selectedLensID` and
   `captureFormat` (say plainly when it is the processed fallback; when `captureStatus` is
   `.saved`, always say whether the photo is signed), and enable the shutter only
   when `canCapture` is true and your lens controls only while `lensChangeBlocker` is `nil` (its
   value says why the lens can't change now). Disable
   photo size controls during a series (`photoSizeChangeBlocker == .runningSeries`) and say why.
3. **Holds no rules.** Don't decide privacy, formats, exposure or what the device supports. If
   you need a decision, it belongs in `NopeCore` as state or a capability value.

`CameraModel` runs on the main actor and uses Observation, so a SwiftUI view that reads `state`
updates automatically.

Settings work the same way. `NopeSettings` holds the formats, the metadata switches
(`MetadataSettings`), signing, manual controls and clean view. Read its properties and change
them only through its methods (`setFormat(_:isSelected:)`, `setMetadataItem(_:isIncluded:)`,
`setRemovesAllOptionalDetails(_:)`, `setSignsPhotos(_:)` and the others), which apply the
rules and save the change. Show a metadata switch only where `MetadataItem.isOfferedInSettings`
is true, with a text field for `nameAndCopyright` (`setCopyrightNotice(_:)`), and every `LockedMetadataItem` as locked, with its reason. Privacy and Honesty wording
must not claim more than `docs/research/privacy-claims.md` supports.

## Steps

1. Create a module or target that imports `NopeCore` (and SwiftUI, if you use it), with a plain
   `import`: the stable tier is all an interface needs ([PACKAGE.md](PACKAGE.md)).
2. Write a root view that takes a `CameraModel` and switches over `state`.
3. Send `.start` when it appears (`.task { await model.send(.start) }` in SwiftUI).
4. In the app target, make the `CameraModel` and pass it to your root view (the example's
   `ExampleCameraApp.swift`; Photivra Nope Camera's `App/NopeApp/NopeApp.swift`). For the live
   viewfinder, show `Viewfinder(source:background:)` from `NopeViewfinder` for
   `CameraModel.previewSource`, because `NopeCore` can't show video.
5. Test it against `SimulatedCaptureBackend`, which can put the model in every state without a
   camera, and add a UI test with `performAccessibilityAudit()` for each state.

## Manual controls

Manual controls are off by default; the Manual Controls button on the camera turns them on and
off with `CameraModel.setManualControls(_:settings:)`, which stores the "Manual controls" option
and sends `.manual(.setEnabled(_:))` at once. Everything about them is in
`CameraModel.manual` (`ManualControlsModel`): which controls the selected lens offers
(`availability(of:)`), the steps of each one (`scale(for:)`), the value in use (`value(of:)`), the
exposure modes, bracketing and interval shooting (which, unlike the other manual intents, work
in full auto too; the `.interval` drive mode starts a series from the shutter, and a bracket that
is on (`CameraModel.isBracketOn`) is what the shutter takes in Single or with the self-timer). A
series stops after a number of photos or a time (`IntervalSettings.stopAfter`); for a timed one
show the time left from `intervalProgress.secondsLeft(at: model.clock.now())` and the end time
from `endDate(clock: model.clock)` (its end is a moment of the monotonic clock, keeps running
while the series is paused, and doesn't move when the device's time is changed), and while `intervalBlocker` is set, disable Start
and say why. Offer the series' options (`IntervalSettings.startDelay`, `stopsOnLowBattery`,
`checksStorage`, `retakesInterruptedPhotos`, `showsEstimate`); show the battery and storage
options only where `deviceStatus.canRead`, the estimate from `intervalEstimate` as bounds ("at
least", "at most", "up to", "about"), the start delay's countdown from
`drive.countdown.remainingSeconds` with Stop, `intervalProgress.missed` beside the count, and
how the last series ended from `manual.lastIntervalResult`. Astro is not a drive mode: offer it
as a switch where you offer interval shooting (`deviceOffersAstro`, `canUseAstro`), turned on
and off with `setAstro(_:settings:)`. Send `.manual(...)` intents to change them; the
model keeps the combination valid for the lens. Offer "Set All Controls to Auto" whenever
`manual.settings.isAutomatic` is false. The full-auto aids (tap to focus and the lock, exposure
compensation, Close-Up, Far Focus, Focus on Faces, the fast shutter choice and the magnifier) are `.auto(AutoControlIntent)`
intents that work with manual controls off; see the DocC article for what to show. Show Close-Up
and Far Focus only while `manual.autoFocusIsInUse` (they limit autofocus only), and the flash
only while `shutterUsesFlash` (no flash in Burst, with a bracket or with Astro). Run
`manual.observeReadings()` in a second `.task` so the
values the camera is using appear. Clean view is `CameraModel.isCleanView`; it must never hide
a warning that changes what the photo is.

## Drive modes, storage and battery

The shutter, and every hardware shutter, sends `.capture`; the model applies `drive.mode`
(single, a 3 or 10 second self-timer, or burst), and the same intent stops a running countdown
or burst. Enable the shutter with `canPressShutter`, not `canCapture`, so it can stop them. Show
`drive.countdown.remainingSeconds` and `drive.burstProgress` with a visible way to stop each
(`.drive(.cancelTimer)`, `.drive(.stopBurst)`), and announce them. Pass the hardware buttons'
phases to `model.shutter(_:from: .hardware)`, straight from their event handler. In burst mode,
also pass the on-screen shutter's touch to `model.shutter(.pressed, from: .onScreen, press:)`
when it goes down and `.released` or `.cancelled`, with the same press number, when it comes up
or the finger slides off, and skip that touch's `.capture`: holding takes a burst and a tap one
photo. Call it with no `Task` in between, so a release can't overtake its press (issue #100). Offer `.drive(.startBurst)` as a button and an accessibility action, so no one has to hold
the shutter, and the speeds in `burstSpeeds` with `.drive(.setBurstSpeed(_:))`. Choose Timer
with `drive.timerDelay`, and change the delay with `.drive(.setTimerDelay(_:))`. To keep these
across launches, as the app does (issue #265), send `model.restoreDrive(from: settings)` once the
settings are read (after `settings.forgetTimerStartIfHidden()`) and store each change of `model.rememberedDrive` with
`settings.storeRememberedDrive(_:changedFrom:)`. Offer only the
modes the person shows (`DriveModeVisibility.shown(offered:hidden:current:)` with
`NopeSettings.hiddenDriveModes` and `CameraModel.currentShootingMode`), and show "Hold it steady
or use a tripod." while `showsSteadyHint` is `true`; it is `false` when the person turned the hint
off (`NopeSettings.showsSteadyHint`, carried in `saveSettings`) or closed it: a close button
sends `.auto(.dismissSteadyHint)`, which hides it for at least your app's
`TimingOptions.steadyHintQuietTime` and until the shutter is fast enough again. Suggest
`closeUpLens` while it isn't `nil`, and close that hint with `.auto(.dismissCloseUpSuggestion)`; it
follows `NopeSettings.showsCloseUpHint` and `TimingOptions.closeUpHintQuietTime`. In
Video, say that lights may flicker while `showsFlickerHint` is `true`, naming the speeds in
`evenShutters`, and close it with `.auto(.dismissFlickerHint)`; it follows
`VideoSettings.showsFlickerHint`, and is never `true` on a camera that doesn't report flicker
(`Lens.reportsFlicker`), so offer its switch only where one does. Say that the video is too bright
for the shutter, and that an ND filter or a faster shutter helps, while `showsTooBrightHint` is
`true`, and close it with `.auto(.dismissTooBrightHint)`; it follows
`VideoSettings.showsTooBrightHint`. Show one hint at a time. Show
`burstProgress.rate` only when it isn't `nil`, and dim the shutter while
`burstProgress.isSaving` (`canPressShutter` does). Pass a `DeviceStatusReading` to `CameraModel` and show
`storageWarning` and `deviceStatus.batteryWarning`. During an interval series, call
`SeriesScreenKeeper.update(isSeriesRunning:isInForeground:)` so the screen stays awake and is
dimmed, with a visible way to brighten it.

To take requests from Siri and Shortcuts, run `serveShortcuts(from:settings:presets:)` with the app's
`ShortcutInbox` in a `.task` while the camera is shown; the intents call `submit(_:)`.

## Video

Video exists only in an app that passes its options ([BUILDING-YOUR-OWN-CAMERA.md](BUILDING-YOUR-OWN-CAMERA.md),
"Add video"). Show none of this while `CameraModel.video.isAvailable` is `false`. All of it is in
`CameraModel.video` (`VideoModel`), and every change is a `.video(VideoIntent)` intent.

**Carry the settings.** The package stores the person's choices and the camera uses them, but your
interface passes them on, when the camera appears and each time they change. Photivra Nope Camera's
`App/NopeApp/Camera/FollowsVideoSettings.swift` does all of this in one view modifier:

- `.setOffer(_:)` with `NopeSettings.cameraModeOffer`, first, then `.setMode(_:)` with `cameraMode`
  and `.setSettings(_:)` with `video`. Store `VideoModel.mode` back when it changes.
- `.setRecordRun(_:)` with `recordRun`, and store `VideoModel.recordRun` back when it changes, for
  Record Run timecode.
- Count the takes of named clips: when a recording is saved to a drive under a clip name
  (`SavedRecordingPlace.savedClipName`), call `VideoSettings.advanceClipTake(after:pattern:)` and
  store the result.
- Ask iOS for time to finish when the app goes to the background while a recording runs or saves
  (`BackgroundTimeRequesting`).

**The mode and the record button.** Show the button between Photo and Video while
`offersModeButton` is `true`. In Video the shutter's `.capture` starts and stops a recording, and
`canPressShutter` says when it can be pressed. Give every `RecordingState` in `video.state` a
presentation: starting, recording with the time since its start, paused, stopping, saving (`saveStep`
says what is being done), saved, and failed with its `RecordingError`. While `waitsToStart` is
`true`, show that the press was taken: the recording starts by itself once the camera is ready, which
can take seconds. Close a result with `.dismissResult`.

**While recording.** Show Pause or Resume (`.pauseRecording`, `.resumeRecording`) only while
`offersRecordingPause` is `true`; keep its place while `hasRecordingPause` is. Say "about" with
`recordingSecondsLeft(at:)`, which is an estimate, warn while `isBatteryLowWhileRecording` is
`true`, and keep the screen on while `keepsScreenForRecording` is.

**The format and its choices.** `video.plan` is what the camera records now, and the format line's
source. For a settings screen, take `videoSettingsLens` and ask
`video.choices(for:settings:)`: it lists the formats, sizes, rates and stabilization levels to offer,
says which formats need a drive (`needsDrive`) or the device's reserved storage
(`needsReservedStorage`), and which rates to dim
(`frameRatesTooFastForTwoFiles`). `ConsumerRecording.swift` in `Tools/PackageConsumer` reads each of
them.

**Sound.** Draw `video.sound.meter`, with text for a clip (`.clearClipping` removes the mark), and
say why there is no sound while `noSoundReason` isn't `nil`. Send `.findMicrophones` when your list
of microphones opens.

**Drives.** `.findDrives` shows the system's question about access the first time, so send it only
for the person's own tap. `video.drives.connected` lists the drives, and `video.place` says where the
next recording goes. Offer `.markGoodTake` while `goodTake?.canMark` is `true`.

**A recording that holds a detail it should not.** With `MovieMetadataPolicy.blockedEntries` at
`.asked`, `heldDetails` isn't `nil` while the model waits: name the details, and send
`.answerHeldRecording(keep:)`. Until the answer the recording isn't saved, and after "no" it is
deleted. With the package's own value, `.refused`, you never see this.

**The picture.** `videoDimensions` is the recorded size. `FrameGuideGeometry.picture(of:areaAspectRatio:)`
gives the part of your area the recording shows, and `guide(_:on:areaAspectRatio:isTurned:)` and
`safeArea(share:of:)` where the frame guide and the safe area lie. The package has no layout: where
the picture and the controls stand is yours.

## Photivra Nope Camera's interface

`NopeUI` is the interface of Photivra Nope Camera, built on this contract and following the
approved layout in [`design/camera.html`](design/camera.html). It is a target of the app's
project, not part of the package. You can read how it is set up as a reference for your own
app (decision 213); [BUILDING-YOUR-OWN-CAMERA.md](BUILDING-YOUR-OWN-CAMERA.md), "Photivra Nope
Camera's interface as a reference", links each folder. These folders are not part of the
package's stable tier, and change with the app in any release.

License and permissions: to be written; awaiting legal review (decision 186).

How the app hosts it, which shows what an interface may need from its app target:

- **Its camera's parts.** Its tiles, pills and warning chips come from three lists inside
  `NopeUI`: `QuickControls.builders` (camera toggles), `StatePills.builders` (non-default states)
  and `CameraWarnings.builders` (persistent warnings); the layout places them. They are internal
  to `NopeUI` and change with the app.
- **Four environment values for the camera**, set by the app target: `cameraUprightRotation`
  (which way up the iPhone is held), `cameraPresentsSheet` (so the app can rotate sheets while
  the camera stays in portrait), `openAppSettings` (Open Settings buttons; leave it `nil` and they
  are hidden) and `openPhotosApp` (Open in Photos in the Last Photo viewer and among the
  thumbnail's VoiceOver actions, and Open Photos in the Last Photo spot before the first photo
  since the app opened; leave it `nil`, as the Lock Screen camera does, and both are hidden and the
  spot starts empty).
- **A fifth, `sceneActivitySource`,** for a host whose scene phase isn't reliable: set to
  `.shownWhileRunning`, its screens count as active while they run, and the privacy cover is
  never drawn. The Lock Screen camera does this; the app leaves the default, `.system`.
- **The last photo.** A tap on the thumbnail opens the Photos app or the Last Photo viewer, as
  `NopeSettings.lastPhotoOpens` chooses (`LastPhotoSpot.tap`; touch and hold opens the viewer with
  Photos chosen; issue #263). The viewer (`PhotoViewer.swift`) shows `CameraModel.sessionPhotos`
  and tells the model it is open with `CameraIntent.setViewerOpen(_:)`. Each `SavedPhoto` carries
  its `thumbnail` and `details`, and each `SessionPhoto` its preview, for your own last-photo view.
- **Help's pictures** need one more value, `manualImages`: `NopeUI` finds the bundled files
  (`ManualImageProvider.bundled(decode:)`) but imports only SwiftUI, and SwiftUI's
  `Image(_:bundle:)` didn't find them, so the app decodes each file (the app's own provider reads
  it with `UIImage`). Left unset, each picture draws its alternative text.

## Rules that still apply

Whatever your interface looks like, the package's guarantees hold under it ([AGENTS.md](../AGENTS.md),
"The package's guarantees"), and its statements are your app's own: a privacy or processing
statement is true only for the configuration your app passes
([BUILDING-YOUR-OWN-CAMERA.md](BUILDING-YOUR-OWN-CAMERA.md), "Your app's statements, and how to
check them"). Photivra Nope Camera's interface also follows the app's own rules in AGENTS.md:
native controls, Dynamic Type, VoiceOver labels, 44-point touch targets, every string in a String
Catalog in every language that ships, and wording that never claims more than is true.

## Reference

- Building a whole app: [`docs/BUILDING-YOUR-OWN-CAMERA.md`](BUILDING-YOUR-OWN-CAMERA.md)
- The package's tiers and versions: [`docs/PACKAGE.md`](PACKAGE.md)
- API: [`docs/api/NopeCore.md`](api/NopeCore.md)
- Architecture: [`docs/ARCHITECTURE.md`](ARCHITECTURE.md)
- Tests: [`docs/TESTING.md`](TESTING.md)
