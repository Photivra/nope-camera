import Foundation
import Testing

@_spi(NopeInternals) @testable import NopeCore

/// Video in the camera model: the mode, the microphone, the video session and a recording's life.
@Suite(.timeLimit(.minutes(1)))
@MainActor
struct VideoModelTests {
    /// A model with Video, not started.
    static func model(
        _ backend: any CaptureBackend, saver: (any RecordingSaving)? = FakeRecordingSaver(),
        options: VideoOptions? = VideoFixture.app, photoSaver: PhotoSaver? = nil
    ) -> CameraModel {
        let model = CameraModel(driveOptions: .test, timingOptions: .test, backend: backend, saver: photoSaver)
        model.video.options = options
        model.video.saver = saver
        return model
    }

    /// A model running in Video, with its events applied until the test ends.
    static func recordingModel(
        _ backend: ScriptedVideoBackend, saver: (any RecordingSaving)? = FakeRecordingSaver(),
        photoSaver: PhotoSaver? = nil, prepare: (CameraModel) -> Void = { _ in }
    ) async -> (CameraModel, Task<Void, Never>) {
        let model = model(backend, saver: saver, photoSaver: photoSaver)
        prepare(model)
        await model.send(.start)
        await model.send(.video(.setMode(.video)))
        let events = Task { await model.observeEvents() }
        return (model, events)
    }

    /// A finished file's description; no such file exists.
    static func movie(systemEnd: RecordingEnd? = nil, url: URL = URL(fileURLWithPath: "/nowhere/a.mov")) -> RecordedMovie {
        RecordedMovie(url: url, duration: 4, byteCount: 10, systemEnd: systemEnd)
    }

    // MARK: - The mode

    @Test func photoIsTheFirstModeAndAsksForNoMicrophone() async {
        let backend = ScriptedVideoBackend(microphone: .notDetermined)
        let model = Self.model(backend)
        #expect(!model.video.isAvailable)
        await model.send(.start)
        #expect(model.video.isAvailable && model.video.offersModeButton && !model.video.isOn)
        #expect(!model.video.recordsSound && model.video.plan == nil)
        #expect(!model.canStartRecording)
        #expect(await backend.microphoneRequests == 0)
        #expect(await backend.photoStarts.count == 1)
        await model.send(.video(.startRecording))
        #expect(model.video.state == .idle)
    }

    @Test func changingTheModeRestartsTheCamera() async throws {
        let backend = ScriptedVideoBackend(microphone: .notDetermined)
        let model = Self.model(backend)
        await model.send(.start)
        await model.send(.video(.setMode(.video)))
        #expect(model.video.isOn && model.canStartRecording && !model.canCapture)
        #expect(await backend.microphoneRequests == 1)
        let request = try #require(await backend.videoStarts.last)
        #expect(request.lens.id == "wide" && request.plan.format == .appleLogProRes422 && request.plan.recordsSound)
        #expect(model.video.recordsSound)
        await model.send(.video(.setMode(.video)))
        #expect(await backend.videoStarts.count == 1, "already in Video")
        await model.send(.video(.setMode(.photo)))
        #expect(!model.video.isOn && model.video.plan == nil && model.canCapture)
        #expect(await backend.photoStarts.count == 2)
        await model.send(.video(.setMode(.video)))
        #expect(await backend.microphoneRequests == 1, "asked once")
    }

    @Test func aDeniedMicrophoneRecordsWithoutSound() async {
        let backend = ScriptedVideoBackend(microphone: .notDetermined, answer: .denied)
        let model = Self.model(backend)
        await model.send(.start)
        await model.send(.video(.setMode(.video)))
        #expect(model.canStartRecording && !model.video.recordsSound)
    }

    @Test(arguments: [true, false])
    func withoutSoundTheMicrophoneIsntAskedFor(timeLapse: Bool) async {
        let backend = ScriptedVideoBackend(microphone: .notDetermined)
        let model = Self.model(backend)
        var settings = VideoSettings()
        settings.recordsSound = timeLapse
        settings.isTimeLapse = timeLapse
        await model.send(.video(.setSettings(settings)))
        await model.send(.start)
        await model.send(.video(.setMode(.video)))
        #expect(await backend.microphoneRequests == 0)
        #expect(!model.video.recordsSound)
    }

    /// The mode it was left in, sent before the camera is read.
    @Test func theCameraOpensInVideo() async {
        let backend = ScriptedVideoBackend()
        let model = Self.model(backend)
        await model.send(.video(.setMode(.video)))
        #expect(model.video.isOn)
        await model.send(.start)
        #expect(model.video.isOn && model.canStartRecording)
        #expect(await backend.photoStarts.isEmpty)
    }

