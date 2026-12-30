import Foundation

/// A request an interface sends to ``CameraModel``.
///
/// Stability: stable since 1.2.
///
/// Intents are the only way an interface changes the camera. They carry no business rules: the
/// model decides what each one means.
public enum CameraIntent: Equatable, Sendable {
    /// Check permission and capabilities, then start the camera with the default lens. Send it
    /// once when the camera screen appears.
    case start

    /// Ask the person for camera access. Send it only from ``CameraState/needsPermission``,
    /// in response to a button the person pressed. When access is allowed, the camera starts.
    case requestPermission

    /// Switch to another lens. Send it when the person picks a lens.
    ///
    /// - Parameter id: The ``Lens/id`` of a lens in the ready state's capabilities. An unknown
    ///   identifier, or the lens already selected, is ignored.
    case selectLens(Lens.ID)

    /// Take one photo with the selected lens, in the format the model chose. Send it from the
    /// shutter button, the volume buttons or the Camera Control. Ignored while the camera isn't
    /// running or a photo is already being taken.
    ///
    /// The ``DriveModel/mode`` applies: a timer mode starts the countdown and burst mode starts
    /// a burst. While a countdown or burst runs, it stops it instead.
    case capture

    /// Change a manual or pro control: see ``ManualControlIntent``. Ignored while manual
    /// controls are off, except ``ManualControlIntent/setEnabled(_:)``.
    case manual(ManualControlIntent)

    /// Turn clean view on or off. Clean view hides every control that isn't essential, leaving
    /// the viewfinder and the shutter; it never changes a setting.
    case setCleanView(Bool)

    /// Lock or unlock the controls (``CameraModel/areControlsLocked``), so that a touch by accident
    /// changes nothing while a video is recorded or photos are taken. It never changes a setting,
    /// and isn't stored.
    case setControlsLocked(Bool)

    /// Change the drive mode, start or cancel the self-timer, stop a burst, or report a hardware
    /// shutter button: see ``DriveIntent``.
    case drive(DriveIntent)

    /// Use an aid that works in full auto too: tap to focus and expose, the focus and exposure
    /// lock, exposure compensation, Close-Up, the fast shutter rule and the focus magnifier. See
    /// ``AutoControlIntent``.
    case auto(AutoControlIntent)

    /// Change the flash or the torch: see ``LightIntent``. Turning the torch on is ignored while
    /// the astro helper is on.
    case light(LightIntent)

    /// Turn the astro helper on or off, choose its frames, or stop a run: see ``AstroIntent``.
    case astro(AstroIntent)

    /// Turn Bracket on or off, choose its type, set up or stop a focus bracket: see
    /// ``BracketIntent``.
    case bracket(BracketIntent)

    /// Turn the comparison shot on or off, or close the compare view: see ``ComparisonIntent``.
    case comparison(ComparisonIntent)

    /// Change between Photo and Video, start or stop a recording, or use the person's video
    /// settings: see ``VideoIntent``.
    case video(VideoIntent)

    /// Use the person's photo size for each lens (``NopeSettings/photoSizes``, issue #57). Send
    /// it when the camera screen appears and whenever the choice changes. When the selected
    /// lens's size changes, the camera is reconfigured; a size a lens doesn't offer
    /// (``Lens/photoSizeChoices``) is ignored. While a photo or a series is being taken
    /// (``CameraModel/photoSizeChangeBlocker``), a change that would reconfigure the camera
    /// waits and is applied once the camera is free, so the photos already asked for are not
    /// lost.
    ///
    /// - Parameter sizes: The chosen size for each lens.
    case setPhotoSizes([Lens.ID: PhotoDimensions])

    /// Keep the camera's geometric distortion correction on for processed photos, or turn it off,
    /// on lenses that let apps turn it off (``NopeSettings/correctsDistortion``; decision 211,
    /// item A7). Send it when the camera screen appears and whenever the choice changes. When
    /// the selected lens's processed photo is affected, the camera is reconfigured; while a photo
    /// or a series is being taken (``CameraModel/photoSizeChangeBlocker``), the change waits and
    /// is applied once the camera is free, as a photo size does. A Bayer RAW photo is never
    /// affected.
    ///
    /// - Parameter isOn: Whether the correction stays on.
    case setDistortionCorrection(Bool)

