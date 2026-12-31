import Foundation
import Observation

/// What an interface asks of the camera in Video. Sent as ``CameraIntent/video(_:)``.
///
/// Stability: stable since 1.3.
public enum VideoIntent: Equatable, Sendable {
    /// Change between Photo and Video. Ignored while ``CameraModel/cameraModeChangeBlocker`` says
    /// why it can't change, and for a mode the offer leaves out.
    case setMode(CameraMode)

    /// Use the person's choice of modes (``NopeSettings/cameraModeOffer``). Send it when the
    /// camera screen appears and whenever it changes. A camera in a mode that is no longer offered
    /// changes to the other one, once a recording or series in progress has ended.
    case setOffer(CameraModeOffer)

    /// Use the person's video settings (``NopeSettings/video``). Send it when the camera screen
    /// appears and whenever they change. A change that needs another camera configuration is
    /// applied at once, or when the recording in progress has ended.
    case setSettings(VideoSettings)

    /// Use the person's Record Run counter (``NopeSettings/recordRun``). Send it when the camera screen
    /// appears and whenever it changes, also when the person resets it. During a recording it applies to
    /// the next one.
    case setRecordRun(RecordRun)

    /// Set the self-timer of the record button (``VideoModel/startDelay``), or `nil` for none. Ignored
    /// while a countdown or a recording is in progress.
    case setStartDelay(SelfTimerDelay?)

    /// Start recording. Ignored unless ``CameraModel/canStartRecording``.
    case startRecording

    /// Stop recording, also a paused one. Ignored while nothing records.
    case stopRecording

    /// Pause the recording: nothing is written until ``resumeRecording``, which goes on in the same
    /// file. Ignored unless ``CameraModel/offersRecordingPause``, and while it is paused. A recording
    /// paused for longer than ``TimingOptions/recordingPauseLimit`` ends by itself and is saved.
    case pauseRecording

    /// Go on with a paused recording. Ignored unless one is paused.
    case resumeRecording

    /// Take one photo during the recording, which goes on. Ignored unless
    /// ``CameraModel/canTakePhotoWhileRecording``.
    case takePhoto

    /// Look for external drives, for ``VideoModel/drives``. The first time it shows the system's
    /// question about access, so send it only for the person's own tap in Settings.
    case findDrives

    /// Read ``VideoModel/reservedStorage`` again. Send it when a page that shows it opens, and when the
    /// person comes back from the system's settings.
    case readReservedStorage

    /// Open the system's settings for ``VideoModel/reservedStorage``, which leaves the app. Send it
    /// only for the person's own tap.
    case openReservedStorageSettings

    /// Remove the level meter's clip mark (``SoundMeter/isClipped``).
    case clearClipping

    /// Look for every microphone, Bluetooth ones included, for ``SoundModel/status``. Send it when
    /// the list of microphones opens. Ignored while recording and while the camera runs without
    /// sound.
    case findMicrophones

    /// Mark the recording just saved to a drive as a good take, by adding the app's
    /// ``ClipNamePattern/goodTakeSuffix`` to its file's name. Ignored unless ``VideoModel/goodTake`` can be
    /// marked (``GoodTakeMark/canMark``), which then says what became of it.
    case markGoodTake

    /// The result's message closed: ``VideoModel/state`` returns to ``RecordingState/idle``.
    case dismissResult

    /// The person's answer about a recording that holds what its plan leaves out
    /// (``VideoModel/heldDetails``): keep it, or delete it. Ignored while nothing is held.
    case answerHeldRecording(keep: Bool)
}

/// Why the camera can't change between Photo and Video now.
///
/// Stability: stable since 1.3.
public enum CameraModeChangeBlocker: Equatable, Sendable {
    /// A recording is in progress.
    case recording
    /// A photo is being taken or saved.
    case takingPhoto
    /// A countdown or a series is in progress.
    case runningSeries
    /// The compare view is open.
    case comparing
}

