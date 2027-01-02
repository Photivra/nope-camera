import Foundation

/// A request from outside the camera screen: Siri, the Shortcuts app, or another system entry
/// point that runs one of the app's App Intents (issue #62).
///
/// Stability: stable since 1.2.
///
/// The app's intents hold no rules of their own (AGENTS.md, "Siri and Shortcuts"): an intent
/// turns its parameters into a request, hands it to a ``ShortcutInbox`` and reports the
/// ``ShortcutOutcome``. ``CameraModel/serveShortcuts(from:settings:presets:)`` performs it with the same intents
/// as the on-screen controls.
public enum ShortcutRequest: Equatable, Sendable {
    /// Take one photo or a burst, after an optional delay, with an optional lens.
    case takePhoto(PhotoShortcut)

    /// Take one exposure bracket, after an optional delay, with an optional lens, without
    /// changing the bracket chosen on the drive strip.
    case takeBracket(BracketShortcut)

    /// Switch to this lens, as the lens buttons do.
    case selectLens(ShortcutLens)

    /// Turn the light (the torch) on or off, as the Light switch in the quick-controls tray does.
    case setLight(isOn: Bool)

    /// Start an interval series, as Start in the Interval sheet does.
    case startInterval(IntervalShortcut)

    /// Stop the running interval series, as its Stop button does.
    case stopInterval

    /// Limit autofocus to near or far subjects, or lift the limit, as Close-Up and Far Focus in
    /// the quick-controls tray do.
    case setFocusRange(FocusRangeChoice)

    /// Choose the photo size of a lens that offers more than one, as Settings > Photo Size does.
    case setPhotoSize(PhotoSizeShortcut)

    /// Measure the white balance from a gray card in the middle of the picture and set it, as
    /// Measure and then Set in the White Balance dial do (issue #418). The request shows no box:
    /// the person holds the card before running it.
    case measureWhiteBalance

    /// Apply a settings preset (issue #72), as tapping it in the Presets list does.
    case applyPreset(PresetChoice)

    /// Start a recording, after an optional delay in seconds, as the record button does (issue
    /// #22). It never changes the mode. Create the value with ``PhotoShortcut``'s limits
    /// (``PhotoShortcut/delaySeconds``).
    case startRecording(delaySeconds: Int)

    /// Stop the recording, as the record button does.
    case stopRecording

    /// Change between Photo and Video, as the camera's button does.
    case setCameraMode(CameraMode)

    /// Tell the camera that Sound was set from outside the app, so it doesn't raise the
    /// microphone alert. The caller stores the setting (``NopeSettings/setRecordsSound(_:)``).
    case setSound(isOn: Bool)

    /// What the request ends with when no camera screen is open to take it, or `nil` when it
    /// waits for one (``ShortcutInbox/startTimeoutSeconds``).
    ///
    /// Turning the light off and stopping a series don't need the camera: without a camera
    /// screen, the camera isn't running, so the light is already off and no series runs
    /// (AGENTS.md, "Battery": the light turns off and the session stops when the camera screen
    /// isn't in use). Stopping a recording and setting Sound are the same. Their intents therefore run without opening the app.
    public var outcomeWithoutCameraScreen: ShortcutOutcome? {
        switch self {
        case .setLight(isOn: false): .lightOff
        case .stopInterval: .noIntervalRunning
        case .stopRecording: .noRecording
        case .setSound(let isOn): .soundSet(isOn: isOn)
        case .takePhoto, .takeBracket, .selectLens, .setLight(isOn: true), .startInterval, .setFocusRange,
            .setPhotoSize, .measureWhiteBalance, .applyPreset, .startRecording, .setCameraMode:
            nil
        }
    }

    /// Whether the request doesn't wait for the camera or a photo: turning the light off, stopping
    /// a series or a recording, and setting Sound. A ``ShortcutInbox`` hands it to the camera screen
    /// even while another request is being performed, so stopping never waits behind a
    /// countdown or a slow camera start.
    public var isInstant: Bool {
        outcomeWithoutCameraScreen != nil
    }
}

