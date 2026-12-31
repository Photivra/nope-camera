import Foundation
import NopeCore
import SwiftUI
import Testing

@testable import NopeUI

/// Video's controls on the camera: their words, the row's layout, the clock and the result's banner
/// (issue #22; docs/design/release-1.3.md, sections 1 to 3 and 8).
@MainActor
struct VideoControlsTests {
    /// Every format the app offers, in the package's order: all but ProRes 422 Proxy (`VideoConfig`).
    nonisolated static let offeredFormats = VideoFormat.allCases.filter(VideoConfig.options.offeredFormats.contains)

    /// A plan for a format at 4K and 30 frames a second, or `nil` for one the app doesn't offer.
    static func plan(
        _ format: VideoFormat, resolution: VideoResolution = .uhd4K, stabilization: VideoStabilization = .off, timeLapse: TimeLapse? = nil
    ) -> VideoPlan? {
        var settings = VideoSettings.neutral
        settings.isTimeLapse = timeLapse != nil
        settings.timeLapseInterval = timeLapse?.interval
        settings.timeLapsePlaybackRate = timeLapse?.playbackRate ?? 30
        settings.stabilization = stabilization
        settings.frameRate = 30
        let option = VideoFormatOption(
            format: format, resolution: resolution, dimensions: PhotoDimensions(width: 3840, height: 2160), frameRates: [30],
            stabilization: Dictionary(uniqueKeysWithValues: VideoStabilization.allCases.map { ($0, [30]) }))
        return VideoPlan(settings: settings, options: [option], app: VideoConfig.options, hasDrive: true, microphoneIsAllowed: true)
    }