/// Video's state: the mode, what the lenses can record, the person's settings and the recording.
///
/// Stability: stable since 1.3.
///
/// ``CameraModel/video`` owns one. An interface reads it and sends ``VideoIntent`` values; only
/// the camera model changes it.
@MainActor
@Observable
public final class VideoModel {
    /// Whether the camera is in Photo or Video.
    public internal(set) var mode: CameraMode = .photo

    /// The modes the camera offers.
    public internal(set) var offer: CameraModeOffer = .photoAndVideo

    /// What each lens can record. ``VideoCapabilities/none`` until the camera has been read, and
    /// on a camera that can't record.
    public internal(set) var capabilities: VideoCapabilities = .none

    /// The person's settings, as the interface last sent them.
    public internal(set) var settings: VideoSettings = .neutral

    /// The self-timer of the record button: a press counts down this long first, and a second press
    /// cancels it. `nil`, no delay, until the person sets one. It is kept until it is changed or the
    /// app closes, and never stored, so no later launch starts with a delay nobody expects.
    public internal(set) var startDelay: SelfTimerDelay?

    /// The microphone access, as last read.
    public internal(set) var microphoneAccess: MicrophoneAccess = .notDetermined

    /// The recording.
    public internal(set) var state: RecordingState = .idle {
        didSet {
            if case .paused = state { return }
            pauseLimit?.cancel()
            pauseLimit = nil
        }
    }

    /// Whether the recording that was just saved can be marked as a good take, or has been, or `nil` when
    /// that isn't offered: it isn't on a drive under a clip name, its message was closed or another
    /// recording started. An interface offers ``VideoIntent/markGoodTake`` with the result.
    public internal(set) var goodTake: GoodTakeMark?

    /// Whether record was pressed while the camera was being set up for a change: the recording starts
    /// once it is, so another press starts none. That can take seconds, during which ``state`` hasn't
    /// changed yet: an interface shows meanwhile that the press was taken.
    public internal(set) var waitsToStart = false

    /// What the recording being saved holds although its plan leaves it out, while the person is
    /// asked whether to keep it; `nil` otherwise. An interface shows the details and sends
    /// ``VideoIntent/answerHeldRecording(keep:)``. Only an app whose policy asks
    /// (``MovieMetadataPolicy/blockedEntries``) sees a value. Privacy: the recording stays where it
    /// was recorded until the answer, and is deleted after a "no".
    public private(set) var heldDetails: [HeldDetail]?

    /// Resumes the save with the person's answer.
    @ObservationIgnored private var heldAnswer: CheckedContinuation<Bool, Never>?

    /// The person's answer for the recording being saved, so that its second file isn't asked
    /// about again; `nil` before an answer.
    @ObservationIgnored private var keepsHeldRecording: Bool?

    /// What the person was shown before they answered, for the recording being saved. Privacy: a
    /// "keep" covers these details and no others.
    @ObservationIgnored private var answeredDetails: Set<HeldDetail> = []

    /// What is being done with the recording while ``state`` is ``RecordingState/saving``.
    public internal(set) var saveStep: RecordingSaveStep = .saving

    /// What the camera is configured to record while it runs in Video, or `nil`: the format line
    /// shows it.
    public internal(set) var plan: VideoPlan?

    /// What the camera recorded when the person last changed to Photo, while Video's own shutter speed
    /// waits there (``VideoOptions/keepsExposurePerMode``): that speed belongs to its frame rate, which
    /// can change in the meantime (``VideoSettings/keepsShutterAngle``). `nil` otherwise.
    var planOfWaitingShutter: VideoPlan?

    /// The format of a photo taken while the camera records (decision V18), or `nil` when it takes
    /// none: the person turned it off, the camera records Apple Log 2 or takes no photo beside this
    /// recording, or it doesn't run in Video.
    public internal(set) var photoFormat: CaptureFormat?

    /// The space the device keeps free for ProRes recordings, as last read, or `nil` on a device
    /// without it. It is read when the camera starts in Video, after each recording, and for
    /// ``VideoIntent/readReservedStorage``.
    public internal(set) var reservedStorage: ReservedVideoStorage?