/// The parameters of a "Take Photo" request: the delay before the shot, the lens and how many
/// photos.
///
/// Stability: stable since 1.2.
///
/// Every value is checked here, so an intent can pass what the person typed in Shortcuts as it
/// is.
public struct PhotoShortcut: Equatable, Sendable {
    /// The longest delay a request may ask for, in seconds. A product choice for issue #62, not
    /// a platform limit. Longer requests are shortened to it. A delay over
    /// ``longestDelayAnsweredAfterPhoto`` is answered when the timer starts, because Siri and
    /// Shortcuts don't wait that long (issue #126).
    public static let maximumDelaySeconds = 60

    /// The longest delay, in seconds, after which the answer still waits for the photo; a longer
    /// one is answered when the timer starts (``ShortcutOutcome/timerStarted(seconds:)``; owner
    /// decision, 2026-11-21, issue #126).
    ///
    /// iOS gives an App Intent that runs in the background about 30 seconds
    /// ([Apple: LongRunningIntent](https://developer.apple.com/documentation/appintents/longrunningintent)).
    /// Measured on the iOS 27.2 Simulator: Take Photo with a 40-second delay, run by the system's
    /// App Intents runner, ended with a timeout after 31 seconds (`TakePhotoIntentUITests`).
    /// Ten seconds, the self-timer's longest, leaves the rest for the question, the camera's
    /// start, a long exposure in low light and the save.
    public static let longestDelayAnsweredAfterPhoto = 10

    /// Whether a request with this delay is answered when its timer starts rather than after
    /// its photos: a delay over ``longestDelayAnsweredAfterPhoto``.
    ///
    /// - Parameter delaySeconds: The delay in seconds.
    /// - Returns: `true` when the answer comes as the timer starts.
    public static func answersWhenTimerStarts(delaySeconds: Int) -> Bool {
        delaySeconds > longestDelayAnsweredAfterPhoto
    }

    /// The delay before the photo, in seconds, from 0 (none) to ``maximumDelaySeconds``. A delay
    /// runs the self-timer, with its countdown on screen and announced.
    public let delaySeconds: Int

    /// The lens to use, or `nil` for the lens already selected.
    public let lens: ShortcutLens?

    /// How many photos, at least 1. One takes a single photo; more takes a burst of exactly that
    /// many frames with the burst's own loop, each frame its own photo. The camera model takes at
    /// most the app's ``DriveOptions/maximumBurstFrames`` (``limited(by:)``).
    public let count: Int

    /// Whether an exposure bracket that is on in the manual controls applies to a single photo,
    /// as it does to the shutter: `true` for the Apple Watch's shutter, which takes what the
    /// phone's drive strip says (docs/design/BRACKETING.md, section 6); `false` for Siri and
    /// Shortcuts, whose Take Photo always takes one photo, so the question and the answer
    /// match what was taken (third review of 1.0.0, question 7). Take Bracket is the action
    /// for a bracket.
    public let appliesBracketInApp: Bool

    /// Whether the request waits for its photos' real result, without the whole-wait ceiling
    /// of a Siri or Shortcuts request (``CameraModel/shortcutTotalWaitSeconds``): `true` for the
    /// Apple Watch's shutter, which no system timeout ends, so the watch shows what happened
    /// rather than "Can't confirm" for a photo that is still being taken (owner decision on the
    /// 1.1.0 review); `false` for Siri and Shortcuts, which iOS ends after about 30 seconds. The
    /// wait for each photo keeps its own limit (``CameraModel/shortcutPhotoWaitSeconds(photos:exposureSeconds:)``),
    /// so a photo that never finishes still gets an answer.
    public let waitsForTheResult: Bool

    /// Creates a request.
    ///
    /// - Parameters:
    ///   - delaySeconds: The delay in seconds. Values below 0 become 0, and values above
    ///     ``maximumDelaySeconds`` become ``maximumDelaySeconds``.
    ///   - lens: The lens, or `nil` for the lens already selected.
    ///   - count: How many photos. Values below 1 become 1; ``limited(by:)`` applies the app's
    ///     most frames of a burst.
    ///   - appliesBracketInApp: Whether an exposure bracket on in the manual controls applies
    ///     to a single photo (the Apple Watch), or not (Siri and Shortcuts, the default).
    ///   - waitsForTheResult: Whether the request waits without the whole-wait ceiling (the
    ///     Apple Watch), or not (Siri and Shortcuts, the default).
    public init(
        delaySeconds: Int = 0, lens: ShortcutLens? = nil, count: Int = 1, appliesBracketInApp: Bool = false,
        waitsForTheResult: Bool = false
    ) {
        self.delaySeconds = min(max(delaySeconds, 0), Self.maximumDelaySeconds)
        self.lens = lens
        self.count = max(count, 1)
        self.appliesBracketInApp = appliesBracketInApp
        self.waitsForTheResult = waitsForTheResult
    }