    @Test func aCameraThatCantRecordStaysInPhoto() async {
        let model = Self.model(ScriptedVideoBackend(recordable: .none))
        await model.send(.video(.setMode(.video)))
        await model.send(.start)
        #expect(!model.video.isOn && !model.video.isAvailable && model.canCapture)
        await model.send(.video(.setMode(.video)))
        await model.send(.video(.setOffer(.videoOnly)))
        #expect(!model.video.isOn)
    }

    @Test func aBackendOrAppWithoutVideoHasNone() async {
        let photoOnly = Self.model(ScriptedBackend(capabilities: CameraModelTests.oneLens))
        await photoOnly.send(.start)
        #expect(!photoOnly.video.isAvailable && photoOnly.canCapture)
        let app = Self.model(ScriptedVideoBackend(), options: nil)
        await app.send(.video(.setMode(.video)))
        await app.send(.start)
        #expect(!app.video.isAvailable && !app.video.isOn && app.canCapture)
        #expect(app.video.plan(for: CameraModelTests.wideRAW) == nil)
    }

    @Test func theOfferMovesTheCamera() async {
        let model = Self.model(ScriptedVideoBackend())
        await model.send(.start)
        await model.send(.video(.setOffer(.videoOnly)))
        #expect(model.video.isOn && !model.video.offersModeButton)
        await model.send(.video(.setMode(.photo)))
        #expect(model.video.isOn, "not offered")
        await model.send(.video(.setOffer(.photoOnly)))
        #expect(!model.video.isOn)
        await model.send(.video(.setMode(.video)))
        #expect(!model.video.isOn, "not offered")
    }

    /// Astro sets the camera for its own long exposures, so Video turns it off; neither it nor a
    /// burst or an interval series starts in Video.
    @Test func videoTurnsPhotoSeriesOff() async {
        let backend = ScriptedVideoBackend(capabilities: DeviceCapabilities(lenses: [ManualFixtures.wide]))
        let model = CameraModel(
            driveOptions: .test, timingOptions: .test, backend: backend, saver: nil,
            deviceStatusReader: FakeStatusReader(bytes: nil))
        model.video.options = VideoFixture.app
        await model.send(.start)
        await model.send(.astro(.setOn(true)))
        #expect(model.astro.isOn)
        await model.send(.video(.setMode(.video)))
        #expect(!model.astro.isOn && model.video.isOn)
        await model.send(.astro(.setOn(true)))
        #expect(!model.astro.isOn)
        await model.send(.drive(.setMode(.burst)))
        #expect(!model.isBurstShutter)
        await model.send(.manual(.startInterval))
        #expect(model.manual.intervalProgress == nil)
    }

    @Test func theModeWaitsForWhatIsInTheWay() async {
        let model = Self.model(ScriptedVideoBackend())
        await model.send(.start)
        #expect(model.cameraModeChangeBlocker == nil)
        model.captureStatus = .capturing
        #expect(model.cameraModeChangeBlocker == .takingPhoto)
        model.captureStatus = .idle
        await model.send(.drive(.setMode(.timer(.tenSeconds))))
        let press = Task { await model.send(.capture) }
        await waitUntil { model.isRunningSeries }
        #expect(model.cameraModeChangeBlocker == .runningSeries)
        await model.send(.capture)
        await press.value
        model.captureStatus = .capturing
        await model.send(.video(.setMode(.video)))
        #expect(!model.video.isOn)
        // An offer isn't lost: it is applied once the photo is done.
        await model.send(.video(.setOffer(.videoOnly)))
        await model.send(.video(.setSettings(.neutral)))
        #expect(!model.video.isOn)
        model.captureStatus = .idle
        await waitUntil { model.video.isOn }
        #expect(model.video.isOn)
        #expect(model.videoChangeWait == nil)
    }

    // MARK: - Settings and lenses

    @Test func aChangedFormatRestartsTheCameraOnce() async throws {
        let backend = ScriptedVideoBackend()
        let (model, events) = await Self.recordingModel(backend)
        defer { events.cancel() }
        var settings = VideoSettings()
        settings.format = .standard
        await model.send(.video(.setSettings(settings)))
        #expect(await backend.videoStarts.last?.plan.format == .standard)
        settings.showsRedFrame = false
        await model.send(.video(.setSettings(settings)))
        #expect(await backend.videoStarts.count == 2, "nothing the camera needs changed")
        #expect(!model.video.settings.showsRedFrame)
    }

