# Upgrading an app built on the package

What to change in an app built on NopeKit, the Swift package behind Photivra Nope Camera, when it
moves to a newer version of the package. One section per release, newest first. Each section lists
every change to the stable tier ([PACKAGE.md](PACKAGE.md), "Three tiers") that can stop an app
from compiling or change what it does, with what to do; then the package's requirements; then
what is new. Every change is also under "For developers" in [`CHANGELOG.md`](../CHANGELOG.md), and
the stable tier is recorded, member by member, in `scripts/package-api-baseline.txt`.

Declarations marked `@_spi(NopeInternals)` are not promised and are not listed here.

## 1.2 to 1.3

Worked out by comparing `scripts/package-api-baseline.txt` and `Package.swift` of 1.2.0 with those
of 1.3.0.

### In short

- An app that calls `FactorySettings`' memberwise initializer sees a deprecation warning.
- An app that reads or sets `writesStandardFileTags` sees a deprecation warning: the choice now
  covers the color space tags only.
- An app that switches over one of 20 enumerations without a `default` handles their new cases.
- An app that also depends on swift-crypto allows version 5.
- Everything else compiles as before. Video is new, and stays off until an app turns it on.

### Changes that can stop an app from compiling

New cases are additions by [PACKAGE.md](PACKAGE.md), "Versions and breaking changes". The new
major version of swift-crypto is in a minor release of the package because it fixes published
advisories (issue #409).

| Declaration | What changed | What to do |
| --- | --- | --- |
| `FactorySettings.init(save:…meterMatch:)` | Deprecated. `init(save:…overlays:overlayOpacity:cleanViewTools:…followsFaces:smoothsPhotoFocus:stabilizesLens:captureControlItems:offersControlsLock:…hiddenManualControls:…showsSteadyHint:showsCloseUpHint:…showsNoRAWOnLensButtons:showsFocalLengths:…meterMatch:video:cameraMode:cameraModeOffer:)` replaces it. The old one passes the package's built-in values: solid backgrounds over the picture, no tool kept in clean view, smooth autofocus off, lens stabilization off, no settings on the capture button, no lock of the controls, no hidden manual control, the close-up hint on, focal lengths on the lens buttons off, `.neutral`, `.photo` and `.photoAndVideo`. | Nothing, unless your app treats warnings as errors. Move to the new initializer before a major version removes the old one; an app without video can pass `.photoOnly` for `cameraModeOffer`. |
| `MetadataSettings.writesStandardFileTags`, `NopeSettings.setWritesStandardFileTags(_:)`, `PhotoDetails.writesStandardFileTags` and the `PhotoDetails` initializer that takes it | Deprecated. `writesColorSpaceTags` and `setWritesColorSpaceTags(_:)` replace them. The old names read and set the same choice. | Nothing, unless your app treats warnings as errors. Rename them, and change the text beside your switch: it no longer decides the version numbers ("Changes in what the package does"). |
| 20 enumerations (next table) | 76 new cases. | Add the cases to each `switch` that has no `default`, or end it with `@unknown default`, which also covers cases added later. |
| swift-crypto | Required from 5.4.0; 1.2.0 required exactly 4.5.2. | If your app or another of its packages requires swift-crypto below 5, raise that requirement. swift-crypto's notes for 5.0 say its interface matches CryptoKit's from Xcode 27. |

The new cases:

| Enumeration | New cases |
| --- | --- |
| `AssistantAction` | `measureWhiteBalance`, `setCameraMode`, `setSound`, `setVideoSwitch`, `startRecording`, `stopRecording` |
| `AutoControlIntent` | `dismissFlickerHint`, `dismissTooBrightHint`, `setSmoothsPhotoFocus(_:)` |
| `CameraIntent` | `setAddedFormat(_:)`, `setCaptureControlItems(_:)`, `setControlsLocked(_:)`, `setLensStabilization(_:)`, `setRedEyeReduction(_:)`, `video(_:)` |
| `CaptureEvent` | `recordingFailed(_:)`, `recordingFinished(_:)` |
| `CaptureFormat` | `added(_:)` |
| `ExposureMode` | `aperturePriority` |
| `LensChangeBlocker` | `recording` |
| `LockedMetadataItem` | `versionNumbers` |
| `ManualControlIntent` | `beginWhiteBalanceMeasurement`, `cancelWhiteBalanceMeasurement`, `matchShutterToFrameRate`, `takeWhiteBalanceMeasurement` |
| `MetadataItem` | `noiseData`, `viewingEnvironment` |
| `MovableOverlay` | `vectorscope`, `waveform` |
| `PhotoDetails.TagEntry.Control` | `notRecognized` |
| `ShortcutOutcome` | `alreadyRecording`, `cameraIsInPhoto`, `cameraIsInVideo`, `cameraIsPhotoOnly`, `cameraIsVideoOnly`, `cameraModeLockedByRecording`, `cameraModeSet(_:)`, `noRecording`, `recordingCancelled`, `recordingNotStarted(_:)`, `recordingStarted`, `recordingTimerStarted(seconds:)`, `soundSet(isOn:)`, `videoNotSaved(_:)`, `videoSaved(_:lacksMicrophone:missesFrames:)`, `videoStillSaving`, `videoUnavailable`, `whiteBalanceMeasured(isAtCameraLimit:)`, `whiteBalanceMeasurementUnavailable`, `whiteBalanceNotMeasured` |
| `ShortcutRequest` | `measureWhiteBalance`, `setCameraMode(_:)`, `setSound(isOn:)`, `startRecording(delaySeconds:)`, `stopRecording` |
| `WatchCommand` | `startRecording(delay:)`, `stopRecording` |
| `WatchRemote.Display` | `countingDownToRecording(secondsLeft:)`, `recording(_:)`, `savingVideo`, `startingRecording`, `videoReady(_:)` |
| `WatchRemote.MainAction` | `startRecording`, `startTimeLapse`, `stopRecording` |
| `WatchResult` | `notRecorded`, `recordingCancelled`, `recordingStopped`, `savedVideo(_:)` |
| `WatchResultPresentation.Line` | `videoLength(_:)`, `videoNotSigned` |
| `WatchStatus` | `countingDownToRecording(secondsLeft:)`, `recording(_:)`, `savingVideo`, `startingRecording`, `videoReady(_:)` |

### Changed declarations that compile as before

Each call written for 1.2 still compiles, because every new parameter has a default value. Only a
reference to the function by its full name, such as `FalseColorMap.init(frame:)`, needs the new
name.

| 1.2 | 1.3 |
| --- | --- |
| `AVFoundationCaptureBackend.init(brand:capture:)` | `init(brand:capture:makeRenderer:)`; `makeRenderer` is `nil` by default. A second initializer, `init(brand:capture:addedFormats:makeRenderer:)`, takes an app's capture step for the photo formats it adds |
| `CaptureRequest.init(…correctsDistortion:preference:)` | `init(…correctsDistortion:stabilizesLens:reducesRedEye:preference:addedFormat:)`; `stabilizesLens` and `reducesRedEye` are `false` by default, and `addedFormat` is `nil` by default, the package's own formats |
| `AssistSettings.init(…followsFaces:)` | `init(…followsFaces:smoothsFocus:holdsAutomaticValues:)`; both new parameters are `false` by default |
| `DeviceControls.init(…meteringSpot:)` | `init(…meteringSpot:smoothsFocus:holdsExposure:holdsWhiteBalance:)`; the three new parameters are `false` by default |
| `ManualCapabilities.init(…supportsNearFocusLimit:)` | `init(…supportsNearFocusLimit:supportsSmoothFocus:)`; `supportsSmoothFocus` is `false` by default |
| `FalseColorMap.init(frame:)` | `init(frame:signal:)`; `signal` is `.preview` by default |
| `FrameAnalysis.init(frame:needs:)` | `init(frame:needs:signal:)`; `signal` is `.preview` by default |
| `FrameAnalysis.init(histogram:focusPeaking:zebras:falseColor:)` | `init(histogram:focusPeaking:zebras:falseColor:waveform:rgbParade:vectorscope:)`; the three new parameters are `nil` by default |
| `LumaFrame.init(width:height:luma:edges:)` | `init(width:height:luma:edges:chroma:)`; `chroma` is `nil` by default, a frame without color |
| `WhiteBalance.init(temperature:tint:)` | `init(temperature:tint:isMeasured:)`; `isMeasured` is `false` by default |
| `PhoneUpdate.init(status:result:unsignedReason:)` | `init(status:result:unsignedReason:recordingSeconds:haptic:)`; both new parameters are `nil` by default |
| `SeriesScreenKeeper.update(isSeriesRunning:isInForeground:keepScreenOn:)` | `update(isSeriesRunning:isRecording:isInForeground:keepScreenOn:)`; `isRecording` is `false` by default |
| `SimulatedCaptureBackend.init(…requestLog:capturePreference:)` | Five new parameters: `measuredWhiteBalance` before `deliversPreview` (an invented value, `placeholderMeasuredWhiteBalance`), and `recordable` (`.none`), `microphone` (`.allowed`), `recordingError` (`nil`) and `reservedStorage` (`nil`) before `requestLog` |
| `TimingOptions.init(…liveActivityEndedDuration:)` | `init(…liveActivityEndedDuration:steadyHintQuietTime:flickerHintQuietTime:tooBrightHintQuietTime:closeUpHintQuietTime:recordingLockSettleTime:recordingPauseLimit:)`; all six are zero by default: a closed steady hint and a closed close-up hint return as in 1.2, a recording that locks its exposure doesn't wait first, and no pause is offered while recording |
| `ExposureReading.init(…longestAutoShutter:)` | `init(…longestAutoShutter:findsFlicker:)`; `findsFlicker` is `false` by default |
| `Lens.init(…reportsStabilization:display:)` | `init(…reportsStabilization:reportsFlicker:addedFormats:display:)`; `reportsFlicker` is `false` and `addedFormats` is empty by default |
| `PictureStyles.init(store:capacity:)` | Now a `convenience` initializer. The class is `final`, so no call changes. |

Three protocols have a new requirement with a default implementation, so a type of your own that
conforms compiles as before: `LocationProviding.locationUpdates()` (the default passes on
`locations()`), `ManualCaptureBackend.measureWhiteBalance()` (the default fails, and the white
balance stays as it is), `ManualCaptureBackend.waitUntilSteady(atMost:)` (the default returns at once) and `PhotoPreviewing.preview(of:)` (the default returns `nil`, and Last
Photo then shows a video without its picture).

`AVFoundationCaptureBackend` and `SimulatedCaptureBackend` now also conform to
`VideoCaptureBackend` and `SoundCaptureBackend`, and `ContentCredentialsSigner` to
`RecordingSigning`.

### Changes in what the package does

- `PictureStyleFileStore.init(folder:recoveredName:)`: the default `recoveredName` is now `"LUT"`;
  it was `"Style"`. Pass `recoveredName: "Style"` to keep the 1.2 name for a table recovered
  without one.
- `MetadataItem.allCases` has a new item, `noiseData`. A list of switches built from `allCases`
  shows it; it is off unless the person or the app's factory settings turn it on. So has
  `viewingEnvironment`, for videos: off, an `amve` box passes only with the nominal value iOS
  writes into standard ProRes, and any other is a blocked entry; on, the box is kept as written.
- The fixed tags the Exif standard asks for no longer hang on one choice. `ExifVersion` and
  `FlashpixVersion` are always in HEIF and JPEG copies, `GPSVersionID` in every file with a
  location, and the standard's blank `DateTime` in a DNG saved without its date.
  `MetadataSettings.writesColorSpaceTags` decides `ColorSpace` and `ComponentsConfiguration`. A
  stored choice of 1.2 with the standard file tags off reads as color space tags off. With the
  default, on, files are the same as in 1.2.
- `PhotoDetails.lockedItems` has a new item, `versionNumbers`, for a photo with a HEIF or JPEG. A
  list built from `LockedMetadataItem.allCases` shows it too.
- `CaptureFormat` has a third kind, `added(_:)`, a photo format an app adds. It appears only in an
  app that passes a capture step for such formats and chooses one
  (`CameraIntent.setAddedFormat(_:)`), so an app that adds none never sees it. For such a photo
  `CaptureFormat.isBayerRAW` is `false`, `SavedPhoto.isProcessedFallback` is `false` and
  `CameraModel.selectedLensDistortionCorrection` is `nil`.
- Video is off until an app gives `CameraModel.video` its options (`VideoOptions`). An app that
  sets nothing records nothing and is never asked for the microphone.

### The package's requirements

| | 1.2 | 1.3 |
| --- | --- | --- |
| Platforms | iOS and iPadOS 26, watchOS 26 | The same |
| Products | `NopeCore`, `NopeCapture`, `NopeDevelop`, `NopeSigning`, `NopeViewfinder`, `NopeWatchLink` | The same |
| Swift tools version | 6.2 | 6.2 |
| C2PA library | Built in this repository from c2pa-rs 0.92.9, a binary target of the package | The package c2pa-swift-offline, 1.0.x from 1.0.2 (c2pa-rs 0.92.10) |
| swift-certificates | Exactly 1.21.1 | From 1.23.1, below 2.0.0 |
| swift-asn1 | Exactly 1.7.4 | From 1.7.4, below 2.0.0 |
| swift-crypto | Exactly 4.5.2 | From 5.4.0, below 6.0.0 |

- The dependencies are version ranges from 1.3.0, so an app's other packages can share them
  ([PACKAGE.md](PACKAGE.md), "Dependencies").
  Commit your app's `Package.resolved` to keep the versions you tested.
- The versions of swift-crypto and swift-certificates fix five published advisories (issue #409).
- The environment variable `NOPE_C2PA_LIB_FROM_SOURCE` is gone with the binary target.
  c2pa-swift-offline's `docs/BUILDING.md` says how to build the library yourself.

### New in 1.3

- **Entries a policy doesn't name.** `MetadataPolicy` and `MovieMetadataPolicy` take
  `unrecognizedEntries`: `.refused`, the default, saves no file that holds an entry outside the
  policy, as 1.2 did; `.kept` saves it, and the entry is marked `Control.notRecognized` in
  `PhotoDetails` and `VideoDetails` so that an interface can show it. An app that keeps such
  entries tells the person: `NopeSettings.notesUnrecognizedEntries` stores whether it does.
  `blockedTags` and `blockedKeys` are the entries a policy knows and never saves, whatever
  `unrecognizedEntries` says. A `switch` over `PhotoDetails.TagEntry.Control` needs the new case.
- **A recording that still holds a blocked entry.** `MovieMetadataPolicy.blockedEntries` is
  `.refused` by default. With `.asked`, `VideoModel.heldDetails` names what the recording holds
  (`HeldDetail`) while the model waits for `VideoIntent.answerHeldRecording(keep:)`. An app's own
  `RecordingSaving` needs no change: `save(...keeps:progress:)` has a default that refuses.
- **The published list.** `docs/file-data.json` holds the documented policies as data, and
  `MetadataField.knownIdentifierNames` the names of the tags left out.
- **Video.** `CameraModel.video` (`VideoModel`), `VideoOptions`, `VideoSettings`,
  `CameraIntent.video(_:)`, `CameraMode` and `CameraModeOffer`, recording to Photos or to an
  external drive, sound, and signing of videos (`RecordingSigning`). An app that turns video on
  needs `NSMicrophoneUsageDescription`.
  [BUILDING-YOUR-OWN-CAMERA.md](BUILDING-YOUR-OWN-CAMERA.md) lists the values in "Customizing
  Photivra Nope Camera's configuration, file by file" (`VideoConfig.swift`).
  A frame rate is a `VideoFrameRate`: a whole number, which can be written as one
  (`settings.frameRate = 24`), or `.fps23_98`, `.fps29_97` or `.fps59_94`, exact fractions. Show
  `framesPerSecond`, formatted for the person's language. `MovieTimecode.text` has a semicolon before
  the frames at 29.97 and 59.94, which count in drop-frame timecode. A build made before 1.3.0 was
  released stored whole rates only; they read unchanged.
  Record Run timecode needs two lines of an app: send `VideoIntent.setRecordRun(_:)` with
  `NopeSettings.recordRun` when the camera appears and when it changes, and pass
  `VideoModel.recordRun` to `NopeSettings.setRecordRun(_:)` when that changes. Without them it counts
  until the app closes. `MovieMetadataOptions.keepsRecordRunWithoutDate`, off by default, keeps it
  counting while the Date and Time detail is off.
  Stabilization is a level, `VideoSettings.stabilization` (`VideoStabilization`): offer
  `VideoChoices.stabilizationLevels`, and name `VideoPlan.stabilization`, the level in use. A camera
  backend of your own lists the levels in `VideoFormatOption.stabilization`, each with its frame
  rates, and says what it did in `RecordedMovie.stabilization`. The on and off value a build made
  before 1.3.0 was released stored reads as Standard or Off.
  `VideoOptions.clipNames`, a `ClipNamePattern`, says how your app names a recording on a drive.
- **More of video.** Pause, offered where `TimingOptions.recordingPauseLimit` allows time paused
  (`CameraModel.offersRecordingPause`); time-lapse (`VideoSettings.isTimeLapse`); HEVC and every kind of
  ProRes (`VideoFormat.allCases`, of which an app offers those in `VideoOptions.offeredFormats`); the
  device's reserved storage for ProRes (`VideoModel.reservedStorage`); a good take mark for a clip on a
  drive (`VideoModel.goodTake`); and `VideoModel.waitsToStart`, a press that waits for the camera.
  `RecordingSaver`'s `freeBytes` with `SystemFreeSpace.bytes(at:)` makes the two files of a take ready
  at the same time. How to wire video is in [BUILDING-YOUR-OWN-CAMERA.md](BUILDING-YOUR-OWN-CAMERA.md),
  "Add video", and what to show in [BUILDING-AN-INTERFACE.md](BUILDING-AN-INTERFACE.md), "Video".
- **The picture alone on a connected monitor.** `cleanMonitorPicture(_:)` with a `MonitorPicture`, from
  `NopeViewfinder`, on iOS and iPadOS 27 (`MonitorPicture.isSupported`). `nil`, the default, leaves the
  system's mirroring. `VideoSettings.showsCleanMonitorPicture` stores the person's choice, off by default.
- **A photo format of your app's own.** `AddedPhotoFormat`, `AddedPhotoCapturing` (your capture
  step, in `NopeCapture`), `AddedFileChecking` (your check of the file, passed with
  `PhotoSaver.checkingAddedFormats(with:)`), `Lens.addedFormats`,
  `CameraIntent.setAddedFormat(_:)` with `AddedFormatChoice`, `CameraModel.addedFormat` and
  `offeredAddedFormats`, `PhotoFile.addedFormat` and `SavedPhoto.addedFormat`. The package holds no
  code for any such format and never calls its photo single-frame Bayer RAW:
  [BUILDING-YOUR-OWN-CAMERA.md](BUILDING-YOUR-OWN-CAMERA.md), "A photo format of your own".
- **LUTs of your app's own, and a store of your own.** `PictureStyle.builtIn(named:id:isEnabled:table:)`
  and `PictureStyles(store:capacity:builtIn:)` list the LUTs your app comes with beside the
  person's (`PictureStyle.isBuiltIn`). `PictureStyle(named:id:isEnabled:table:)` lets a
  `PictureStyleStoring` of your own make styles, and `PictureStyles.reload()` reads a store again
  after something else wrote it: [STORED-DATA.md](STORED-DATA.md), "LUTs and viewfinder tables".
- **Lens correction for the copies, as the person's choice.** `DevelopedFileOptions.lensCorrection`:
  `nil`, the default, leaves the copies to your app's `DevelopmentOptions.lensCorrection`; `true`
  or `false` decides for the photos saved with it, and is stored with the other file options, in
  the settings and in presets. With `true`, `PhotoSaver` develops the copies from a DNG that holds
  the camera's lens correction instructions, in memory only, where the camera gave a list of
  known corrections. The saved RAW is not changed.
- **Settings on the capture button (the Camera Control).** After a light press, the button of
  some iPhones shows a picker over the viewfinder. `NopeSettings.captureControlItems` holds the
  person's choice of `CaptureControlItem` (exposure compensation, ISO, shutter, aperture, lens),
  none unless an app's factory settings name some. To use it: set
  `CameraModel.captureControls.labels` (`CaptureControlLabels`: the titles, SF Symbol names and
  value texts, since the package holds no interface text), send the choice with
  `CameraIntent.setCaptureControlItems(_:)`, and run `CameraModel.observeCaptureControls()` and
  `serveCaptureControlPicks()` as tasks of the camera screen. Offer the setting where
  `CameraModel.captureControls.isSupported`. The pickers have the steps of the controls on the
  screen (`ManualCapabilities.scale(for:)`), in Photo and Video; ISO, shutter and aperture are
  shown only while manual controls are on. The full press is not part of this: it stays a capture
  event of your interface. A capture backend of your own adopts `CaptureControlsBackend`; without
  it nothing is shown. Not yet checked on a device (docs/TESTING.md, "Camera Control on a device").
- **A lock of the controls.** `NopeSettings.offersControlsLock`, off unless an app's factory settings
  turn it on, says whether your interface offers it. `CameraIntent.setControlsLocked(_:)` sets
  `CameraModel.areControlsLocked`, which is never stored and ends when the app leaves the foreground.
  Your interface then ignores touches except on the shutter and on the control that unlocks; the
  model refuses nothing.
- **Lens stabilization for photos.** `NopeSettings.stabilizesLens`, off unless an app's factory
  settings turn it on; send it with `CameraIntent.setLensStabilization(_:)`. Each photo's
  `CaptureRequest.stabilizesLens` then asks for it. The package's backend takes such a photo as a
  bracket of one frame, without the flash, on a lens with `Lens.reportsStabilization`. A capture
  backend of your own reads the request's value.
- **Red-eye reduction is off unless you turn it on.** Up to 1.2 the package left
  `AVCapturePhotoSettings.isAutoRedEyeReductionEnabled` unset, so the camera decided. From 1.3 every
  photo's settings say no. An app that offers the choice keeps the person's value itself and sends
  it with `CameraIntent.setRedEyeReduction(_:)`; each photo's `CaptureRequest.reducesRedEye` then
  allows it, for a processed photo, where the photo output supports it. A capture backend of your
  own reads the request's value.
- **Low light noise reduction for video.** `VideoSettings.reducesLowLightNoise`, off unless an app's
  factory settings or a setting of its own (`VideoSwitch.lowLightNoiseReduction`) turn it on. From iOS 27 the system turns the camera's low light noise reduction
  on by itself for a movie output; the package's camera turns that off and sets it from
  `VideoPlan.reducesLowLightNoise`, where the connection supports it. A `VideoCaptureBackend` of
  your own reads the plan's value.
- **The system's sound processing.** `VideoSettings.usesSystemSoundProcessing`, off unless an app's
  factory settings turn it on. Off, the package's camera sets the audio session's mode to
  `.measurement`, the least processing the system has; on, to `.videoRecording`, as 1.3's test
  builds did. With `.measurement` the system may record with one microphone, so read
  `SoundStatus.supportsStereo` and `directions` before you offer them.
  `VideoPlan.usesSystemSoundProcessing` tells a `VideoCaptureBackend` of your own.
- **Smooth autofocus.** `VideoSettings.smoothsFocus` and `NopeSettings.smoothsPhotoFocus`, both off
  unless an app's factory settings turn them on, for a lens with
  `ManualCapabilities.supportsSmoothFocus`. A capture backend of your own applies
  `DeviceControls.smoothsFocus`.
- **Uncompressed sound.** `VideoSettings.recordsUncompressedSound`, off unless an app's factory settings
  turn it on, asks for Linear PCM. `VideoPlan.recordsUncompressedSound` tells a `VideoCaptureBackend` of
  your own; `VideoDetails.Sound.codec`, `isUncompressed` and `isLossless` say what a saved file holds. The
  package's camera otherwise records the best compressed sound the system takes. Don't offer the switch
  with a format in `SoundModel.formatsWithoutUncompressedSound`; a backend of your own fills it through
  `SoundStatus.uncompressedSound`.
- **Microphone direction.** `VideoSettings.microphoneDirection`, `nil` for the system's choice, reaches a
  `VideoCaptureBackend` of your own in `VideoRequest.microphoneDirection`. `SoundStatus.directions` lists
  what the built-in microphones offer; `offeredDirections(_:)` and `directionRecordsOnlyMono(_:)` say
  what an interface shows.
- **Stored data.** `AppSetting` (settings of an app's own in the package's store),
  `StoredDataUpdate` and `SettingsPresets.reload()`: [STORED-DATA.md](STORED-DATA.md).
- **Viewfinder tables.** `ViewfinderTables` and `ViewfinderTableID`, for previewing Log video
  through a color table.
- **The close-up hint.** `NopeSettings.showsCloseUpHint`, on by default, turns off the suggestion of
  `CameraModel.closeUpLens`, and `TimingOptions.closeUpHintQuietTime` keeps a closed one away for a
  time, through lens changes too.
- **Focal lengths on lens buttons.** `NopeSettings.showsFocalLengths`, off by default, stores
  whether an interface names its lenses by `Lens.equivalentFocalLength` in millimeters in place
  of `Lens.magnification`. The package only stores it; drawing the label is the interface's.
- **Choosing the manual controls.** `NopeSettings.hiddenManualControls` stores the manual controls a
  person chose not to see, none unless your app's `FactorySettings.hiddenManualControls` says otherwise. Give it to
  `ManualControlsModel.hiddenControls`; draw the controls for which `isShown(_:)` is `true`, list
  `shownExposureModes`, and send `CameraModel.leaveHiddenManualControl(_:)` when a person hides one.
  An app that sets nothing shows every control, as before.
- **Opacity of what lies over the picture.** `NopeSettings.overlayOpacity` stores how solid the
  backgrounds over the live picture are, 10% to 100% (`OverlayOpacity`), 100% unless your app's
  `FactorySettings.overlayOpacity` says otherwise. No preset stores it. The package only stores it;
  drawing with it, and keeping text readable at your first value, is the interface's.
- **Tools in clean view.** `NopeSettings.cleanViewTools` stores which viewfinder tools a person keeps while
  the controls are hidden, for Photo and for Video (`CleanViewTools`): none unless your app's
  `FactorySettings.cleanViewTools` says otherwise. Draw the groups `CameraModel.shownTools(keeping:)` gives,
  and pass them to `LiveAnalysisNeeds.needed(for:showing:)`. `needed(for:isCleanView:)` and
  `OverlayOptions.showsLiveReadout(inCleanView:)` answer as in 1.2: the guides stay, the scopes hide.
- **Flicker.** `CameraModel.showsFlickerHint` and `evenShutters` say when lights may flicker in a
  video and which shutter speeds avoid it (`LightFlicker`), where the camera reports flicker
  (`Lens.reportsFlicker`, iOS 27).
- **Too bright for the shutter.** `CameraModel.showsTooBrightHint` says when a video is at least 1 EV
  over at a shutter set by hand, with ISO at its lowest and the aperture as closed as it goes. It follows
  `VideoSettings.showsTooBrightHint`, on by default; `AutoControlIntent.dismissTooBrightHint` closes it for
  your app's `TimingOptions.tooBrightHintQuietTime`.
- **An exposure for each mode.** Photo and Video each keep their own ISO, shutter speed and aperture, and
  a `CameraSetup` holds both (`videoISO`, `videoShutter`, `videoAperture`). An app whose modes share one
  set passes `VideoOptions.keepsExposurePerMode` as `false`.
- **The largest size, with no choice.** `VideoOptions.recordsLargestSize` is `false` unless your app
  passes `true`, so nothing changes for an app that offers sizes. With `true`, every video has the
  largest size the lens has in the format, at the frame rate and with the stabilization in use, on
  the storage in use; `VideoSettings.resolution` is not read, `VideoChoices.resolutions` is empty,
  `VideoChoices.frameRates` lists every rate the format has in any size, and
  `VideoChoices.resolution(at:)` says which size a rate is recorded in.
- **Holding a control.** `ManualControlIntent.step(_:by:)` with 0 steps now holds the camera's exact value;
  in 1.2 it moved it to the nearest step, a jump that shows in a video. The aperture is still held at a
  recommended stop. Focus has 100 steps, where it had 20.
- `DeviceControls.heldExposure`, `holdsExposure` and `holdsWhiteBalance`: what a recording with
  `VideoSettings.locksExposureAndWhiteBalance` on keeps. A `ManualCaptureBackend` of your own that
  records video sets `heldExposure` in place of `exposure`, and locks white balance while
  `holdsWhiteBalance` is `true`; one that ignores them records with everything automatic.
- `DeviceControls.exposurePoint`: where auto exposure meters while Metering is Center.
- The quick start in [BUILDING-YOUR-OWN-CAMERA.md](BUILDING-YOUR-OWN-CAMERA.md), compiled in `Tools/PackageConsumer`.