    /// Creates a request from a preset delay and an optional custom one, as the "Take Photo"
    /// intent offers them: a custom delay, when given, replaces the preset.
    ///
    /// - Parameters:
    ///   - timer: The preset delay, or `nil` for none.
    ///   - customDelaySeconds: A custom delay in seconds, or `nil` to use the preset.
    ///   - lens: The lens, or `nil` for the lens already selected.
    ///   - count: How many photos, or `nil` for one.
    public init(timer: SelfTimerDelay?, customDelaySeconds: Int?, lens: ShortcutLens? = nil, count: Int? = nil) {
        self.init(delaySeconds: customDelaySeconds ?? timer?.seconds ?? 0, lens: lens, count: count ?? 1)
    }

    /// This request with its count within the app's limit: a count above
    /// ``DriveOptions/maximumBurstFrames`` becomes that limit. The camera model applies it to
    /// every request it serves; an intent applies it before its question, so the question names
    /// what will be taken.
    ///
    /// - Parameter options: The app's options.
    /// - Returns: The request, otherwise unchanged.
    public func limited(by options: DriveOptions) -> PhotoShortcut {
        PhotoShortcut(
            delaySeconds: delaySeconds, lens: lens, count: min(count, options.maximumBurstFrames),
            appliesBracketInApp: appliesBracketInApp, waitsForTheResult: waitsForTheResult)
    }
}

/// A lens a Siri or Shortcuts request asks for, as the Shortcuts app lists them: the rear lenses
/// by kind, the default front lens, and the front ultra wide lens of a device with two front
/// cameras (docs/plans/notes-1.1/FL.md).
///
/// Stability: stable since 1.2.
public enum ShortcutLens: Equatable, Sendable, CaseIterable {
    /// The rear ultra wide camera.
    case ultraWide
    /// The rear wide (main) camera.
    case wide
    /// A rear telephoto camera.
    case telephoto
    /// The default front lens (``Lens/defaultFront(in:display:)``): the front camera, or on a device with
    /// two front cameras the one named 1×. Shortcuts made before the front ultra wide choice
    /// existed keep this meaning.
    case front
    /// The front ultra wide lens (``Lens/frontUltraWide(in:)``), such as the iPad Air (5th
    /// generation)'s 'Front Ultra Wide Camera'. A device without one says it has no such lens.
    case frontUltraWide

    /// The lens kind in `NopeCore`.
    public var kind: Lens.Kind {
        switch self {
        case .ultraWide: .ultraWide
        case .wide: .wide
        case .telephoto: .telephoto
        case .front, .frontUltraWide: .front
        }
    }

    /// The device's lens this request means: the first rear lens of the kind, the default front
    /// lens (on a device with two displays, the one beside the display the camera is shown on),
    /// or the front ultra wide lens.
    ///
    /// - Parameters:
    ///   - lenses: The device's lenses, in display order.
    ///   - display: The display the camera is shown on, or `nil` when it isn't known or the
    ///     device has one display.
    /// - Returns: The lens, or `nil` when the device has none.
    public func lens(in lenses: [Lens], display: Lens.Display? = nil) -> Lens? {
        switch self {
        case .ultraWide, .wide, .telephoto: lenses.first { $0.kind == kind }
        case .front: Lens.defaultFront(in: lenses, display: display)
        case .frontUltraWide: Lens.frontUltraWide(in: lenses)
        }
    }
}

/// The range of a focus bracket asked for from Siri or Shortcuts.
///
/// Stability: stable since 1.2.
public enum FocusBracketRange: String, CaseIterable, Equatable, Sendable {
    /// The range set in the app (``BracketModel/focus``).
    case asSet

    /// The whole range, 0 to 1.
    case wholeRange
}

/// The parameters of a "Take Bracket" request: the frames, the step between them, their order,
/// the delay and the lens.
///
/// Stability: stable since 1.2.
///
/// The bracket is taken once, through the same bracket path as the shutter's, whether or not
/// manual controls are on; the person's own bracket setting doesn't change. ``offered(by:)``
/// moves the values to the nearest the app offers (``DriveOptions/exposureBracketFrameCounts``,
/// ``DriveOptions/exposureBracketSteps`` and ``DriveOptions/focusBracketFrameCounts``); the
/// camera model applies it to every request it serves. Whether the lens can take it is checked
/// when it is taken.
public struct BracketShortcut: Equatable, Sendable {
    /// The frames, the step and the order, each one the app offers once ``offered(by:)`` has
    /// been applied.
    public let bracket: BracketSettings

