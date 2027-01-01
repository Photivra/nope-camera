import NopeCore

/// The controls and aids 1.3 added beside video, used with plain imports only (docs/UPGRADING.md,
/// "New in 1.3"). Each is off, or the neutral choice, until an app or its person sets it, so the
/// outside-consumer check fails when one can no longer be chosen from outside the package.
@MainActor
enum ConsumerControls {
    /// The factory settings: the package's built-in values with this app's own first choices. Nothing
    /// but the configuration an app passes decides them.
    static var factorySettings: NopeSettingsSnapshot {
        let builtIn = NopeSettings(store: InMemorySettingsStore(), configuration: ConsumerConfiguration.configuration)
        var values = FactorySettings(builtIn)
        values.overlayOpacity = OverlayOpacity(percent: 70)
        values.cleanViewTools = CleanViewTools(photo: .guides, video: .all)
        values.hiddenManualControls = [.aperture]
        values.captureControlItems = [.exposureCompensation, .lens]
        values.offersControlsLock = true
        values.showsFocalLengths = true
        values.showsCloseUpHint = false
        values.stabilizesLens = true
        values.smoothsPhotoFocus = true
        values.cameraModeOffer = .photoAndVideo
        // The copies get the camera's lens correction, whatever the app's development options say.
        values.save.fileOptions.lensCorrection = true
        return NopeSettingsSnapshot(factory: values)
    }

    /// The person's choice of lens correction for the HEIF and JPEG copies: on, off, or the app's own
    /// development options (`nil`).
    ///
    /// - Parameters:
    ///   - choice: The choice.
    ///   - model: The camera model, whose next photos follow it.
    static func setLensCorrection(_ choice: Bool?, model: CameraModel) {
        model.saveSettings.fileOptions.lensCorrection = choice
    }

    /// Sends the camera what the settings hold, as an app does when its camera appears.
    static func apply(_ settings: NopeSettings, to model: CameraModel) async {
        model.captureControls.labels = CaptureControlLabels(
            title: { "\($0)" }, symbolName: { _ in "camera" }, value: { _, value in "\(value)" }, lens: { $0.id })
        await model.send(.setCaptureControlItems(settings.captureControlItems))
        await model.send(.setLensStabilization(settings.stabilizesLens))
        await model.send(.auto(.setSmoothsPhotoFocus(settings.smoothsPhotoFocus)))
        await model.send(.setControlsLocked(settings.offersControlsLock))
    }

    /// Runs for as long as the camera is shown, each in a task of its own: the capture button's
    /// pickers, the drives that come and go, and the sound.
    static func observe(_ model: CameraModel) async {
        await withTaskGroup(of: Void.self) { group in
            group.addTask { await model.observeCaptureControls() }
            group.addTask { await model.serveCaptureControlPicks() }
            group.addTask { await model.observeDrives() }
            group.addTask { await model.observeSound() }
        }
    }

    /// Measures the white balance on a gray card, and says whether the camera reached it.
    static func measureWhiteBalance(_ model: CameraModel) async -> Bool {
        guard model.canMeasureWhiteBalance else { return false }
        await model.send(.manual(.beginWhiteBalanceMeasurement))
        await model.send(.manual(.takeWhiteBalanceMeasurement))
        return model.manual.whiteBalanceMeasurement == .held
    }

    /// The manual controls the row shows, and the shutter as an angle.
    static func manualRow(_ model: CameraModel) -> [String] {
        ManualControl.allCases.filter(model.manual.isShown).map { "\($0)" }
            + [model.shutterAngle].compactMap(\.self).map { "\($0)°" }
    }

    /// Closes the hint that is showing.
    static func dismissHints(_ model: CameraModel) async {
        if model.showsFlickerHint { await model.send(.auto(.dismissFlickerHint)) }
        if model.showsTooBrightHint { await model.send(.auto(.dismissTooBrightHint)) }
    }

    /// The scopes of one frame, as an app's own drawing would read them: the waveform's columns, the
    /// RGB waveform's channels and the strongest color, and what the kept tools need.
    static func scopes(of frame: LumaFrame, overlays: OverlayOptions, model: CameraModel, tools: CleanViewTools) -> [String] {
        let needs = LiveAnalysisNeeds.needed(for: overlays, showing: model.shownTools(keeping: tools))
        let analysis = FrameAnalysis(frame: frame, needs: needs, signal: model.histogramSignal)
        return [
            analysis.waveform.map { "\($0.columnCount) columns" },
            analysis.rgbParade.map { "\($0.channels.count) channels" },
            analysis.vectorscope.flatMap(\.summary.strongestHue).map { "\($0)" },
        ].compactMap(\.self)
    }

    /// What a watch app of the app's own shows and presses during a recording.
    static func pressOnWatch(_ remote: WatchRemote) async -> String {
        switch remote.mainAction {
        case .startRecording, .startTimeLapse: await remote.startRecording()
        case .stopRecording: await remote.stopRecording()
        default: await remote.performMainAction()
        }
        if case .recording(let recording) = remote.display { return recording.isPaused ? "Paused" : "Recording" }
        return ""
    }
}