    /// Whether the space kept free for recordings couldn't be filled up again after the last recording:
    /// the device has too little free space, or filling it would have left too little for photos. An
    /// interface says so beside ``reservedStorage``. `false` again once the space is full.
    public internal(set) var reservedStorageWasNotFilled = false

    /// The level meter, the microphones and the headphones.
    public let sound = SoundModel()

    /// The external drives.
    public let drives = ExternalDrivesModel()

    /// The device's external drives, or `nil` in an app that records to none. The app sets it once,
    /// before the camera starts.
    @ObservationIgnored public var storage: (any ExternalStorage)? {
        didSet { drives.isSupported = storage?.isSupported ?? false }
    }

    /// The app's own video choices, or `nil` in an app without Video: the mode then never leaves
    /// Photo. The app sets it once, before the camera starts.
    public var options: VideoOptions?

    /// Whether this is the camera of a capture extension, which runs over the Lock Screen
    /// (LockedCameraCapture). The app sets it once, before the camera starts; `false` elsewhere.
    ///
    /// Such a camera never asks for the microphone, because the alert is for a person who opened the
    /// app: without access given there before, it records no sound and says that access is off. And a
    /// recording's temporary file can always be read while the device is locked, whatever
    /// ``VideoSettings/finishesSavingWhileLocked`` says: the device is locked the whole time, and the
    /// recording couldn't be checked or saved otherwise.
    @ObservationIgnored public var runsOverLockScreen = false

    /// What the app's recordings may say about themselves (``MovieMetadataPolicy``). The app sets
    /// it once, before the camera starts; nothing is written or kept until it does.
    @ObservationIgnored public var metadataOptions = MovieMetadataOptions.nothing

    /// What the last recording started may hold, or `nil` before the first.
    public internal(set) var details: MovieMetadataPlan?

    /// Where the next recording's timecode starts while ``VideoSettings/timecode`` is Record Run. It moves
    /// on once a recording that counted from it was saved, and an interface then keeps it with
    /// ``NopeSettings/setRecordRun(_:)``.
    public internal(set) var recordRun = RecordRun.zero

    /// How picture styles are applied to recordings, the same as the photo saver's, or `nil` in an app
    /// without styles: no recording then takes one. The app sets it once, before the camera starts.
    @ObservationIgnored public var pictureStyleOptions: PictureStyleRenderingOptions?

    /// Whether a picture style is chosen and usable, set by the camera's model. Observed, because it changes
    /// what a 4K video beside its unmodified copy can be recorded at (``choices(for:settings:)``).
    var hasChosenPictureStyle = false

    /// Checks and saves each recording, or `nil` when this model can't save (previews). The app
    /// sets it once.
    @ObservationIgnored public var saver: (any RecordingSaving)?

    /// The camera, or `nil` when it can't record.
    let backend: (any VideoCaptureBackend)?

    /// Why the app asked for the recording's end, or `nil` while it hasn't.
    @ObservationIgnored var requestedEnd: RecordingEnd?

    /// The person's signing and naming choices when the recording started, with the style it takes.
    @ObservationIgnored var saveSettings = SaveSettings()

    /// The counter the recording in progress started from. One that was reset since isn't moved on.
    @ObservationIgnored var recordRunAtStart = RecordRun.zero

    /// Ends a recording that stays paused for too long, while one is paused.
    @ObservationIgnored private(set) var pauseLimit: Task<Void, Never>?

    /// When the last pause began.
    @ObservationIgnored private var pauseBegan = ContinuousClock.now

    /// How long this recording was paused in all, without a pause that hasn't ended
    /// (``VideoPlan/timePaused``).
    @ObservationIgnored private var timePaused = Duration.zero

    /// Whether the camera is being told to pause or go on. Another press waits for the next one, so the
    /// camera never gets the two in the wrong order.
    @ObservationIgnored private var isChangingPause = false