    /// The delay before the bracket, in seconds, from 0 to ``PhotoShortcut/maximumDelaySeconds``.
    public let delaySeconds: Int

    /// The lens to use, or `nil` for the lens already selected.
    public let lens: ShortcutLens?

    /// The kind of bracket: ``BracketType/exposure`` by default. A focus bracket uses
    /// ``focusFrameCount`` and ``focusRange``; the step and order are an exposure bracket's.
    public let type: BracketType

    /// A focus bracket's frames, one of the app's ``DriveOptions/focusBracketFrameCounts`` once
    /// ``offered(by:)`` has been applied.
    public let focusFrameCount: Int

    /// A focus bracket's range: as set in the app, or the whole range.
    public let focusRange: FocusBracketRange

    /// Creates a request.
    ///
    /// - Parameters:
    ///   - type: The kind of bracket; ``BracketType/exposure`` by default.
    ///   - focusFrameCount: A focus bracket's frames; 10 by default.
    ///   - focusRange: A focus bracket's range; as set in the app by default.
    ///   - frameCount: The number of frames of an exposure bracket.
    ///   - step: The exposure difference between neighboring frames in EV (stops).
    ///   - order: The order of the frames; ``BracketOrder/darkestFirst`` by default.
    ///   - delaySeconds: The delay in seconds, kept within 0 to ``PhotoShortcut/maximumDelaySeconds``.
    ///   - lens: The lens, or `nil` for the lens already selected.
    public init(
        type: BracketType = .exposure, focusFrameCount: Int = FocusBracketSettings.defaultFrameCount,
        focusRange: FocusBracketRange = .asSet, frameCount: Int, step: Double, order: BracketOrder = .darkestFirst,
        delaySeconds: Int = 0, lens: ShortcutLens? = nil
    ) {
        self.type = type
        self.focusFrameCount = focusFrameCount
        self.focusRange = focusRange
        bracket = BracketSettings(frameCount: frameCount, step: step, order: order)
        self.delaySeconds = PhotoShortcut(delaySeconds: delaySeconds).delaySeconds
        self.lens = lens
    }

    /// This request with each value moved to the nearest the app offers: the exposure bracket's
    /// frames and step, and the focus bracket's frames. The camera model applies it to every
    /// request it serves; an intent applies it before its question, so the question names what
    /// will be taken.
    ///
    /// - Parameter options: The app's options.
    /// - Returns: The request, otherwise unchanged.
    public func offered(by options: DriveOptions) -> BracketShortcut {
        BracketShortcut(
            type: type,
            focusFrameCount: FocusBracketSettings.offeredFrameCount(
                nearestTo: focusFrameCount, in: options.focusBracketFrameCounts),
            focusRange: focusRange,
            frameCount: Self.nearest(bracket.frameCount, in: options.exposureBracketFrameCounts),
            step: Self.nearest(bracket.step, in: options.exposureBracketSteps), order: bracket.order,
            delaySeconds: delaySeconds, lens: lens)
    }

    /// The value in a list closest to a value: the first of two equally close ones.
    ///
    /// - Parameters:
    ///   - value: The value.
    ///   - values: The values offered; not empty.
    /// - Returns: The closest.
    static func nearest<Value: Numeric & Comparable>(_ value: Value, in values: [Value]) -> Value {
        values.dropFirst().reduce(values[0]) { best, next in
            distance(next, value) < distance(best, value) ? next : best
        }
    }

    /// The distance between two values.
    private static func distance<Value: Numeric & Comparable>(_ first: Value, _ second: Value) -> Value {
        first > second ? first - second : second - first
    }
}

/// The autofocus range a "Set Focus Range" request asks for. The camera has one range
/// restriction (`AVCaptureDevice.autoFocusRangeRestriction`), so Close-Up and Far Focus exclude
/// each other.
///
/// Stability: stable since 1.2.
public enum FocusRangeChoice: Equatable, Sendable {
    /// No limit: autofocus searches the whole range, the default.
    case unlimited