    /// Ask the camera to hold the lens steady while each photo is taken, or not (Optical
    /// Stabilization; ``NopeSettings/stabilizesLens``). New in 1.3. Send it when the camera screen
    /// appears and whenever the choice changes; it applies from the next photo
    /// (``CaptureRequest/stabilizesLens``) and never restarts the camera. Offer it where a lens
    /// reports stabilization (``Lens/reportsStabilization``).
    ///
    /// - Parameter isOn: Whether photos ask for lens stabilization.
    case setLensStabilization(Bool)

    /// Let the camera reduce red eyes in a processed photo taken with the flash, or not. New in
    /// 1.3. The package asks every photo for no red-eye reduction until an app sends `true`; an
    /// app that offers the choice keeps the person's value itself and sends it when the camera
    /// screen appears and whenever it changes. It applies from the next photo
    /// (``CaptureRequest/reducesRedEye``) and never restarts the camera. A Bayer RAW photo is
    /// never changed by it.
    ///
    /// - Parameter isOn: Whether a processed flash photo lets the camera reduce red eyes.
    case setRedEyeReduction(Bool)

    /// Choose what a light press of the capture button offers (the Camera Control;
    /// ``CaptureControlItem``; ``NopeSettings/captureControlItems``). New in 1.3. Send it when the
    /// camera screen appears and whenever the choice changes. With no item, the default, nothing
    /// is added to the button, which stays the shutter only. It never restarts the camera; the
    /// pickers follow while ``CameraModel/observeCaptureControls()`` runs.
    ///
    /// - Parameter items: The items, in any order; each is used once.
    case setCaptureControlItems([CaptureControlItem])

    /// Take photos in a format the app added (``AddedPhotoFormat``), or, with `nil`, in the
    /// package's own formats again. New in 1.3.
    ///
    /// The choice applies on every lens that offers the format (``Lens/addedFormats``); on
    /// another lens the photo is in the package's format. When it changes what the selected
    /// lens's next photo is, the camera is reconfigured; while a photo or a series is being taken
    /// (``CameraModel/photoSizeChangeBlocker``), the change waits and is applied once the camera
    /// is free, as a photo size does. The package doesn't store the choice: an app that wants it
    /// kept sends it again after each launch, before ``start``.
    ///
    /// - Parameter choice: The format and its photo size, or `nil` for the package's formats.
    case setAddedFormat(AddedFormatChoice?)

    /// The app came back to the foreground (`true`) or went to the background (`false`). Send it
    /// whenever the scene phase changes to or from the background (issue #64).
    ///
    /// Leaving closes the Last Photo viewer, releases the previews in
    /// ``CameraModel/sessionPhotos`` and drops the records of the photos released, as
    /// ``clearReleasedPhotos`` does (docs/PRIVACY.md; issue #327), ends every shutter press that is down
    /// (``CameraModel/cancelShutterHolds()``), and cancels the self-timer, because the camera stops and can't take its photo. With
    /// the astro helper on, leaving pauses its frames instead (``AstroModel/isPaused``), or, during
    /// its start delay, starts the run paused; coming back with the camera running counts the
    /// start delay down again and continues the run.
    ///
    /// - Parameter isInForeground: Whether the app is in the foreground now.
    case setInForeground(Bool)

    /// Release every preview in ``CameraModel/sessionPhotos`` now, keeping the photos' records.
    /// Send it when the system says memory is low (`UIApplication.didReceiveMemoryWarningNotification`).
    /// Leaving the foreground releases them too, without this intent.
    case releasePhotoPreviews

    /// Drop the records of the photos the app no longer holds, those the Last Photo viewer shows
    /// as "Saved in Photos" (no preview and no files to share), so Last Photo is empty until the
    /// next photo (issue #327, decision 214). Send it from the viewer's Clear action and Last
    /// Photo's accessibility action. The photos of a press still being taken or saved keep their
    /// records, and so do photos whose preview or files the app still holds. Photos is not
    /// touched: the app has add-only access. Leaving the foreground does the same.
    case clearReleasedPhotos

    /// The failure's message closed, by Dismiss or any other way: a photo whose save failed is
    /// dropped (``CameraModel/dropNotSavedPhoto()``; design release-1.1.md, 3.4; decision 9).
    /// Send it when the message closes.
    case dismissFailure