    /// The save in progress, which the camera's next event doesn't wait for.
    @ObservationIgnored var save: Task<Void, Never>?

    /// The lens and the microphone the last recording started with, for its details in Last Photo.
    @ObservationIgnored var recordedWith: (lens: Lens?, microphone: VideoDetails.MicrophoneUse?)

    /// Takes a saved recording with its contents, before ``state`` says that it is saved. The camera
    /// model keeps it for Last Photo (``CameraModel/sessionPhotos``).
    @ObservationIgnored var didSave: @MainActor (SavedRecording) -> Void = { _ in }

    /// Called when a recording has ended or couldn't start, before its save.
    @ObservationIgnored var recordingDidEnd: @MainActor () -> Void = {}

    /// Called once each recording's save has ended, saved or not, after ``state`` says so.
    @ObservationIgnored var saveDidEnd: @MainActor () -> Void = {}

    /// Whether the microphone question waits, because Siri, Shortcuts or the watch changed
    /// something while it hadn't been answered: they never raise the system's alert (decision V20).
    /// Ends when the person changes the mode or comes back to the app, which then asks.
    @ObservationIgnored var defersMicrophoneQuestion = false

    /// Where the recording in progress is written; ``place`` between recordings is the settings'.
    var recordingPlace = RecordingPlace.device

    /// Where the recording in progress is to be kept.
    @ObservationIgnored var destination = RecordingDestination.photos

    /// The drive's files being recorded to, until the saver takes them over: one, or two while the
    /// unmodified recording is made beside the one with the picture style.
    @ObservationIgnored var driveFiles: [URL] = []

    /// The seconds there was room for when the recording started, or `nil` when unknown.
    var secondsLeftAtStart: Double?

    /// Creates the model in Photo.
    ///
    /// - Parameter backend: The camera, or `nil` when it can't record.
    init(backend: (any VideoCaptureBackend)?) {
        self.backend = backend
    }

    /// Whether the camera is in Video.
    public var isOn: Bool {
        mode == .video
    }

    /// Whether this device and app have Video at all. An interface shows none of it otherwise.
    public var isAvailable: Bool {
        options != nil && capabilities.canRecord
    }

    /// Whether the interface shows the button that changes between Photo and Video.
    public var offersModeButton: Bool {
        isAvailable && offer == .photoAndVideo
    }

    /// Whether the next recording has sound, for the meter's place: "No sound" otherwise.
    public var recordsSound: Bool {
        plan?.recordsSound ?? false
    }

    /// What a lens would record now.
    ///
    /// - Parameter lens: The lens.
    /// - Returns: The plan, or `nil` when it can record nothing.
    public func plan(for lens: Lens) -> VideoPlan? {
        choices(for: lens, settings: settings)?.plan
    }

    /// What an interface offers for a lens, and what the lens records with some settings.
    ///
    /// - Parameters:
    ///   - lens: The lens.
    ///   - settings: The person's choices (``NopeSettings/video``).
    /// - Returns: The choices, or `nil` in an app without Video.
    public func choices(for lens: Lens, settings: VideoSettings) -> VideoChoices? {
        guard let options else { return nil }
        return VideoChoices(
            settings: settings, options: capabilities.options(for: lens.id), app: options,
            hasDrive: drives.place(for: settings).drive != nil, microphoneIsAllowed: microphoneAccess == .allowed,
            recordsProResInside: reservedStorage?.allowsProRes ?? true,
            usesPictureStyle: hasChosenPictureStyle && pictureStyleOptions != nil)
    }

    /// Records that the camera confirmed the start.
    ///
    /// The timecode is worked out again here: the first frame is taken as the camera confirms, so
    /// it is right to within the time the confirmation takes.
    ///
    /// - Parameters:
    ///   - instant: Now, on the monotonic clock.
    ///   - date: Now, on the wall clock.
    func didStart(at instant: ContinuousClock.Instant, date: Date) {
        // An end that arrived first (a full disk at once) already moved the state on.
        guard state == .starting else { return }
        setTimecode(at: date)
        timePaused = .zero
        state = .recording(since: instant)
    }