    /// Close-Up: autofocus limited to near subjects (``AutoControlIntent/setNearFocusLimit(_:)``).
    case closeUp

    /// Far Focus: autofocus limited to far subjects (``AutoControlIntent/setFarFocusLimit(_:)``).
    case far
}

/// The parameters of a "Set Photo Size" request: the lens and the size.
///
/// Stability: stable since 1.2.
public struct PhotoSizeShortcut: Equatable, Sendable {
    /// The size, of those the lens offers (``Lens/photoSizeChoices``).
    public enum Size: Equatable, Sendable {
        /// The lens's default, smallest size (``Lens/defaultPhotoSize``).
        case standard

        /// The largest size the lens offers.
        case largest
    }

    /// The lens, or `nil` for the lens in use.
    public let lens: ShortcutLens?

    /// The size.
    public let size: Size

    /// Creates a request.
    ///
    /// - Parameters:
    ///   - lens: The lens, or `nil` for the lens in use.
    ///   - size: The size.
    public init(lens: ShortcutLens? = nil, size: Size) {
        self.lens = lens
        self.size = size
    }

    /// The photo size this request chooses on a lens.
    ///
    /// - Parameter lens: The lens.
    /// - Returns: The size, or `nil` when the lens offers no choice of size.
    public func dimensions(on lens: Lens) -> PhotoDimensions? {
        let choices = lens.photoSizeChoices
        switch size {
        case .standard: return choices.first
        case .largest: return choices.last
        }
    }
}

/// The parameters of a "Start Interval Shooting" request: the time between photos, and how many
/// photos or for how long, each `nil` to keep the value chosen in Interval Settings
/// (``ManualControlsModel/interval``).
///
/// Stability: stable since 1.2.
///
/// Values are moved into the ranges ``IntervalSettings`` allows. A time makes the series stop
/// after that time, and a count without a time makes it stop after that number of photos; when
/// a request has both, the time decides and the count is kept as the chosen number.
public struct IntervalShortcut: Equatable, Sendable {
    /// The time from one photo to the next in seconds, or `nil` to keep the chosen one.
    public let intervalSeconds: Double?

    /// How many photos the series takes, or `nil` to keep the chosen number.
    public let count: Int?

    /// How long the series runs in seconds, or `nil` to keep the chosen end.
    public let durationSeconds: Double?

    /// Creates a request.
    ///
    /// - Parameters:
    ///   - intervalSeconds: The time between photos in seconds, or `nil` to keep the chosen one.
    ///   - count: The number of photos, or `nil` to keep the chosen number.
    ///   - durationSeconds: How long the series runs in seconds, or `nil` to keep the chosen end.
    public init(intervalSeconds: Double? = nil, count: Int? = nil, durationSeconds: Double? = nil) {
        self.intervalSeconds = intervalSeconds
        self.count = count
        self.durationSeconds = durationSeconds
    }

    /// The series to run: this request's values over the chosen ones. The series' options (its
    /// start delay, the battery and storage tests, retaking, the estimate; issue #213) are the
    /// chosen ones: a request has no parameter for them, and never changes them.
    ///
    /// - Parameter chosen: The series chosen in Interval Settings.
    /// - Returns: The settings, each value inside its allowed range.
    public func settings(over chosen: IntervalSettings) -> IntervalSettings {
        let stopAfter: IntervalSettings.StopAfter =
            if durationSeconds != nil { .time } else if count != nil { .numberOfPhotos } else { chosen.stopAfter }
        return chosen.with(interval: intervalSeconds ?? chosen.interval).with(count: count ?? chosen.count)
            .with(stopAfter: stopAfter).with(duration: durationSeconds ?? chosen.duration)
    }
}

/// How a ``ShortcutRequest`` ended, for Siri or Shortcuts to say.
///
/// Stability: stable since 1.2.
///
/// It reports only whether photos were saved and signed, never image data or metadata
/// (issue #62, "Privacy"). Each case says what an intent should say.
public enum ShortcutOutcome: Equatable, Sendable {
    /// One photo was saved. Say "Photo saved and signed." or, when `isSigned` is false, "Photo
    /// saved. It isn't signed."
    case saved(isSigned: Bool)

    /// Several photos were saved, each its own photo: a burst, or an exposure bracket (asked
    /// for, or on in the manual controls). `count` is how many were saved. Say "Photos saved
    /// and signed." or "Photos saved. Not all of them are signed."
    case savedSeveral(count: Int, allSigned: Bool)