    /// The remembered mode and settings arrive before the camera first starts: they don't start it,
    /// and its start uses them.
    @Test func settingsBeforeTheStartWaitForIt() async {
        let backend = ScriptedVideoBackend()
        let model = Self.model(backend)
        await model.send(.video(.setMode(.video)))
        var settings = VideoSettings()
        settings.format = .standard
        await model.send(.video(.setSettings(settings)))
        #expect(model.sessionStatus == .stopped)
        #expect(await backend.videoStarts.isEmpty)
        await model.send(.start)
        #expect(await backend.videoStarts.map(\.plan.format) == [.standard])
    }

    /// Photo sizes don't touch Video; Distortion Correction, which both share, restarts it.
    @Test func thePhotoSettingsBothShareApply() async {
        let backend = ScriptedVideoBackend()
        let (model, events) = await Self.recordingModel(backend)
        defer { events.cancel() }
        await model.send(.setPhotoSizes(["wide": PhotoDimensions(width: 1, height: 1)]))
        #expect(await backend.videoStarts.count == 1)
        await model.send(.video(.startRecording))
        await model.send(.setDistortionCorrection(true))
        #expect(await backend.videoStarts.count == 1, "not while recording")
        backend.emit(.recordingFailed(.recordingFailed))
        await waitUntil { model.runningVideoRequest?.correctsDistortion == true }
        #expect(await backend.videoStarts.map(\.correctsDistortion) == [false, true])
    }

    /// The person's choice of the file's protection reaches the camera with each recording, and a
    /// recording and its save ask for time when the app leaves the foreground.
    @Test func aSaveCanGoOnOnceTheDeviceLocks() async {
        let backend = ScriptedVideoBackend()
        let (model, events) = await Self.recordingModel(backend)
        defer { events.cancel() }
        for isOn in [true, false] {
            var settings = VideoSettings()
            settings.finishesSavingWhileLocked = isOn
            await model.send(.video(.setSettings(settings)))
            #expect(!model.isFinishingPhotos)
            await model.send(.video(.startRecording))
            #expect(model.isFinishingPhotos)
            backend.emit(.recordingFailed(.recordingFailed))
            await waitUntil { !model.video.state.isActive }
        }
        #expect(await backend.recordingsReadableWhileLocked == [true, false])
        model.video.state = .saving
        #expect(model.isFinishingPhotos)
    }

    @Test func eachLensRecordsWhatItCan() async {
        let backend = ScriptedVideoBackend()
        let (model, events) = await Self.recordingModel(backend)
        defer { events.cancel() }
        await model.send(.selectLens("tele"))
        #expect(model.video.plan?.format == .standard)
        #expect(await backend.videoStarts.last?.lens.id == "tele")
    }

    @Test func aLensThatRecordsNothingSaysTheCameraCouldntStart() async {
        let backend = ScriptedVideoBackend(
            recordable: VideoCapabilities(options: ["wide": [VideoFixture.option(.standard)]]))
        let (model, events) = await Self.recordingModel(backend)
        defer { events.cancel() }
        await model.send(.selectLens("tele"))
        #expect(model.video.plan == nil && !model.canStartRecording)
        #expect(model.sessionStatus == .failed(.configurationFailed))
    }

    // MARK: - A recording