    /// A saved recording.
    static func saved(_ end: RecordingEnd, _ signature: RecordingSignature = .off) throws -> RecordingState {
        .saved(SavedRecording(duration: 3, byteCount: 10, plan: try #require(plan(.standard)), end: end, signature: signature))
    }

    /// A recording saved without the timecode it should have.
    static func untimed(_ end: RecordingEnd, _ signature: RecordingSignature = .off) throws -> RecordingState {
        .saved(
            SavedRecording(
                duration: 3, byteCount: 10, plan: try #require(plan(.standard)), end: end, signature: signature,
                isMissingTimecode: true))
    }

    // MARK: - The recording color

    /// Red unless the person chose the theme's color and the theme has one of its own.
    @Test func recordingIsRedUnlessTheThemesColorIsChosen() {
        #expect(!NopeColor.recordsInThemeColor(false, theme: .hotPink))
        #expect(!NopeColor.recordsInThemeColor(true, theme: .standard))
        #expect(NopeColor.recordsInThemeColor(true, theme: .hotPink))
        #expect(NopeColor.recording(inThemeColor: false) == .red)
        #expect(NopeColor.recording(inThemeColor: true) == NopeColor.label)
        #expect(!NopeColor.recordsInThemeColor(true, theme: NopeTheme.resolved(chosen: .hotPink, isNightMode: true)))
    }

    // MARK: - The Photo and Video button

    @Test func theButtonSaysWhatATapDoes() {
        #expect(VideoText.switchName(in: .photo) == "Switch to Video")
        #expect(VideoText.switchName(in: .video) == "Switch to Photo")
        #expect(CameraModeButton.systemImage(in: .photo) == "video")
        #expect(CameraModeButton.systemImage(in: .video) == "camera")
        #expect(VideoText.name(of: .photo) == "Photo")
        #expect(VideoText.name(of: .video) == "Video")
    }

    @Test func theDimmedButtonSaysWhy() {
        #expect(VideoText.hint(for: .recording) != nil)
        #expect(VideoText.hint(for: .runningSeries) == LensBusyState.takingPhotosHint)
        #expect(VideoText.hint(for: .takingPhoto) == nil)
        #expect(VideoText.hint(for: .comparing) == nil)
        #expect(VideoText.hint(for: nil) == nil)
    }

    @Test func eachOfferHasAName() {
        #expect(CameraModeOffer.allCases.map(VideoText.offerName) == ["Photo and Video", "Photo Only", "Video Only"])
    }

    // MARK: - The lens row

    @Test func theLensButtonsAreCenteredWithEqualGapsAfterThem() {
        let origins = VideoLensRow.origins(manual: 44, lenses: 120, flip: 44, mode: 44, width: 366)
        #expect(origins == [0, 123, 260.5, 322])
        // The gap after the lens buttons, and the one after Switch Camera.
        #expect(origins[2] - (origins[1] + 120) == 17.5)
        #expect(origins[3] - (origins[2] + 44) == 17.5)
    }

    @Test func aNarrowRowSharesItsRoomEqually() {
        let origins = VideoLensRow.origins(manual: 44, lenses: 132, flip: 44, mode: 44, width: 291)
        #expect(origins == [0, 53, 194, 247], "three gaps of 9 points")
    }

    @Test func wideLensButtonsKeepClearOfManualControls() {
        // Centered, they would be 4 points from Manual Controls.
        let origins = VideoLensRow.origins(manual: 44, lenses: 200, flip: 0, mode: 20, width: 296)
        #expect(origins[1] > 54 && origins[1] < 55, "three gaps of 10.7 points")
    }

    @Test func theWordNeedsRoomOnBothSidesOfTheCenteredLensButtons() {
        // The word decides: 12 points between it and the lens buttons, the same room mirrored after them.
        let wide = VideoLensRow.widthForWord(manual: 108, lenses: 148, flip: 0, mode: 44)
        #expect(wide == CGFloat(148 + 2 * 120))
        #expect(VideoLensRow.origins(manual: 108, lenses: 148, flip: 0, mode: 44, width: wide)[1] == 120)
        // The two buttons after the lens buttons decide: 12 points on each side of Switch Camera.
        let trailing = VideoLensRow.widthForWord(manual: 90, lenses: 148, flip: 44, mode: 44)
        #expect(trailing == CGFloat(148 + 2 * 112))
        #expect(VideoLensRow.origins(manual: 90, lenses: 148, flip: 44, mode: 44, width: trailing) == [0, 112, 272, 328])
    }

    @Test func theWordShowsOnTheWidestIPhonesOnly() {
        // Three rear lenses in a 148-point group and a 108-point "Manual"; the row is the
        // screen's width less 16 points each side.
        let needed = VideoLensRow.widthForWord(manual: 108, lenses: 148, flip: 44, mode: 44)
        for screen in [428, 430, 440] as [CGFloat] { #expect(screen - 32 >= needed, "\(screen)") }
        for screen in [375, 390, 393, 402] as [CGFloat] { #expect(screen - 32 < needed, "\(screen)") }
    }

    @Test func withoutLensButtonsTheWordNeedsRoomBeforeSwitchCameraOnly() {
        let needed = VideoLensRow.widthForWord(manual: 108, lenses: 0, flip: 44, mode: 44)
        #expect(needed == 216)
        let origins = VideoLensRow.origins(manual: 108, lenses: 0, flip: 44, mode: 44, width: needed)
        #expect(origins[2] - 108 == VideoLensRow.roomyGap)
    }

    @Test func aRowThatIsTooNarrowHasNoGaps() {
        #expect(VideoLensRow.origins(manual: 44, lenses: 200, flip: 44, mode: 44, width: 300) == [0, 44, 244, 288])
    }

    @Test func withoutLensButtonsSwitchCameraSitsBeforeThePhotoAndVideoButton() {
        // One rear lens: the lens buttons have no size (docs/design/one-rear-lens.md).
        let origins = VideoLensRow.origins(manual: 84, lenses: 0, flip: 44, mode: 44, width: 366)
        #expect(origins == [0, 183, 270, 322])
        #expect(origins[3] - (origins[2] + 44) == VideoLensRow.gapWithoutLenses)
        // No front camera: only the Photo and Video button at the end.
        #expect(VideoLensRow.origins(manual: 84, lenses: 0, flip: 0, mode: 44, width: 366) == [0, 183, 314, 322])
    }

    @Test func withoutLensButtonsARowThatIsTooNarrowHasNoGaps() {
        // Switch Camera 8 points before the last button would touch Manual Controls.
        #expect(VideoLensRow.origins(manual: 44, lenses: 0, flip: 44, mode: 44, width: 132) == [0, 44, 44, 88])
    }

    // MARK: - The record button

    @Test func theRecordButtonHasItsOwnNames() {
        #expect(VideoText.recordButtonName(.idle) == "Record")
        #expect(VideoText.recordButtonName(.starting) == "Stop Recording")
        #expect(VideoText.recordButtonName(.idle, isTimeLapse: true) == "Record time-lapse")
        #expect(VideoText.recordButtonName(.starting, isTimeLapse: true) == "Stop Recording")
        #expect(ShutterButton.name(for: .record(isTimeLapse: true)) != ShutterButton.name(for: .record(isTimeLapse: false)))
        #expect(ShutterButton.Face.record(isTimeLapse: false).records && ShutterButton.Face.stopRecording.records)
        #expect(!ShutterButton.Face.photo.records && !ShutterButton.Face.stop.records && !ShutterButton.Face.timer(seconds: 3).records)
        #expect(ShutterButton.name(for: .record(isTimeLapse: false)) != ShutterButton.name(for: .stopRecording))
        #expect(ShutterButton.name(for: .photo) == ShutterButton.name(for: .stop))
    }

    /// From the press that stops a recording until the video is saved, the button shows that it is
    /// being saved and has that name: iOS took 29 seconds to finish a file on a slow drive, and the app
    /// 48 more to save it (docs/TESTING.md, "Every ProRes codec on a device").
    @Test(arguments: [false, true]) func theRecordButtonShowsThatAVideoIsStillBeingSaved(isTimeLapse: Bool) {
        func face(_ state: RecordingState) -> ShutterButton.Face { .recording(state, isTimeLapse: isTimeLapse) }
        for state in [RecordingState.idle, .failed(.recordingFailed, nil)] { #expect(face(state) == .record(isTimeLapse: isTimeLapse)) }
        for state in [RecordingState.starting, .recording(since: .now), .paused(elapsed: .seconds(3))] {
            #expect(face(state) == .stopRecording)
        }
        for state in [RecordingState.stopping, .saving] { #expect(face(state) == .savingRecording(isSigning: false)) }
        #expect(ShutterButton.Face.savingRecording(isSigning: true).records)
        #expect(ShutterButton.name(for: .savingRecording(isSigning: false)) == Text(verbatim: "Saving video…"))
        #expect(ShutterButton.name(for: .savingRecording(isSigning: true)) == Text(verbatim: "Signing video…"))
    }

    // MARK: - The clock and the frame

    @Test func theClockCountsWholeSeconds() {
        let start = ContinuousClock.now
        let english = Locale(identifier: "en_US")
        let elapsed = RecordingClockTime.elapsed(since: start, now: start + .milliseconds(65_900))
        #expect(elapsed == .seconds(65))
        #expect(RecordingClockTime.shown(elapsed, locale: english) == "0:01:05")
        #expect(RecordingClockTime.spoken(elapsed, locale: english) == "1 minute, 5 seconds")
        #expect(RecordingClockTime.elapsed(since: start, now: start - .seconds(2)) == .zero)
    }

    @Test func theFrameIsWiderOnIPadAndWithIncreaseContrast() {
        #expect(RecordingFrame.width(isRegularSize: false, increaseContrast: false) == 4)
        #expect(RecordingFrame.width(isRegularSize: false, increaseContrast: true) == 6)
        #expect(RecordingFrame.width(isRegularSize: true, increaseContrast: false) == 6)
        #expect(RecordingFrame.width(isRegularSize: true, increaseContrast: true) == 8)
    }

    // MARK: - The format line

    @Test(arguments: [
        (VideoFormat.proResRAWHQ, "ProRes RAW HQ · 4K · 30 fps"), (.proResRAW, "ProRes RAW · 4K · 30 fps"),
        (.appleLog2ProRes, "Apple Log 2 · ProRes 422 HQ · 4K · 30 fps"), (.appleLog2ProResLT, "Apple Log 2 · ProRes 422 LT · 4K · 30 fps"),
        (.appleLogProRes422, "Apple Log · ProRes 422 · 4K · 30 fps"), (.appleLogProResLT, "Apple Log · ProRes 422 LT · 4K · 30 fps"),
        (.standardProRes, "ProRes 422 HQ · Processed · 4K · 30 fps"), (.standard, "HEVC · Processed · 4K · 30 fps"),
    ])
    func theLineNamesWhatIsRecorded(format: VideoFormat, line: String) throws {
        let plan = try #require(Self.plan(format))
        #expect(VideoText.formatLine(plan) == factLine(line))
        // Under the format status, which names the format, the line has the rest.
        #expect(VideoText.formatLine(plan, namesFormat: false) == factLine("4K · 30 fps"))
    }

    @Test(arguments: [
        (VideoStabilization.off, "30 fps", "Off"), (.standard, "30 fps · Stabilized: Standard", "Standard"),
        (.cinematic, "30 fps · Stabilized: Cinematic", "Cinematic"),
        (.cinematicExtended, "30 fps · Stabilized: Cinematic Extended", "Cinematic Extended"),
        (.cinematicExtendedEnhanced, "30 fps · Stabilized: Cinematic Extended Enhanced", "Cinematic Extended Enhanced"),
    ])
    func theLineNamesTheStabilization(level: VideoStabilization, end: String, name: String) throws {
        #expect(VideoText.formatLine(try #require(Self.plan(.standard, stabilization: level))).hasSuffix(factLine(end)))
        #expect(VideoText.name(of: level) == name)
    }

    @Test func theLineSaysTheSize() {
        #expect(VideoText.name(of: .openGate) == "Open Gate")
        #expect(VideoText.name(of: .hd1080) == "1080p")
    }

    /// Said right after the format: the viewfinder shows the corrected picture, the file isn't.
    @Test func theLineSaysThatLensDataIsKept() throws {
        let plan = try #require(Self.plan(.proResRAW))
        #expect(VideoText.formatLine(plan, keepsLensData: true).contains(VideoText.lensDataKept))
        #expect(!VideoText.formatLine(plan).contains(VideoText.lensDataKept))
    }

    /// While recording the line says what a photo taken now is saved as.
    @Test func theLineSaysThePhotosFormat() throws {
        let plan = try #require(Self.plan(.standard))
        for (format, name) in [
            (CaptureFormat.bayerRAW(pixelFormat: "bgg4"), "RAW"), (.processedFallback(.heif), "HEIF"), (.processedFallback(.jpeg), "JPEG"),
        ] {
            #expect(VideoText.photoFormatName(format) == name)
            #expect(VideoText.formatLine(plan, photo: format).hasSuffix(factLine(" · Photos\u{A0}\(name)")))
        }
        #expect(!VideoText.formatLine(plan).contains("Photos"))
        // A format an app adds to the package is named by its file, and never "RAW".
        for (container, name) in [(PhotoFormat.raw, "DNG"), (.heif, "HEIF"), (.jpeg, "JPEG")] {
            let added = try #require(AddedPhotoFormat(id: "example", container: container, mayMergeFrames: true))
            #expect(VideoText.photoFormatName(.added(added)) == name)
        }
    }

    /// The photo button is on the camera only during a recording the camera gives a photo beside.
    @Test func thePhotoButtonIsForARecording() throws {
        let heif = CaptureFormat.processedFallback(.heif)
        #expect(PhotoWhileRecordingButton.isShown(state: .recording(since: .now), photoFormat: heif))
        #expect(!PhotoWhileRecordingButton.isShown(state: .recording(since: .now), photoFormat: nil))
        #expect(!PhotoWhileRecordingButton.isShown(state: .idle, photoFormat: heif))
        #expect(!PhotoWhileRecordingButton.isShown(state: try Self.saved(.person), photoFormat: heif))
        #expect(PhotoWhileRecordingButton.isShown(state: .paused(elapsed: .seconds(3)), photoFormat: heif))
        #expect(!PhotoWhileRecordingButton.isShown(state: .paused(elapsed: .seconds(3)), photoFormat: nil))
    }

    // MARK: - Pause and resume

    /// A recording is recording or paused only between its start and its stop.
    @Test func aRecordingHasThreePhases() throws {
        #expect(RecordingPhase(.recording(since: .now)) == .recording)
        #expect(RecordingPhase(.paused(elapsed: .seconds(3))) == .paused)
        for state in [RecordingState.idle, .starting, .stopping, .saving, .failed(.saveFailed, nil), try Self.saved(.person)] {
            #expect(RecordingPhase(state) == .none)
        }
    }

    /// The button is named and drawn for what a press does, and sends that.
    @Test func thePauseButtonSaysWhatAPressDoes() {
        #expect(VideoText.pauseButtonName(isPaused: false) == "Pause Recording")
        #expect(VideoText.pauseButtonName(isPaused: true) == "Resume Recording")
        #expect(RecordingPauseButton.intent(isPaused: false) == .pauseRecording)
        #expect(RecordingPauseButton.intent(isPaused: true) == .resumeRecording)
        #expect(RecordingPauseButton.symbol(isPaused: false) != RecordingPauseButton.symbol(isPaused: true))
        for isPaused in [false, true] {
            #expect(UIImage(systemName: RecordingPauseButton.symbol(isPaused: isPaused)) != nil)
        }
    }

    /// The shutter stops a paused recording, as one that runs.
    @Test func theShutterStopsAPausedRecording() {
        #expect(VideoText.recordButtonName(.paused(elapsed: .seconds(3))) == "Stop Recording")
    }

    /// A pause is announced as a pause and not as the recording's end, and going on not as a start.
    @Test func eachPhaseIsAnnounced() {
        #expect(VideoText.announcement(from: .none, to: .recording, place: .device) == ExternalDriveText.started(.device))
        #expect(VideoText.announcement(from: .recording, to: .paused, place: .device) == "Recording paused")
        #expect(VideoText.announcement(from: .paused, to: .recording, place: .device) == "Recording resumed")
        #expect(VideoText.announcement(from: .paused, to: .none, place: .device) == VideoText.stopped)
        #expect(VideoText.announcement(from: .recording, to: .none, place: .device) == VideoText.stopped)
    }

    /// The clock says "PAUSED" beside the time or the timecode, which stand still.
    @Test func thePausedClockIsDrawn() {
        func size(_ state: RecordingState, _ timecode: MovieTimecode? = nil) -> CGSize {
            ImageRenderer(content: RecordingStatusView(state: state, timecode: timecode)).uiImage?.size ?? .zero
        }
        let timecode = MovieTimecode(frameNumber: 90, frameRate: 30)
        #expect(VideoText.paused == "PAUSED")
        #expect(size(.paused(elapsed: .seconds(3))).width > 0)
        #expect(size(.paused(elapsed: .seconds(3)), timecode).width > size(.paused(elapsed: .seconds(3))).width)
    }

    /// The notice of a recording that was paused too long says for how long, from the app's own limit.
    @Test func aRecordingPausedTooLongSaysHowLong() throws {
        let limit = TimingConfig.options.recordingPauseLimit
        let notice = try #require(RecordingNotice(try Self.saved(.pausedTooLong), pauseLimit: limit))
        #expect(notice.sentence == "It was paused for 5 minutes. What was recorded is saved.")
        #expect(VideoText.sentence(for: .pausedTooLong, pauseLimit: .seconds(90))?.contains("1 minute, 30 seconds") == true)
    }

    @Test func theLineEndsWithTheTimeLeft() throws {
        let english = Locale(identifier: "en_US")
        #expect(VideoText.timeLeft(2400, locale: english) == "40\u{A0}min\u{A0}left")
        #expect(VideoText.timeLeft(11_459, locale: english) == "3\u{A0}hr,\u{A0}10\u{A0}min\u{A0}left", "whole minutes, never rounded up")
        for seconds in [0, 59.9] {
            #expect(VideoText.timeLeft(seconds, locale: english) == "Less\u{A0}than\u{A0}1\u{A0}min\u{A0}left")
        }
        #expect(!VideoText.timeLeft(.infinity, locale: english).isEmpty)
        let plan = try #require(Self.plan(.appleLogProRes))
        #expect(VideoText.formatLine(plan, secondsLeft: 0).hasPrefix(factLine("Apple Log · ProRes 422 HQ · 4K · 30 fps · Less")))
    }

    /// In the bar above the picture of an iPhone held sideways the status has two lines: the LUT's name
    /// gives way, never the format. The other values are beside the sound meter (issue #425).
    @Test func theStatusLineNamesTheFormatAndTheLUT() throws {
        let plan = try #require(Self.plan(.standard))
        let format = VideoText.name(of: VideoFormat.standard)
        #expect(VideoText.statusLines(plan, style: "Warm") == [FactLine.joined([format, "Warm"]), format])
        // Nothing to leave out: one form.
        #expect(VideoText.statusLines(plan) == [format])
    }

    /// VoiceOver hears that the room is running out when the line says "Less than 1 min left", and
    /// not while the time left is longer or unknown.
    @Test func theLastMinuteIsAnnounced() {
        #expect(VideoText.isLastMinute(0))
        #expect(VideoText.isLastMinute(59.9))
        #expect(!VideoText.isLastMinute(60))
        #expect(!VideoText.isLastMinute(.infinity))
        #expect(!VideoText.isLastMinute(nil))
        #expect(VideoText.lastMinuteAnnouncement == "Less than 1 minute of recording left.")
    }

    /// A time-lapse is named first, with the rate its file plays at (V22).
    @Test func theLineStartsWithTheTimeLapse() throws {
        let english = Locale(identifier: "en_US")
        #expect(VideoText.name(of: TimeLapse(interval: 2, playbackRate: 25), locale: english) == "Time-lapse, 1 frame every 2 sec")
        #expect(VideoText.name(of: TimeLapse(interval: nil, playbackRate: 25)) == "Time-lapse, automatic interval")
        let plan = try #require(Self.plan(.appleLogProResLT, timeLapse: TimeLapse(interval: nil, playbackRate: 25)))
        #expect(VideoText.formatLine(plan) == factLine("Time-lapse, automatic interval · Apple Log · ProRes 422 LT · 4K · 25 fps"))
    }

    @Test func theTimeLapseRowSaysItsInterval() {
        var settings = VideoSettings.neutral
        let off = TimeLapseText.value(of: settings)
        settings.isTimeLapse = true
        #expect(TimeLapseText.value(of: settings) != off)
        #expect(TimeLapseText.value(of: settings) == Text(verbatim: TimeLapseText.interval(2)))
        #expect(TimeLapseText.name(ofInterval: nil) == "Automatic")
        #expect(TimeLapseText.interval(0.5, locale: Locale(identifier: "en_US")) == "0.5 sec")
    }

    /// Every interval offered is one the package keeps, and the first value is among them.
    @Test func theIntervalsAreThoseOfThePlan() {
        let intervals = TimeLapseText.intervals.flatMap(\.self)
        #expect(intervals == [0.5, 1, 2, 5, 10, 30, 60, nil])
        #expect(intervals.compactMap(\.self).allSatisfy(VideoSettings.timeLapseIntervalRange.contains))
        #expect(intervals.contains(VideoConfig.settings.timeLapseInterval))
    }

    // MARK: - Results

    @Test(arguments: RecordingError.allCases)
    func everyFailureHasABanner(error: RecordingError) throws {
        let notice = try #require(RecordingNotice(.failed(error, nil)))
        #expect(notice.severity == .failure)
        #expect(["Nothing Recorded", "Video Not Saved", "Recording Stopped"].contains(notice.title))
        #expect(!notice.sentence.isEmpty)
    }

    /// Full storage that ends a recording without a file that plays says so; before a recording
    /// it says only that there is no room.
    @Test func fullStorageSaysWhetherAVideoWasLost() {
        let lost = "Storage filled up while recording, and the video can't be played. Free up space to record."
        #expect(RecordingNotice(.failed(.storageFull, .storageFull))?.sentence == lost)
        #expect(RecordingNotice(.failed(.storageFull, nil))?.sentence == "Storage is full. Free up space to record.")
        #expect(VideoText.sentence(for: .recordingFailed, hasStarted: true) == VideoText.sentence(for: .recordingFailed))
    }

    @Test func aFailureThatHappensAfterRecordingSaysNotSaved() {
        for error in [
            RecordingError.metadataNotAllowed, .photosAccessDenied, .saveFailed, .recordingFailed, .savingUnavailable, .driveFull,
            .storageFull,
        ] {
            #expect(RecordingNotice(.failed(error, .cameraStopped))?.title == "Video Not Saved")
        }
        for error in [
            RecordingError.notRunning, .noFormat, .driveNotConnected, .driveAccessDenied, .storageFull, .driveFull, .startFailed,
            .formatRefused,
        ] {
            #expect(RecordingNotice(.failed(error, nil))?.title == "Nothing Recorded")
        }
        // A refused format says what the person can do; the format is theirs to change.
        #expect(
            VideoText.sentence(for: .formatRefused)
                == "The recording didn't start in this format. Choose another format, or record to an external drive.")
    }

    @Test func aRecordingThePersonStoppedNeedsNoBanner() throws {
        #expect(RecordingNotice(try Self.saved(.person)) == nil)
        #expect(RecordingNotice(try Self.saved(.person, .signed)) == nil)
        for state in [RecordingState.idle, .starting, .recording(since: .now), .paused(elapsed: .seconds(3)), .stopping, .saving] {
            #expect(RecordingNotice(state) == nil)
        }
        #expect(VideoText.saved(.off) == "Video saved.")
        #expect(VideoText.saved(.signed) == "Video saved and signed.")
    }

    @Test(arguments: [
        RecordingEnd.leftForeground, .interrupted(.inUseElsewhere), .tooHot, .storageFull, .driveDisconnected, .cameraStopped, .pausedTooLong,
    ])
    func aRecordingThatEndedByItselfSaysWhy(end: RecordingEnd) throws {
        let notice = try #require(RecordingNotice(try Self.saved(end)))
        #expect(notice.severity == .warning && notice.title == "Recording Stopped")
        #expect(notice.sentence.contains("What was recorded is"))
    }

    @Test func aMissingSignatureIsAlwaysSaid() throws {
        for signature in [RecordingSignature.failed, .noRoom] {
            let reason = try #require(VideoText.notSigned(signature))
            let alone = try #require(RecordingNotice(try Self.saved(.person, signature)))
            #expect(alone.title == "Video Saved, Not Signed" && alone.sentence == reason)
            let both = try #require(RecordingNotice(try Self.saved(.tooHot, signature)))
            #expect(both.title == "Recording Stopped" && both.sentence.hasSuffix(reason))
            #expect(both.sentence.hasPrefix("The device is too hot."))
            #expect(VideoText.saved(signature) == "Video saved.")
        }
        #expect(VideoText.notSigned(.off) == nil && VideoText.notSigned(.signed) == nil)
        #expect(VideoText.notSigned(.noRoom)?.hasSuffix("Free up space to sign the next one.") == true)
    }

    // MARK: - Saving and signing

    @Test func theSaveAndItsResultAreAnnouncedOnce() throws {
        #expect(VideoText.announcement(for: .saving) == "Saving video…")
        #expect(VideoText.announcement(for: try Self.saved(.person, .signed)) == "Video saved and signed.")
        #expect(VideoText.announcement(for: try Self.saved(.person, .failed)) == nil, "the banner says it")
        for state in [RecordingState.idle, .starting, .recording(since: .now), .paused(elapsed: .seconds(3)), .stopping, .failed(.saveFailed, nil)] {
            #expect(VideoText.announcement(for: state) == nil)
        }
    }

    /// While a video is finished, signed and saved only the shutter's spinner says so: the status draws
    /// nothing.
    @Test func onlyTheShutterShowsASave() throws {
        func size(_ state: RecordingState) -> CGSize {
            ImageRenderer(content: RecordingStatusView(state: state)).uiImage?.size ?? .zero
        }
        #expect(size(.recording(since: .now)).width > 0)
        for state in [RecordingState.stopping, .saving] {
            #expect(size(state) == .zero)
        }
        #expect(size(.idle) == .zero)
        // The button says in words what the spinner stands for, and a signature's step only while it saves.
        #expect(ShutterButton.Face.recording(.saving, saveStep: .signing(0.4), isTimeLapse: false) == .savingRecording(isSigning: true))
        #expect(ShutterButton.Face.recording(.stopping, saveStep: .signing(1), isTimeLapse: false) == .savingRecording(isSigning: false))
        #expect(VideoText.signingValue(.saving, .signing(0.4)) == Text(0.4, format: .percent.precision(.fractionLength(0))))
        #expect(VideoText.signingValue(.saving, .saving) == nil && VideoText.signingValue(.idle, .signing(0.4)) == nil)
        #expect(try size(Self.saved(.person)) == .zero)
    }

    @Test func aMissingTimecodeIsAlwaysSaid() throws {
        let alone = try #require(RecordingNotice(try Self.untimed(.person)))
        #expect(alone.title == "Video Saved Without Timecode" && alone.sentence == VideoText.noTimecode)
        #expect(alone.severity == .warning)
        let unsigned = try #require(RecordingNotice(try Self.untimed(.person, .failed)))
        #expect(unsigned.title == "Video Saved, Not Signed")
        #expect(unsigned.sentence == "\(try #require(VideoText.notSigned(.failed))) \(VideoText.noTimecode)")
        let stopped = try #require(RecordingNotice(try Self.untimed(.tooHot)))
        #expect(stopped.title == "Recording Stopped" && stopped.sentence.hasSuffix(VideoText.noTimecode))
    }

    // MARK: - LUTs

    /// Where the line is the status too, sideways, it names the LUT after the format's values.
    @Test func theLineNamesTheLUT() throws {
        let plan = try #require(Self.plan(.standard))
        #expect(VideoText.formatLine(plan, style: "Warm") == factLine("\(VideoText.formatLine(plan)) · Warm"))
    }

    /// The notice of a recording saved with this LUT, and this unmodified one.
    static func notice(
        _ style: RecordingStyle, _ unmodified: UnmodifiedRecording = .off, end: RecordingEnd = .person,
        signature: RecordingSignature = .off, droppedFrames: Int? = nil
    ) throws -> RecordingNotice? {
        RecordingNotice(
            .saved(
                SavedRecording(
                    duration: 3, byteCount: 10, plan: try #require(plan(.standard)), end: end, signature: signature, style: style,
                    unmodified: unmodified, droppedFrames: droppedFrames)))
    }

    @Test func aMissingLUTIsAlwaysSaid() throws {
        #expect(try Self.notice(.applied(name: "Warm")) == nil)
        #expect(try Self.notice(.applied(name: "Warm"), .saved(.off)) == nil)
        let reason = try #require(VideoText.notStyled(.failed))
        let alone = try #require(try Self.notice(.failed))
        #expect(alone.title == "Video Saved Without the LUT" && alone.sentence == reason && alone.severity == .warning)
        let unsigned = try #require(try Self.notice(.failed, signature: .failed))
        #expect(unsigned.title == "Video Saved, Not Signed" && unsigned.sentence.hasSuffix(reason))
        let stopped = try #require(try Self.notice(.failed, end: .tooHot))
        #expect(stopped.title == "Recording Stopped" && stopped.sentence.hasSuffix(reason))
    }

    /// The unmodified video that is missing, or alone unsigned, is said too.
    @Test func aMissingUnmodifiedVideoIsAlwaysSaid() throws {
        let lost = try #require(try Self.notice(.applied(name: "Warm"), .failed))
        #expect(lost.title == "Unmodified Video Not Saved" && lost.sentence == VideoText.unmodifiedNotSaved)
        let unsigned = try #require(try Self.notice(.applied(name: "Warm"), .saved(.noRoom), signature: .signed))
        #expect(unsigned.title == "Video Saved, Not Signed" && unsigned.sentence == "The unmodified video isn't signed.")
        let both = try #require(try Self.notice(.applied(name: "Warm"), .saved(.failed), signature: .failed))
        #expect(both.sentence == VideoText.notSigned(.failed), "said once for both")
    }

    /// Dropped frames are said, and nothing is when there are none or the app couldn't tell.
    @Test func droppedFramesAreSaidOnlyWhenFound() throws {
        #expect(try Self.notice(.off, droppedFrames: nil) == nil)
        #expect(try Self.notice(.off, droppedFrames: 0) == nil)
        let one = try #require(try Self.notice(.off, droppedFrames: 1))
        #expect(one.title == "Video Saved With Dropped Frames" && one.severity == .warning)
        #expect(one.sentence == "1 frame is missing from this video.")
        let several = try #require(try Self.notice(.off, .failed, droppedFrames: 12))
        #expect(several.title == "Unmodified Video Not Saved")
        #expect(several.sentence.hasSuffix(" 12 frames are missing from this video."))
        let unsigned = try #require(try Self.notice(.off, signature: .failed, droppedFrames: 12))
        #expect(unsigned.title == "Video Saved, Not Signed", "a missing signature comes first")
        #expect(unsigned.sentence.hasSuffix(" 12 frames are missing from this video."))
        let both = try #require(try Self.notice(.applied(name: "Warm"), .saved(.off), droppedFrames: 12))
        #expect(both.sentence == "12 frames are missing from this video.")
        let stopped = try #require(try Self.notice(.off, end: .tooHot, droppedFrames: 12))
        #expect(stopped.title == "Recording Stopped" && stopped.sentence.hasSuffix(" 12 frames are missing from this video."))
    }

    @Test func anUnevenTimeLapseIsAlwaysSaid() throws {
        func notice(_ end: RecordingEnd, missesTimecode: Bool = false) throws -> RecordingNotice {
            let plan = try #require(Self.plan(.standard, timeLapse: TimeLapse(interval: nil, playbackRate: 30)))
            return try #require(
                RecordingNotice(
                    .saved(
                        SavedRecording(
                            duration: 3, byteCount: 10, plan: plan, end: end, signature: .off, isMissingTimecode: missesTimecode,
                            isUnevenlySpaced: true))))
        }
        let alone = try notice(.person)
        #expect(alone.title == "Time-lapse Saved Unevenly Spaced" && alone.sentence == VideoText.unevenTimeLapse)
        let untimed = try notice(.person, missesTimecode: true)
        #expect(untimed.title == alone.title && untimed.sentence == "\(VideoText.unevenTimeLapse) \(VideoText.noTimecode)")
        #expect(try notice(.tooHot).title == "Recording Stopped")
    }

    @Test(arguments: [(.fps23_98, "23.98 fps", "23,98 fps"), (.fps29_97, "29.97 fps", "29,97 fps"), (.fps59_94, "59.94 fps", "59,94 fps")] as [(VideoFrameRate, String, String)])
    func aBroadcastRateHasTwoDecimals(rate: VideoFrameRate, english: String, german: String) {
        #expect(VideoText.frameRate(rate, locale: Locale(identifier: "en_US")) == english)
        #expect(VideoText.frameRate(rate, locale: Locale(identifier: "de_DE")) == german)
        #expect(VideoText.frameRate(VideoFrameRate(30)) == "30 fps")
    }

    // MARK: - Timecode and clip names

    @Test func aTimecodeIsReadInWords() {
        let english = Locale(identifier: "en_US")
        let timecode = MovieTimecode(frameNumber: 65 * 30 + 7, frameRate: 30)
        #expect(VideoTimecodeText.spoken(timecode, locale: english) == "1 minute, 5 seconds, frame 7")
        // Drop-frame timecode is read as it is shown: 00:01:00;02.
        let dropFrame = MovieTimecode(frameNumber: 1800, frameRate: .fps29_97)
        #expect(VideoTimecodeText.spoken(dropFrame, locale: english) == "1 minute, frame 2")
    }

    @Test func eachTimecodeSourceHasAName() {
        #expect(
            VideoSettings.TimecodeSource.allCases.map(VideoTimecodeText.name(of:)) == ["Time of Day", "From Zero", "Record Run", "MIDI Timecode"])
    }
}