    /// The photo was taken but not saved, or couldn't be taken. Say that it wasn't saved, and
    /// that the app shows why.
    case notSaved(CaptureError)

    /// The countdown was cancelled on the device, so no photo was taken. Say so.
    case cancelled

    /// The self-timer reached zero, but the photo couldn't be taken then: a photo was still
    /// being taken or saved, or the compare view was open (issue #149). No photo was taken. Say
    /// that the timer finished and no photo was taken; not that it was canceled.
    case timerFinishedWithoutPhoto

    /// The request stopped waiting for its photos at its limit
    /// (``CameraModel/shortcutPhotoWaitSeconds(photos:exposureSeconds:)``), before they were
    /// taken and saved (issue #149). Nothing was canceled: the photos may still be saved, and the
    /// camera screen shows them as usual. Say that the photo couldn't be confirmed in time, and
    /// that the app shows whether it was saved; claim nothing about the photo. No photo counts as
    /// saved.
    case photoNotConfirmed

    /// The self-timer started, with a delay over ``PhotoShortcut/longestDelayAnsweredAfterPhoto``,
    /// so the request is answered now and the photos are taken when it ends, as with the
    /// camera's own self-timer; the app shows their result (issue #126). `seconds` is the delay.
    /// Say that the timer started and for how long; claim nothing about the photo.
    case timerStarted(seconds: Int)

    /// A photo, countdown, burst, interval series or astro run was already in progress. Say so;
    /// nothing changed.
    case busy

    /// The camera screen was still performing an earlier request from Siri, Shortcuts or the
    /// watch when this one had waited ``ShortcutInbox/startTimeoutSeconds``. Say so; nothing
    /// changed.
    case busyWithEarlierRequest

    /// A lens change was asked for while the lens can't be changed
    /// (``CameraModel/canChangeLens``): a photo, countdown, burst, interval series or astro run
    /// is in progress, or the compare view is open. Say the app is busy and the lens didn't
    /// change.
    case lensBusy

    /// The device has no lens of the kind asked for. Say so; nothing was taken or changed.
    case lensUnavailable

    /// The camera now uses this lens. Say which.
    case lensSelected(ShortcutLens)

    /// The light is on. Say so.
    case lightOn

    /// The light is off. Say so.
    case lightOff

    /// The lens in use has no light. Say so; nothing changed.
    case noLight

    /// The light was asked for, but the system didn't allow it (for example while the device is
    /// hot) or the astro helper keeps it off. Say the light isn't available right now.
    case lightUnavailable

    /// An interval series started. Say so; the camera screen shows its progress.
    case intervalStarted

    /// The astro helper is on, so no interval series was started. Say so, and that turning Astro
    /// off allows one.
    case intervalBlockedByAstro

    /// The series would stop after a time no longer than its interval, so no interval series was
    /// started (``IntervalBlocker/intervalNotShorterThanTime``). Say so, and that the interval
    /// must be shorter than the time.
    case intervalNotShorterThanTime

    /// The interval series was stopped. Say so; every photo already taken is saved.
    case intervalStopped

    /// No interval series was running, so nothing was stopped. Say so.
    case noIntervalRunning

    /// Autofocus now has this range. Say which.
    case focusRangeSet(FocusRangeChoice)

    /// The lens can't limit its autofocus range. Say so; nothing changed.
    case focusRangeUnavailable

    /// The white balance was measured from the middle of the picture and set (issue #418). Say
    /// so, and when `isAtCameraLimit` that the camera can't fully correct this light and set the
    /// closest value.
    case whiteBalanceMeasured(isAtCameraLimit: Bool)

    /// The measurement gave no usable value, or the camera refused it. Say so; nothing changed.
    case whiteBalanceNotMeasured

    /// No measurement is offered now (``CameraModel/canMeasureWhiteBalance``): Manual Controls
    /// are off, the lens can't set its white balance, or a recording holds the white balance it
    /// started with. Say so; nothing changed.
    case whiteBalanceMeasurementUnavailable

    /// The lens's photo size is now the one asked for, from the next photo. Say so.
    case photoSizeSet

    /// The lens offers only one photo size (a lens with Bayer RAW always takes its full-size
    /// RAW). Say so; nothing changed.
    case noPhotoSizeChoice