    @Test func aRecordingIsSaved() async throws {
        let backend = ScriptedVideoBackend()
        let saver = FakeRecordingSaver()
        let (model, events) = await Self.recordingModel(backend, saver: saver)
        defer { events.cancel() }
        await model.send(.video(.startRecording))
        guard case .recording = model.video.state else { Issue.record("not recording"); return }
        #expect(model.lensChangeBlocker == .recording && model.cameraModeChangeBlocker == .recording)
        #expect(!model.canStartRecording && model.video.state.isActive && !model.video.state.canStart)
        await model.send(.selectLens("tele"))
        await model.send(.video(.setMode(.photo)))
        #expect(model.selectedLensID == "wide" && model.video.isOn)
        await model.send(.video(.stopRecording))
        #expect(model.video.state == .stopping)
        await model.send(.video(.stopRecording))
        #expect(await backend.recordingStops == 1, "stopped once")
        backend.emit(.recordingFinished(Self.movie()))
        await waitUntil { if case .saved = model.video.state { true } else { false } }
        let plan = try #require(model.video.plan)
        #expect(
            model.video.state
                == .saved(SavedRecording(duration: 4, byteCount: 10, plan: plan, end: .person, signature: .off)))
        #expect(model.canStartRecording)
        await model.send(.video(.dismissResult))
        #expect(model.video.state == .idle)
        #expect(await saver.saved.count == 1)
    }

    /// The file's details are the person's when the recording started, and its timecode is of the
    /// moment the camera confirmed the start.
    @Test func aRecordingKeepsTheDetailsOfItsStart() async throws {
        let backend = ScriptedVideoBackend()
        let saver = FakeRecordingSaver()
        let (model, events) = await Self.recordingModel(backend, saver: saver)
        defer { events.cancel() }
        model.video.metadataOptions = MovieMetadataPlanTests.options()
        model.saveSettings.metadata.set(.dateAndTime, isOn: true)
        #expect(model.video.details == nil)
        await model.send(.video(.startRecording))
        let details = try #require(model.video.details)
        #expect(await backend.recordingMetadata == details.items)
        #expect(details.items.map(\.key) == ["com.apple.quicktime.creationdate"])
        #expect(details.codec == .proRes422 && details.timecode?.frameRate == 30)
        model.saveSettings.metadata.set(.dateAndTime, isOn: false)
        backend.emit(.recordingFinished(Self.movie()))
        await waitUntil { if case .saved = model.video.state { true } else { false } }
        #expect(await saver.saved.map(\.details) == [details])
    }

    /// A recording above 60 frames a second says how it is meant to be played; the others don't.
    @Test func aHighFrameRateRecordingSaysHowItPlays() async throws {
        for (rate, texts) in [(120, ["0"]), (60, [])] {
            let backend = ScriptedVideoBackend(
                recordable: VideoCapabilities(options: ["wide": [VideoFixture.option(.standard, rates: [60, 120])]]))
            let (model, events) = await Self.recordingModel(backend)
            defer { events.cancel() }
            var settings = VideoSettings()
            settings.frameRate = VideoFrameRate(rate)
            settings.slowMotionPlayback = .markedAsSlowMotion
            model.video.metadataOptions = MovieMetadataPlanTests.options()
            await model.send(.video(.setSettings(settings)))
            await model.send(.video(.startRecording))
            #expect(await backend.recordingMetadata.map(\.text) == texts)
        }
    }

    // MARK: - The picture style

    /// Only a format that takes styles shows one, a recording keeps the one it started with, and
    /// Video's own switch says whether the unmodified recording is saved too (decisions V9 to V11).
    @Test func aRecordingKeepsTheStyleOfItsStart() async throws {
        let saver = FakeRecordingSaver(), backend = ScriptedVideoBackend()
        let (model, events) = await Self.recordingModel(backend, saver: saver)
        defer { events.cancel() }
        model.video.pictureStyleOptions = PhotoSaverStyleTests.options
        let style = try PhotoSaverStyleTests.style()
        model.pictureStyles = PictureStyleLibrary(styles: [style], capacity: 1)
        model.saveSettings.chosenPictureStyle = style.id
        #expect(model.video.plan?.format == .appleLogProRes422 && model.appliedPictureStyle == nil, "Log takes none")
        var settings = VideoSettings()
        settings.format = .standard
        settings.alsoSavesUnmodified = true
        await model.send(.video(.setSettings(settings)))
        #expect(model.appliedPictureStyle?.id == style.id)
        await model.send(.video(.startRecording))
        #expect(await backend.videoStarts.last?.lookUse == .besideUnmodified)
        model.saveSettings.chosenPictureStyle = nil
        #expect(model.appliedPictureStyle?.id == style.id, "the recording's own")
        backend.emit(.recordingFinished(Self.movie()))
        await waitUntil { if case .saved = model.video.state { true } else { false } }
        #expect(await saver.saved.map(\.settings.pictureStyle?.id) == [style.id])
        let look = try #require(await backend.recordingLooks.first ?? nil)
        #expect(look.look == CopyRendering.styled(with: style, toneCurve: false, options: PhotoSaverStyleTests.options).look)
        #expect(look.keepsUnmodified && look.unmodifiedFile == nil)
        #expect(model.appliedPictureStyle == nil)
        // The style was turned off while the recording ran: the camera follows once it may.
        await waitUntil { model.runningVideoRequest?.lookUse == .off }
        await model.send(.video(.setMode(.photo)))
        model.saveSettings.chosenPictureStyle = style.id
        #expect(model.appliedPictureStyle?.id == model.saveSettings.pictureStyle?.id)
    }

    /// A model in Video with standard video, which takes styles, and two of them to choose from. A test
    /// may bring the model, not started.
    static func styledModel(_ backend: ScriptedVideoBackend, model given: CameraModel? = nil) async throws -> (CameraModel, [PictureStyle]) {
        let styles = try [1, 2].map {
            PictureStyle(
                id: PictureStyleLibraryTests.id($0), name: "S\($0)", isEnabled: true,
                table: try #require(try PhotoSaverStyleTests.style().table))
        }
        let model = given ?? Self.model(backend)
        model.video.pictureStyleOptions = PhotoSaverStyleTests.options
        model.pictureStyles = PictureStyleLibrary(styles: styles, capacity: 2)
        var settings = VideoSettings()
        settings.format = .standard
        await model.send(.video(.setSettings(settings)))
        await model.send(.start)
        await model.send(.video(.setMode(.video)))
        return (model, styles)
    }

    /// The camera is made ready for a style's file when the first is chosen, and not again for another.
    @Test func onlyTheFirstStyleRestartsTheCamera() async throws {
        let backend = ScriptedVideoBackend()
        let (model, styles) = try await Self.styledModel(backend)
        #expect(await backend.videoStarts.map(\.lookUse) == [.off])
        model.saveSettings.chosenPictureStyle = styles[0].id
        await waitUntil { model.runningVideoRequest?.lookUse == .alone && model.canStartRecording }
        model.saveSettings.chosenPictureStyle = styles[1].id
        #expect(model.appliedPictureStyle?.id == styles[1].id)
        await model.send(.video(.startRecording))
        #expect(await backend.videoStarts.map(\.lookUse) == [.off, .alone])
        #expect(await backend.recordingLooks.map { $0?.keepsUnmodified } == [false])
    }

    /// The record button pressed right after a style was chosen or turned off records what is shown.
    @Test func aStyleChosenAMomentAgoIsRecorded() async throws {
        let backend = ScriptedVideoBackend()
        let (model, styles) = try await Self.styledModel(backend)
        model.saveSettings.chosenPictureStyle = styles[0].id
        await model.send(.video(.startRecording))
        #expect(model.video.state.isActive)
        #expect(await backend.recordingLooks.map { $0 != nil } == [true])
        #expect(await backend.videoStarts.map(\.lookUse) == [.off, .alone], "restarted once")
    }

    /// An app that says nothing about styles in video records none, and a time-lapse needs no other
    /// outputs for one.
    @Test func whatHasNoLookOfItsOwn() async throws {
        let backend = ScriptedVideoBackend()
        let (model, styles) = try await Self.styledModel(backend)
        model.video.pictureStyleOptions = nil
        model.saveSettings.chosenPictureStyle = styles[0].id
        #expect(model.appliedPictureStyle == nil)
        model.video.pictureStyleOptions = PhotoSaverStyleTests.options
        var settings = model.video.settings
        settings.isTimeLapse = true
        await model.send(.video(.setSettings(settings)))
        #expect(model.appliedPictureStyle?.id == styles[0].id)
        #expect(await backend.videoStarts.last?.lookUse == .off)
        await model.send(.video(.startRecording))
        #expect(await backend.recordingLooks.map { $0 != nil } == [true])
    }

    /// The simulated camera makes the files a look asks for, each where it was told to.
    @Test func theSimulatedCameraMakesBothFiles() async throws {
        let backend = SimulatedCaptureBackend(
            permission: .authorized, capabilities: CameraModelTests.oneLens, recordable: VideoFixture.capabilities,
            capturePreference: .bayerRAWWhereAvailable)
        let look = CopyLook.none
        let place = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).mov")
        var events = backend.events.makeAsyncIterator()
        for (keeps, file) in [(false, URL?.none), (true, nil), (true, place)] {
            try await backend.startRecording(
                metadata: [], to: nil, readableWhileLocked: false,
                look: RecordingLook(look: look, keepsUnmodified: keeps, unmodifiedFile: file))
            await backend.stopRecording()
            guard case .recordingFinished(let movie) = await events.next() else { Issue.record("no recording"); return }
            #expect(movie.hasLook && movie.files.count == (keeps ? 2 : 1))
            if let file { #expect(movie.unmodified == .recorded(file, selection: nil)) }
            for url in movie.files {
                // Without a place of its own, in the folder the app empties at launch.
                #expect(url == place || url.deletingLastPathComponent().lastPathComponent == SimulatedCaptureBackend.recordingFolder)
                #expect(try Data(contentsOf: url) == SimulatedCaptureBackend.placeholderMovieData)
                try FileManager.default.removeItem(at: url)
            }
        }
    }

    @Test func theTimecodeIsOfTheConfirmedStart() async throws {
        let model = VideoModel(backend: nil)
        model.setTimecode(at: .distantPast)
        #expect(model.details == nil, "nothing to record")
        model.options = VideoFixture.app
        model.capabilities = VideoFixture.capabilities
        model.plan = model.plan(for: CameraModelTests.wideRAW)
        model.details = MovieMetadataPlanTests.plan([.dateAndTime])
        model.setTimecode(at: MovieMetadataPlanTests.date)
        #expect(model.details?.timecode?.text == "14:03:07:15")
        model.state = .starting
        model.didStart(at: .now, date: MovieMetadataPlanTests.date.addingTimeInterval(1))
        #expect(model.details?.timecode?.text == "14:03:08:15")
        model.didStart(at: .now, date: .distantPast)
        #expect(model.details?.timecode?.text == "14:03:08:15", "it already records")
    }

    /// ProRes RAW keeps the lens's correction data only while its detail is on (decision V14).
    @Test func lensCorrectionInstructionsAreForRAWVideoToo() async throws {
        let raw = VideoFixture.option(.proResRAW)
        let backend = ScriptedVideoBackend(recordable: VideoCapabilities(options: ["wide": [raw]]))
        let (model, events) = await Self.recordingModel(backend)
        defer { events.cancel() }
        #expect(await backend.videoStarts.map(\.correctsDistortion) == [false])
        model.saveSettings.metadata.set(.lensCorrections, isOn: true)
        await waitUntil { model.runningVideoRequest?.correctsDistortion == true }
        #expect(await backend.videoStarts.map(\.correctsDistortion) == [false, true])
        model.saveSettings.metadata.set(.makerNotes, isOn: true)
        #expect(model.videoChangeWait == nil)
    }

    /// What the camera screen says of ProRes RAW: automatic white balance is held, unless the person
    /// set it, and the lens data is named while the file keeps it.
    @Test func whatTheScreenSaysOfRAWVideo() async {
        let backend = ScriptedVideoBackend(recordable: VideoCapabilities(options: ["wide": [VideoFixture.option(.proResRAW)]]))
        let (model, events) = await Self.recordingModel(backend)
        defer { events.cancel() }
        #expect(model.holdsAutomaticWhiteBalance)
        #expect(!model.keepsLensCorrectionDataInVideo, "the detail is off")
        model.saveSettings.metadata.set(.lensCorrections, isOn: true)
        #expect(model.keepsLensCorrectionDataInVideo == (model.selectedLens?.distortionCorrection.isSwitchable == true))
        await model.send(.manual(.setEnabled(true)))
        await model.send(.manual(.step(.whiteBalance, by: 0)))
        #expect(model.holdsAutomaticWhiteBalance == (model.manual.settings.whiteBalance == nil))
        await model.send(.video(.setMode(.photo)))
        #expect(!model.holdsAutomaticWhiteBalance && !model.keepsLensCorrectionDataInVideo)
    }

    /// The shutter, however it is pressed, starts and stops the recording in Video.
    @Test func theShutterRecordsInVideo() async {
        let backend = ScriptedVideoBackend()
        let (model, events) = await Self.recordingModel(backend)
        defer { events.cancel() }
        #expect(model.canPressShutter, "it starts a recording")
        #expect(!model.shutterUsesFlash)
        await model.send(.capture)
        #expect(model.video.state.isActive && model.canPressShutter, "it stops the recording")
        await model.send(.capture)
        #expect(model.video.state == .stopping && !model.canPressShutter)
        #expect(await backend.recordingStarts == 1)
        #expect(await backend.recordingStops == 1)
    }

    @Test func aStartThatFailsSaysSo() async {
        let (model, events) = await Self.recordingModel(ScriptedVideoBackend(recordingError: .storageFull))
        defer { events.cancel() }
        await model.send(.video(.startRecording))
        #expect(model.video.state == .failed(.storageFull, nil))
        #expect(model.canStartRecording)
        await model.send(.video(.dismissResult))
        #expect(model.video.state == .idle)
    }

    /// A stop that arrives before the camera confirms the start is applied when it has.
    @Test func aStopWhileStartingIsKept() async {
        let backend = ScriptedVideoBackend()
        let (model, events) = await Self.recordingModel(backend)
        defer { events.cancel() }
        await backend.setOnStartRecording {
            await model.send(.video(.stopRecording))
        }
        await model.send(.video(.startRecording))
        #expect(model.video.state == .stopping)
        #expect(await backend.recordingStops == 1)
    }

    /// The camera ends a recording before it has confirmed the start.
    @Test func anEndWhileStartingWins() async {
        let backend = ScriptedVideoBackend()
        let (model, events) = await Self.recordingModel(backend)
        defer { events.cancel() }
        await backend.setOnStartRecording {
            await MainActor.run { model.video.didFail(.recordingFailed) }
        }
        await model.send(.video(.startRecording))
        #expect(model.video.state == .failed(.recordingFailed, nil))
        model.video.didFailToStart(.startFailed)
        #expect(model.video.state == .failed(.recordingFailed, nil))
    }

    /// Every way the app or the system ends a recording keeps what was recorded.
    @Test func eachEndIsSaidAndSaved() async {
        let cases: [(RecordingEnd, @MainActor (CameraModel, ScriptedVideoBackend) async -> Void)] = [
            (.leftForeground, { model, _ in await model.send(.setInForeground(false)) }),
            (.interrupted(.inUseElsewhere), { _, backend in backend.emit(.interrupted(.inUseElsewhere)) }),
            (.tooHot, { _, backend in backend.emit(.heat(.critical)) }),
            (.cameraStopped, { _, backend in backend.emit(.failed) }),
        ]
        for (end, act) in cases {
            let backend = ScriptedVideoBackend()
            let saver = FakeRecordingSaver()
            let (model, events) = await Self.recordingModel(backend, saver: saver)
            await model.send(.video(.startRecording))
            await act(model, backend)
            await waitUntil { model.video.state == .stopping }
            #expect(await backend.recordingStops == 1, "\(end)")
            // The camera names its own reason too; the app's comes first.
            backend.emit(.recordingFinished(Self.movie(systemEnd: .storageFull)))
            await waitUntil { if case .saved = model.video.state { true } else { false } }
            #expect(await saver.saved.map(\.end) == [end])
            events.cancel()
        }
    }

    @Test(arguments: [(RecordingEnd?.some(.storageFull), RecordingEnd.storageFull), (nil, .cameraStopped)])
    func anEndByTheCameraItselfIsSaved(reported: RecordingEnd?, expected: RecordingEnd) async {
        let backend = ScriptedVideoBackend()
        let saver = FakeRecordingSaver()
        let (model, events) = await Self.recordingModel(backend, saver: saver)
        defer { events.cancel() }
        await model.send(.video(.startRecording))
        backend.emit(.recordingFinished(Self.movie(systemEnd: reported)))
        await waitUntil { if case .saved = model.video.state { true } else { false } }
        #expect(await saver.saved.map(\.end) == [expected])
    }

    @Test func aRecordingWithNoFileFails() async {
        let backend = ScriptedVideoBackend()
        let (model, events) = await Self.recordingModel(backend)
        defer { events.cancel() }
        await model.send(.video(.startRecording))
        await model.send(.video(.stopRecording))
        backend.emit(.recordingFailed(.recordingFailed))
        await waitUntil { !model.video.state.isActive }
        #expect(model.video.state == .failed(.recordingFailed, .person))
        model.video.didFail(.startFailed)
        #expect(model.video.state == .failed(.recordingFailed, .person), "nothing was recording")
    }

    @Test func aSaveThatFailsSaysWhy() async {
        let backend = ScriptedVideoBackend()
        let (model, events) = await Self.recordingModel(backend, saver: FakeRecordingSaver(error: .metadataNotAllowed))
        defer { events.cancel() }
        await model.send(.video(.startRecording))
        await model.send(.video(.stopRecording))
        model.video.didFinish(Self.movie())
        #expect(model.video.state == .saving && !model.canStartRecording)
        #expect(model.cameraModeChangeBlocker == nil, "the camera is free while the file is saved")
        await model.video.save?.value
        #expect(model.video.state == .failed(.metadataNotAllowed, .person))
    }

    /// The interface follows the signing, and the next save starts again from the first step.
    @Test func theStepOfASaveIsShown() async {
        let backend = ScriptedVideoBackend()
        let (model, events) = await Self.recordingModel(backend, saver: nil)
        defer { events.cancel() }
        let video = model.video
        let steps: [RecordingSaveStep] = [.signing(0), .signing(0.5), .saving]
        video.saver = FakeRecordingSaver(steps: steps) { @MainActor step in
            await waitUntil { video.saveStep == step }
            #expect(video.saveStep == step && video.state == .saving)
        }
        #expect(video.saveStep == .saving)
        for _ in 0..<2 {
            await model.send(.video(.startRecording))
            await model.send(.video(.stopRecording))
            video.didFinish(Self.movie())
            #expect(video.saveStep == .saving)
            await video.save?.value
            guard case .saved = video.state else { return #expect(Bool(false), "not saved") }
            // A save that ends while signing leaves nothing for the next one.
            video.saver = FakeRecordingSaver(steps: [.signing(0.9)])
        }
        #expect(video.saveStep == .signing(0.9))
        await model.send(.video(.startRecording))
        await model.send(.video(.stopRecording))
        video.didFinish(Self.movie())
        #expect(video.saveStep == .saving)
        await video.save?.value
    }

    /// A file nobody can save, or nobody waits for, is deleted (AGENTS.md, "Photos never linger").
    @Test func noFileIsLeftBehind() async throws {
        let backend = SimulatedCaptureBackend(
            permission: .authorized, capabilities: CameraModelTests.oneLens, recordable: VideoFixture.capabilities,
            capturePreference: .bayerRAWWhereAvailable)
        let model = Self.model(backend, saver: nil)
        await model.send(.start)
        await model.send(.video(.setMode(.video)))
        await model.send(.video(.startRecording))
        var events = backend.events.makeAsyncIterator()
        await model.send(.video(.stopRecording))
        guard case .recordingFinished(let movie) = await events.next() else { Issue.record("no recording"); return }
        #expect(try Data(contentsOf: movie.url) == SimulatedCaptureBackend.placeholderMovieData)
        model.video.didFinish(movie)
        await model.video.save?.value
        #expect(model.video.state == .failed(.savingUnavailable, .person))
        #expect(!FileManager.default.fileExists(atPath: movie.url.path))

        await backend.stopRecording()
        guard case .recordingFinished(let stray) = await events.next() else { Issue.record("no recording"); return }
        model.video.didFinish(stray)
        #expect(!FileManager.default.fileExists(atPath: stray.url.path))
    }

    /// The simulated camera's other answers.
    @Test func theSimulatedCameraAnswers() async {
        let backend = SimulatedCaptureBackend(
            permission: .authorized, capabilities: CameraModelTests.oneLens, recordable: VideoFixture.capabilities,
            microphone: .notDetermined, recordingError: .startFailed, capturePreference: .bayerRAWWhereAvailable)
        let model = Self.model(backend)
        await model.send(.start)
        await model.send(.video(.setMode(.video)))
        #expect(model.video.microphoneAccess == .notDetermined && !model.video.recordsSound)
        await model.send(.video(.startRecording))
        #expect(model.video.state == .failed(.startFailed, nil))
    }

    /// The Lock Screen camera (`VideoModel.runsOverLockScreen`) never asks for the microphone, and its
    /// temporary file can always be read while the device is locked.
    @Test func theLockScreenCameraAsksNothingAndCanAlwaysFinish() async {
        let backend = ScriptedVideoBackend(microphone: .notDetermined)
        let (model, events) = await Self.recordingModel(backend) { $0.video.runsOverLockScreen = true }
        defer { events.cancel() }
        #expect(await backend.microphoneRequests == 0)
        #expect(model.video.microphoneAccess == .denied && model.video.noSoundReason == .microphoneDenied)
        #expect(!model.video.settings.finishesSavingWhileLocked)
        await model.send(.video(.startRecording))
        #expect(await backend.recordingsReadableWhileLocked == [true])
    }

    // MARK: - Around it

    @Test func aRecordingKeepsTheCameraAwake() async {
        let backend = ScriptedVideoBackend()
        let (model, events) = await Self.recordingModel(backend)
        defer { events.cancel() }
        #expect(!model.idlePauseBlockers.contains(.recording))
        await model.send(.video(.startRecording))
        #expect(model.idlePauseBlockers.contains(.recording))
    }

    @Test func onlyThePersonsIntentsAreActivity() {
        #expect(CameraIntent.video(.startRecording).isActivity && CameraIntent.video(.setMode(.video)).isActivity)
        #expect(!CameraIntent.video(.setOffer(.photoOnly)).isActivity)
        #expect(!CameraIntent.video(.setSettings(.neutral)).isActivity)
    }

    /// A preset sets the camera's mode with its settings.
    @Test func aPresetMovesTheCamera() async throws {
        let model = Self.model(ScriptedVideoBackend())
        await model.send(.start)
        let settings = NopeSettings(store: InMemorySettingsStore(), configuration: .test)
        let presets = SettingsPresets(settings: settings)
        var video = VideoSettings()
        video.format = .standard
        settings.setVideo(video)
        settings.setCameraMode(.video)
        let preset = try presets.saveCurrent(named: "Video", camera: model)
        await presets.apply(.factoryDefaults, camera: model, location: nil)
        #expect(!model.video.isOn)
        await presets.apply(.saved(preset.id), camera: model, location: nil)
        #expect(model.video.isOn && model.video.plan?.format == .standard)
    }
}