    /// The Last Photo viewer opened (`true`) or closed (`false`): ``CameraModel/isViewerOpen``.
    /// Send it when the viewer is shown and when it is dismissed. While it is open, a hardware
    /// shutter press closes it and takes no photo (docs/design/BUILD-SPEC.md, 3.14, decision V1).
    /// The interface's Take Photo command (the Space key) does the same by sending
    /// `setViewerOpen(false)` instead of ``capture`` while the viewer is open; ``capture`` itself
    /// still takes a photo, as Siri, Shortcuts and the Apple Watch app do.
    ///
    /// - Parameter isOpen: Whether the viewer is open now.
    case setViewerOpen(Bool)

    /// Resumes a camera paused for being idle (``SessionStatus/pausedWhileIdle``; issue #179,
    /// docs/design/release-1.1.md, 37.3). Send it for any touch on the camera screen while it is
    /// paused, and from the paused message's button, however it is activated (a tap, VoiceOver,
    /// Voice Control's "Resume", a keyboard). It does nothing else: no control is pressed and no
    /// photo is taken. Ignored while the camera isn't paused for being idle.
    ///
    /// While the camera couldn't start or stopped with an error (``SessionStatus/failed(_:)``;
    /// issue #402), it tries to start the camera again.
    case resumeCamera

    /// Whether VoiceOver or Switch Control is running (``CameraModel/isAssistiveTechnologyRunning``).
    /// While one is, the camera never pauses for being idle, and turning one on while it is
    /// paused resumes it (plan 1.1.0, decision 73). Send it when the camera screen appears and
    /// whenever either changes. Not for Voice Control: iOS gives apps no way to ask whether it
    /// runs, and the paused message's Voice Control name resumes the camera (decision 73, as
    /// changed by the owner on 2026-12-05).
    ///
    /// - Parameter isRunning: Whether either is running now.
    case setAssistiveTechnologyRunning(Bool)

    /// What Keep Screen On asks of the idle pause (``KeepScreenOnIdleHold``, issue #260;
    /// `docs/design/release-1.2.md`, section 11): while it holds the camera live, the camera never
    /// pauses for being idle; when it releases it, as the screen dims at the Dim After time, the
    /// camera pauses at once, unless something else keeps it running (``IdlePause/Blockers``).
    /// Send ``SeriesScreenKeeper/idleHold`` as the camera screen appears and whenever it changes.
    ///
    /// - Parameter hold: The hold now.
    case setKeepScreenOnHold(KeepScreenOnIdleHold)

    /// Whether the Light Meter page is open (issue #184), during which the camera never pauses
    /// for being idle (docs/design/release-1.1.md, 37.3). Send it as the page appears and
    /// disappears.
    ///
    /// - Parameter isOpen: Whether the page is open now.
    case setLightMeterOpen(Bool)

    /// Say which display the camera screen is shown on, on a device with two displays (the
    /// iPhone Duo), so the front camera is the one beside it (``Lens/Display``,
    /// ``CameraSwitch``). Send it as the camera screen appears and whenever the screen moves to
    /// the other display; `nil` when it isn't known or the device has one display. While a front
    /// lens beside the other display is in use, the front lens beside this one replaces it, when
    /// the lens can be changed (``CameraModel/canChangeLens``).
    ///
    /// - Parameter display: The display, or `nil`.
    case setDisplay(Lens.Display?)
}

extension CameraIntent {
    /// Whether the intent is something the person did, by any means (a touch, VoiceOver, Voice
    /// Control, a keyboard, Siri, a shortcut, the Apple Watch), which Keep Screen On counts as
    /// activity (``CameraModel/activityCount``). The camera's own lifecycle (starting, the
    /// permission, the foreground, the photo sizes, Distortion Correction, the capture button's items, the format the app added,
    /// releasing previews)
    /// isn't.
    public var isActivity: Bool {
        switch self {
        case .video(.setOffer), .video(.setSettings), .video(.findMicrophones):
            false
        case .start, .requestPermission, .setPhotoSizes, .setDistortionCorrection, .setLensStabilization,
            .setRedEyeReduction,
            .setCaptureControlItems, .setAddedFormat,
            .setInForeground,
            .releasePhotoPreviews,
            .setAssistiveTechnologyRunning, .setKeepScreenOnHold, .setLightMeterOpen, .setDisplay:
            false
        case .selectLens, .capture, .manual, .setCleanView, .setControlsLocked, .drive, .auto, .light, .astro, .bracket, .comparison, .video,
            .setViewerOpen, .dismissFailure, .resumeCamera, .clearReleasedPhotos:
            true
        }
    }
}