    /// Works out the recording's timecode.
    ///
    /// - Parameter date: When its first frame is taken.
    func setTimecode(at date: Date) {
        guard let plan, var details else { return }
        details.timecode = details.timecode(
            settings.timecode, frameRate: plan.fileFrameRate, at: date, recordRun: recordRun)
        details.countsRecordRun = details.options.countsRecordRun(settings.timecode, settings: details.settings)
        recordRunAtStart = recordRun
        self.details = details
    }

    /// Records that the recording never started.
    ///
    /// - Parameter error: Why.
    func didFailToStart(_ error: RecordingError) {
        discardDriveFiles()
        guard state == .starting else { return }
        requestedEnd = nil
        state = .failed(driveError(error, hasStarted: false), nil)
        recordingDidEnd()
    }

    /// Asks the camera to stop, once; a later reason doesn't replace the first.
    ///
    /// While the camera is still starting, the end is remembered and applied when it has started
    /// (`CameraModel.startRecording()`).
    ///
    /// - Parameter end: Why.
    func requestStop(_ end: RecordingEnd) async {
        switch state {
        case .starting:
            requestedEnd = requestedEnd ?? end
        case .recording, .paused:
            requestedEnd = requestedEnd ?? end
            state = .stopping
            await backend?.stopRecording()
        case .idle, .stopping, .saving, .saved, .failed:
            break
        }
    }

    /// Pauses the recording in progress. Does nothing in any other state.
    ///
    /// - Parameters:
    ///   - instant: Now, on the monotonic clock.
    ///   - limit: How long it may stay paused before it is stopped and saved.
    ///   - clock: The clock that time is waited on.
    func pause(at instant: ContinuousClock.Instant, limit: Duration, clock: NopeClock) async {
        guard case .recording(let start) = state, !isChangingPause else { return }
        isChangingPause = true
        defer { isChangingPause = false }
        state = .paused(elapsed: max(start.duration(to: instant), .zero))
        pauseBegan = instant
        pauseLimit = Task { [weak self] in
            guard (try? await clock.sleep(seconds: limit / .seconds(1))) != nil, !Task.isCancelled else { return }
            // Forgotten first: the change of state would cancel the task that stops the camera.
            self?.pauseLimit = nil
            await self?.requestStop(.pausedTooLong)
        }
        await backend?.pauseRecording()
    }

    /// Goes on with a paused recording. Does nothing in any other state.
    ///
    /// - Parameter instant: Now, on the monotonic clock.
    func resume(at instant: ContinuousClock.Instant) async {
        guard case .paused(let elapsed) = state, !isChangingPause else { return }
        isChangingPause = true
        defer { isChangingPause = false }
        state = .recording(since: instant - elapsed)
        timePaused += pauseBegan.duration(to: instant)
        await backend?.resumeRecording()
    }

