import Foundation
import NopeCore

/// Recording with every choice 1.3 gives an app, made with plain imports only
/// (docs/UPGRADING.md, "New in 1.3"): what the lens offers, every format and ProRes kind, the size
/// and its frame rules, timecode, pause and what a recording's end says. The wiring of the camera,
/// the saver and the drives is ``ConsumerVideo``.
@MainActor
enum ConsumerRecording {
    /// What the app calls each codec. The switch has a case for each and ends as docs/PACKAGE.md asks,
    /// so it compiles now and goes on compiling when a minor version adds one.
    ///
    /// - Parameter codec: The codec.
    /// - Returns: The name.
    static func name(of codec: VideoFormat.Codec) -> String {
        switch codec {
        case .hevc: "HEVC"
        case .proRes422HQ: "ProRes 422 HQ"
        case .proRes422: "ProRes 422"
        case .proRes422LT: "ProRes 422 LT"
        case .proRes422Proxy: "ProRes 422 Proxy"
        case .proResRAW: "ProRes RAW"
        case .proResRAWHQ: "ProRes RAW HQ"
        @unknown default: "Other"
        }
    }

    /// The choices a settings screen shows for the selected lens, as lines of text.
    ///
    /// - Parameter model: The camera model.
    /// - Returns: The lines; empty while no lens can record.
    static func choices(in model: CameraModel) -> [String] {
        guard let lens = model.videoSettingsLens, let choices = model.video.choices(for: lens, settings: model.video.settings)
        else { return [] }
        let formats = choices.formats.map { choice in
            let place = choice.needsDrive ? "needs a drive" : choice.needsReservedStorage ? "needs reserved storage" : "ready"
            return "\(name(of: choice.format.codec)), \(choice.format.logCurve == nil ? "no Log" : "Log"): \(place)"
        }
        let rates = choices.frameRates.filter { !choices.frameRatesTooFastForTwoFiles.contains($0) }
            .map { "\($0.framesPerSecond) fps, at \(choices.resolution(at: $0).map(name(of:)) ?? "no size")" }
        return formats + choices.resolutions.map(name(of:)) + rates
            + choices.stabilizationLevels.map { "Stabilization level \($0)" }
    }

    /// What the app calls each size.
    static func name(of resolution: VideoResolution) -> String {
        switch resolution {
        case .hd1080: "1080p"
        case .uhd4K: "4K"
        case .openGate: "Open gate"
        @unknown default: "Other"
        }
    }

    /// Changes every recording choice away from the package's built-in value, as a settings screen
    /// does, and hands the result to the camera.
    ///
    /// - Parameters:
    ///   - settings: The app's settings.
    ///   - model: The camera model.
    static func change(_ settings: NopeSettings, model: CameraModel) async {
        var video = settings.video
        video.format = .appleLog2ProResProxy
        video.resolution = .openGate
        video.frameRate = .fps23_98
        video.stabilization = .cinematicExtended
        video.keepsShutterAngle = true
        video.locksExposureAndWhiteBalance = true
        video.smoothsFocus = true
        video.alsoSavesUnmodified = true
        video.finishesSavingWhileLocked = true
        video.timecode = .recordRun
        video.showsTimecode = true
        video.slowMotionPlayback = .markedAsSlowMotion
        video.photoWhileRecording = .heif
        video.frameGuide = .vertical
        video.viewfinderLook = .normalContrast
        video.namesClips = true
        video.clipCamera = VideoSettings.clipCameraLetters[0]
        video.driveID = model.video.drives.connected.first(where: \.isRecommended)?.id
        settings.setVideo(video)
        settings.setVideoSwitch(.safeArea, isOn: true)
        await model.send(.video(.setSettings(settings.video)))
    }

    /// Switches to a time-lapse of a frame every five seconds.
    static func chooseTimeLapse(_ settings: NopeSettings) {
        var video = settings.video
        video.isTimeLapse = true
        video.timeLapseInterval = 5
        video.timeLapsePlaybackRate = VideoSettings.timeLapsePlaybackRates[0]
        settings.setVideo(video)
    }

    /// Chooses the modes the app offers, and opens in Video.
    static func offerVideoOnly(_ settings: NopeSettings, model: CameraModel) async {
        settings.setCameraModeOffer(.videoOnly)
        await model.send(.video(.setOffer(settings.cameraModeOffer)))
        await model.send(.video(.setMode(settings.cameraModeOffer.mode(for: settings.cameraMode))))
    }

    /// Record Run timecode's two lines: the stored counter goes to the camera when it appears, and the
    /// camera's goes back to the settings when it changes.
    static func carryRecordRun(from settings: NopeSettings, to model: CameraModel) async {
        await model.send(.video(.setRecordRun(settings.recordRun)))
        settings.setRecordRun(model.video.recordRun)
    }

    /// Counts the next take once a clip is saved to a drive under its name.
    static func countTake(in settings: NopeSettings, model: CameraModel) {
        guard case .saved(let recording) = model.video.state, let pattern = model.video.options?.clipNames else { return }
        var video = settings.video
        video.advanceClipTake(after: recording.place.savedClipName, pattern: pattern)
        settings.setVideo(video)
    }