    /// The lens in use can't take the bracket asked for: it has no manual exposure, or takes
    /// fewer frames in one bracket. Say so; nothing was taken.
    case bracketUnavailable

    /// The lens in use can't take a focus bracket: its focus can't be set. Say so; nothing was
    /// taken.
    case focusBracketUnavailable

    /// A focus bracket stopped before its last frame (stopped, storage, battery or the camera).
    /// Say how many photos were saved, of how many.
    case focusBracketStopped(saved: Int, total: Int)

    /// The astro helper is on, so no focus bracket was taken. Say so, and that turning Astro off
    /// allows one. While the helper is on the app treats a focus bracket as off, and the shutter
    /// belongs to the astro run.
    case focusBracketBlockedByAstro

    /// A bracket, burst or focus bracket saved some of its photos and then failed. `saved` is
    /// how many were saved, `total` how many were planned. Say how many of how many were saved,
    /// and that the app shows why the others weren't.
    case savedSome(saved: Int, total: Int)

    /// The camera can't take a photo now. Say why, from the reason.
    case cameraUnavailable(CameraUnavailability)

    /// A settings preset was applied. Say which (Factory Defaults or the preset's name), whether
    /// everything applied as saved or the Presets list shows what didn't, and that it can be
    /// undone in the Presets list.
    case presetApplied(PresetApplyResult)

    /// The preset asked for no longer exists or can't be read. Say so; nothing changed.
    case presetUnavailable

    /// A recording started. Say so.
    case recordingStarted

    /// The self-timer started, with a delay over ``PhotoShortcut/longestDelayAnsweredAfterPhoto``,
    /// so the request is answered now and the recording starts when it ends. Say that the timer
    /// started; claim nothing about the recording.
    case recordingTimerStarted(seconds: Int)

    /// The recording didn't start. Say why for full storage and a drive that isn't connected, and
    /// otherwise that the app shows why.
    case recordingNotStarted(RecordingError)

    /// The countdown before a recording was cancelled, on the device or by Stop Recording. Say
    /// that nothing was recorded.
    case recordingCancelled

    /// A recording was asked for while one runs. Say so; it goes on.
    case alreadyRecording

    /// Nothing was recording, so nothing was stopped. Say so.
    case noRecording

    /// The recording stopped and was saved. Say whether it is signed when signing was on.
    /// `lacksMicrophone` is `true` when it has no sound only because the app may not use the
    /// microphone: say so, and to open the app to allow it. `missesFrames` is `true` when frames were found
    /// missing from it: say so. When `false`, say nothing about frames.
    case videoSaved(RecordingSignature, lacksMicrophone: Bool, missesFrames: Bool = false)

    /// The recording stopped and wasn't saved. Say so, and that the app shows why.
    case videoNotSaved(RecordingError)

    /// The recording is still being finished and saved. Say so; claim nothing about the save.
    case videoStillSaving

    /// This device can't record video. Say so.
    case videoUnavailable

    /// The camera is in Photo, so no recording started. Say so, and to switch to Video first.
    case cameraIsInPhoto

    /// The camera is in Video, so no photo was taken. Say so, and to switch to Photo first.
    case cameraIsInVideo

    /// The person set the camera to Photo Only (string VT92). Say so, and where to change it.
    case cameraIsPhotoOnly

    /// The person set the camera to Video Only (string VT91). Say so, and where to change it.
    case cameraIsVideoOnly

    /// The camera is in this mode now. Say which.
    case cameraModeSet(CameraMode)

    /// A recording runs, so the mode didn't change. Say to stop recording first.
    case cameraModeLockedByRecording

    /// Sound is on or off for the next recording. Say which.
    case soundSet(isOn: Bool)
}

/// Why the camera couldn't take a photo for a ``ShortcutRequest``.
///
/// Stability: stable since 1.2.
public enum CameraUnavailability: Equatable, Sendable {
    /// The person hasn't been asked for camera access yet. Say to open the app to allow it.
    case needsPermission

    /// Camera access is declined or restricted. Say it can be turned on in the Settings app.
    case permissionDenied

    /// The device has no camera the app can use. Say so.
    case noCamera

    /// The camera didn't start or isn't running: it is starting too slowly, in use by another
    /// app, paused for heat, failed, or the camera screen isn't open. Say the camera isn't
    /// available right now.
    case notRunning
}