    /// Takes the finished file and starts saving it.
    ///
    /// - Parameter movie: The file.
    func didFinish(_ movie: RecordedMovie) {
        guard state.isActive, let plan, let details else {
            // A file nobody waits for is not kept (AGENTS.md, "Photos never linger").
            for file in movie.files { try? FileManager.default.removeItem(at: file) }
            return
        }
        // The app's own reason comes first: a camera stopped for heat or a call also reports an end.
        let end = requestedEnd ?? movie.systemEnd ?? .cameraStopped
        requestedEnd = nil
        sound.clearClipping()
        state = .saving
        recordingDidEnd()
        saveStep = .saving
        let settings = saveSettings, destination = destination, recorded = plan.carriedOut(by: movie, timePaused: timePaused)
        // One of two files that failed: the saver isn't told of it.
        driveFiles.removeAll { movie.files.contains($0) }
        discardDriveFiles()
        // Only the newest step matters; an interface that is behind skips the others.
        let (steps, progress) = AsyncStream.makeStream(of: RecordingSaveStep.self, bufferingPolicy: .bufferingNewest(1))
        let following = Task { for await step in steps { saveStep = step } }
        keepsHeldRecording = nil
        answeredDetails = []
        save = Task {
            let result: RecordingState
            do throws(RecordingError) {
                guard let saver else {
                    for file in movie.files { try? FileManager.default.removeItem(at: file) }
                    throw .savingUnavailable
                }
                var keeps: (@Sendable ([HeldDetail]) async -> Bool)?
                if details.options.policy.blockedEntries == .asked {
                    keeps = { held in await self.askToKeep(held) }
                }
                let saved = try await saver.save(
                    movie, plan: recorded, end: end, settings: settings, details: details, to: destination, keeps: keeps,
                    progress: { progress.yield($0) })
                countRecordRun(saved, details: details)
                didSave(saved)
                result = .saved(saved.withoutContents)
            } catch {
                // A drive pulled out while the file was checked or signed is why that failed.
                if recordingPlace.drive != nil { await readDrives() }
                // Deleted by the person's own choice: there is nothing to report.
                result =
                    keepsHeldRecording == false && error == .metadataNotAllowed
                    ? .idle : .failed(driveError(error, hasStarted: true), hasLostDrive ? .driveDisconnected : end)
            }
            progress.finish()
            // The last step is taken before the result, so none arrives during the next save.
            await following.value
            if case .saved(let recording) = result { goodTake = goodTakeOffer(for: recording) }
            state = result
            saveDidEnd()
        }
    }

    /// Asks the person whether to keep a recording that holds what its plan leaves out, and waits
    /// for ``answerHeldRecording(keep:)``. The second file of one recording takes the first answer
    /// when that was "no", or when it holds nothing the person wasn't shown.
    ///
    /// Privacy rule (AGENTS.md, "Fail closed"): a recording that holds what its plan leaves out is
    /// kept only when the person, shown what it holds, says so. A second file with another detail
    /// is asked about with its own details.
    ///
    /// - Parameter details: What the recording holds.
    /// - Returns: Whether to keep it.
    func askToKeep(_ details: [HeldDetail]) async -> Bool {
        if let keepsHeldRecording, !keepsHeldRecording || answeredDetails.isSuperset(of: details) { return keepsHeldRecording }
        heldDetails = details
        return await withCheckedContinuation { heldAnswer = $0 }
    }

    /// Takes the person's answer about the held recording. Does nothing while none is held.
    ///
    /// - Parameter keep: Whether to keep it.
    func answerHeldRecording(keep: Bool) {
        guard let heldAnswer, let shownDetails = heldDetails else { return }
        self.heldAnswer = nil
        answeredDetails.formUnion(shownDetails)
        heldDetails = nil
        keepsHeldRecording = keep
        heldAnswer.resume(returning: keep)
    }

    /// Moves Record Run on to where a saved recording ended.
    ///
    /// - Parameters:
    ///   - saved: The recording.
    ///   - details: What it was allowed to hold, with its first timecode.
    private func countRecordRun(_ saved: SavedRecording, details: MovieMetadataPlan) {
        guard details.countsRecordRun, let start = details.timecode, recordRun == recordRunAtStart else { return }
        recordRun = .after(start, lasting: saved.duration)
    }

    /// Records that the recording ended with nothing to keep.
    ///
    /// - Parameter error: Why.
    func didFail(_ error: RecordingError) {
        guard state.isActive else { return }
        // A camera that ended it by itself gives no reason. Something was recorded all the same, and
        // the end is what tells an interface so.
        let camera: RecordingEnd? = state == .starting ? nil : error == .storageFull ? .storageFull : .cameraStopped
        let end = hasLostDrive ? .driveDisconnected : requestedEnd ?? camera
        requestedEnd = nil
        sound.clearClipping()
        state = .failed(driveError(error, hasStarted: true), end)
        recordingDidEnd()
        discardDriveFiles()
    }
}