    /// The press of one button through a recording: start, pause, go on. Pause is offered only where
    /// ``CameraModel/offersRecordingPause`` says so (``TimingOptions/recordingPauseLimit``).
    static func press(_ model: CameraModel) async {
        switch model.video.state {
        case .idle, .saved, .failed:
            if model.canStartRecording { await model.send(.video(.startRecording)) }
        case .recording:
            await model.send(.video(model.offersRecordingPause ? .pauseRecording : .stopRecording))
        case .paused:
            await model.send(.video(.resumeRecording))
        case .starting, .stopping, .saving:
            break
        @unknown default:
            break
        }
    }

    /// The line over the picture: the format, the rate, and the timecode the file starts at.
    static func statusLine(of model: CameraModel) -> String {
        guard let plan = model.video.plan else { return "" }
        let start = model.video.details?.timecode?.text ?? RecordRun.zero.start(at: plan.fileFrameRate).text
        return "\(name(of: plan.format.codec)) \(plan.frameRate.framesPerSecond) \(start)"
    }

    /// Where the recorded picture and the frame guide lie in the area the camera shows, for a layout of
    /// the app's own, upright or on its side.
    ///
    /// - Parameters:
    ///   - model: The camera model.
    ///   - areaAspectRatio: The area's width divided by its height.
    ///   - isTurned: Whether the picture is turned against the area.
    /// - Returns: The parts of the area, from 0 to 1; empty before the camera knows the video's size.
    static func frames(in model: CameraModel, areaAspectRatio: Double, isTurned: Bool) -> [GuideRectangle] {
        guard let size = model.videoDimensions else { return [] }
        let picture = FrameGuideGeometry.picture(of: size, areaAspectRatio: areaAspectRatio)
        let guide = FrameGuideGeometry.guide(
            model.video.settings.frameGuide, on: size, areaAspectRatio: areaAspectRatio, isTurned: isTurned)
        return [picture, guide, FrameGuideGeometry.safeArea(share: 0.9, of: guide ?? picture)].compactMap(\.self)
    }

    /// What the last recording's result says: where it is, what it lacks, and why it ended.
    static func result(of model: CameraModel) -> [String] {
        guard case .saved(let recording) = model.video.state else { return [] }
        return [
            recording.place.drive.map { "On \($0.name)" } ?? "In Photos",
            recording.plan.wasPausedAndResumed ? "Paused" : nil,
            recording.isMissingTimecode ? "No timecode" : nil,
            recording.droppedFrames.map { "\($0) frames missing" },
            recording.end == .person ? nil : "Stopped early",
        ].compactMap(\.self)
    }

    /// Marks the last take on a drive as good, where that is offered.
    static func markGoodTake(_ model: CameraModel) async {
        if model.video.goodTake?.canMark == true { await model.send(.video(.markGoodTake)) }
    }

    /// Whether the space the device keeps for ProRes is set up and free; asks the system's settings
    /// to open where it isn't set up.
    static func prepareReservedStorage(_ model: CameraModel) async -> Bool {
        await model.send(.video(.readReservedStorage))
        guard let storage = model.video.reservedStorage, storage.isRequired else { return true }
        if !storage.isSetUp { await model.send(.video(.openReservedStorageSettings)) }
        return storage.isSetUp && !storage.isBusy
    }

    /// Chooses the sound: a microphone, the side it records from where the device offers one, its
    /// gain and the headphones, without compression where the format takes it.
    static func chooseSound(_ settings: NopeSettings, model: CameraModel) async {
        await model.send(.video(.findMicrophones))
        guard let status = model.video.sound.status else { return }
        var video = settings.video
        video.microphoneID = status.microphones.first { $0.kind == .builtIn }?.id
        video.microphoneDirection = status.offeredDirections(video).first?.direction
        video.soundChannels = status.supportsStereo && !status.directionRecordsOnlyMono(video) ? .stereo : .mono
        video.recordsUncompressedSound = !model.video.sound.formatsWithoutUncompressedSound.contains(video.format ?? .standard)
        video.inputGain = status.inputGain
        video.monitorsSound = true
        settings.setVideo(video)
    }

    /// The sound meter's bars, each from 0 to 1.
    static func meterBars(_ model: CameraModel) -> [Double] {
        model.video.sound.meter.channels.map { SoundMeter.fraction(of: $0.level) }
    }
}

/// A place of the app's own for its videos, such as a folder, in place of Photos: what
/// ``RecordingSaver`` is given as its `library`.
struct ConsumerMovieFolder: MovieLibrary {
    /// The folder.
    let folder: URL

    /// Moves a checked video into the folder.
    func add(_ url: URL, named fileName: String) async throws(RecordingError) {
        do {
            try FileManager.default.moveItem(at: url, to: folder.appending(path: fileName))
        } catch {
            throw .saveFailed
        }
    }
}
