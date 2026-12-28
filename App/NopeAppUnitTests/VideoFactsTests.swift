import Foundation
import SwiftUI
import Testing

@testable import NopeCore
@testable import NopeUI

/// What a saved video says of itself in Last Photo, its viewer and What's in This Video (issue #22;
/// docs/design/release-1.3-ux.md, section 7).
@MainActor
struct VideoFactsTests {
    static let locale = Locale(identifier: "en_US")
    static let start = Date(timeIntervalSince1970: 1_800_000_000)
    static let drive = ExternalDrive(id: "ssd", name: "T7 Shield", freeBytes: 1)

    static func plan(_ format: VideoFormat = .appleLogProRes422, rate: VideoFrameRate = 30, _ change: (inout VideoSettings) -> Void = { _ in }) throws -> VideoPlan {
        var settings = VideoSettings()
        settings.format = format
        settings.frameRate = rate
        change(&settings)
        let option = VideoFormatOption(
            format: format, resolution: .uhd4K, dimensions: PhotoDimensions(width: 3840, height: 2160), frameRates: [24, 30, 120, 240],
            stabilization: [.standard: [24, 30, 120, 240]])
        return try #require(
            VideoPlan(
                settings: settings, options: [option],
                app: VideoOptions(offeredFormats: Set(VideoFormat.allCases), preferredFormats: [], hevcDataRate: .system,
                clipNames: ClipNamePattern(reelDigits: 3, takePrefix: "T", goodTakeSuffix: "_G")), hasDrive: true,
                microphoneIsAllowed: true))
    }

    static func recording(
        _ plan: VideoPlan, seconds: Double = 12.6, signature: RecordingSignature = .off, place: SavedRecordingPlace = .photos,
        contents: RecordingContents? = nil,
        style: RecordingStyle = .off, unmodified: UnmodifiedRecording = .off, droppedFrames: Int? = nil,
        droppedFramesFile: RecordingFile? = nil
    ) -> SavedRecording {
        SavedRecording(
            duration: seconds, byteCount: 120_000_000, plan: plan, end: .person, signature: signature, style: style,
            unmodified: unmodified, droppedFrames: droppedFrames, droppedFramesFile: droppedFramesFile, place: place, contents: contents)
    }

    static func details(
        sound: VideoDetails.Sound? = VideoDetails.Sound(channelCount: 2, sampleRate: 48_000, codec: "lpcm"), timecode: MovieTimecode? = nil,
        camera: String? = nil, lens: String? = nil, entries: [VideoDetails.Entry] = [], microphone: VideoDetails.MicrophoneUse? = nil
    ) -> VideoDetails {
        VideoDetails(
            startedAt: start, sound: sound, timecode: timecode, camera: camera, lensModel: lens, items: [], entries: entries,
            microphone: microphone)
    }

    @Test func aLengthReadsLikeAClock() {
        #expect(VideoFacts.length(12.6, locale: Self.locale) == "0:12")
        #expect(VideoFacts.length(3723, locale: Self.locale) == "1:02:03")
        for odd in [Double.nan, -.infinity, .infinity, -4] { #expect(VideoFacts.duration(odd) == .zero, "\(odd)") }
        #expect(VideoFacts.duration(1e30) == .seconds(1_000_000_000))
    }

    @Test func thePictureNamesItsCurveOnlyForLog() throws {
        let log = VideoFacts.picture(Self.recording(try Self.plan()))
        #expect(log.map(\.id) == [.resolution, .frameRate, .curve])
        #expect(log.map(\.value) == [factLine("4K · 3840 × 2160 pixels"), "30 fps", "Apple Log"])
        #expect(VideoFacts.picture(Self.recording(try Self.plan(.standard))).map(\.id) == [.resolution, .frameRate])
    }

    /// The LUT is named only when the file has it; the result says when it doesn't.
    @Test func aLUTIsNamedWhereItIsInThePicture() throws {
        let plan = try Self.plan(.standard)
        #expect(VideoFacts.picture(Self.recording(plan, style: .applied(name: "Warm"))).last?.id == .style)
        #expect(VideoFacts.picture(Self.recording(plan, style: .applied(name: "Warm"))).last?.value == "Warm")
        #expect(VideoFacts.picture(Self.recording(plan, style: .failed)).map(\.id) == [.resolution, .frameRate])
        let result = VideoFacts.result(Self.recording(plan, style: .failed))
        #expect(result == "Video saved. \(try #require(VideoText.notStyled(.failed)))")
    }

    /// Dropped frames have a row and a sentence only when some were found: "none" and "couldn't tell"
    /// look the same, and nothing is claimed for either.
    @Test func droppedFramesAreShownOnlyWhenFound() throws {
        let plan = try Self.plan(.standard)
        for count in [nil, 0] {
            let recording = Self.recording(plan, droppedFrames: count)
            #expect(VideoFacts.picture(recording).map(\.id) == [.resolution, .frameRate])
            #expect(VideoFacts.result(recording) == "Video saved.")
            #expect(VideoDetailsText.pictureNotes(recording).isEmpty)
        }
        let one = Self.recording(plan, droppedFrames: 3)
        #expect(VideoFacts.picture(one).last == VideoFact(.droppedFrames, "3"))
        #expect(VideoFacts.result(one) == "Video saved. \(try #require(VideoText.droppedFrames(one)))")
        #expect(VideoDetailsText.pictureNotes(one) == [VideoDetailsText.missingFramesNote])
        let two = Self.recording(
            plan, style: .applied(name: "Warm"), unmodified: .saved(.off), droppedFrames: 3, droppedFramesFile: .unmodified)
        #expect(VideoFacts.picture(two).map(\.id) == [.resolution, .frameRate, .droppedFrames, .style])
        #expect(VideoFacts.picture(two)[2].value == "3")
        #expect(
            VideoDetailsText.pictureNotes(two) == [VideoDetailsText.missingFramesNote, VideoDetailsText.missingFramesNote(for: .unmodified)])
        #expect(VideoDetailsText.missingFramesNote(for: .recording) != VideoDetailsText.missingFramesNote(for: .unmodified))
    }

    @Test func onlyAHighFrameRateSaysThatItPlaysAsRecorded() throws {
        func plays(_ plan: VideoPlan, marked value: String?) -> Bool {
            let entry = VideoDetails.Entry(
                id: 0, name: "com.apple.quicktime.full-frame-rate-playback-intent", place: .metadata, value: value, control: .alwaysSaved)
            let contents = RecordingContents(preview: nil, thumbnail: nil, details: Self.details(entries: [entry]))
            return VideoFacts.playsAtRecordedSpeed(Self.recording(plan, contents: contents))
        }
        #expect(plays(try Self.plan(rate: 120), marked: "1"))
        #expect(plays(try Self.plan(rate: 240), marked: "1"))
        #expect(!plays(try Self.plan(rate: 240), marked: "0"), "marked as slow motion")
        #expect(!plays(try Self.plan(rate: 30), marked: "1"))
        #expect(!plays(try Self.plan(rate: 120) { $0.timeLapseInterval = 2; $0.isTimeLapse = true }, marked: "1"))
        #expect(!VideoFacts.playsAtRecordedSpeed(Self.recording(try Self.plan(rate: 120))), "not read back")
    }

    @Test func theSoundHasTheKindOfMicrophoneAndNeverMoreThanIsKnown() {
        #expect(VideoFacts.sound(Self.details(sound: nil)).isEmpty)
        let unknown = VideoFacts.sound(Self.details(), locale: Self.locale)
        #expect(unknown == [VideoFact(.soundFormat, "Linear PCM"), VideoFact(.channels, "Stereo"), VideoFact(.sampleRate, "48 kHz")])
        let fixed = VideoFacts.sound(
            Self.details(sound: .init(channelCount: 1, sampleRate: 44_100, codec: "mp4a"), microphone: .init(kind: .bluetooth, inputGain: nil)),
            locale: Self.locale)
        #expect(fixed.map(\.value) == ["AAC", "Mono", "44.1 kHz", "Bluetooth"])
        let gain = VideoFacts.sound(Self.details(microphone: .init(kind: .wired, inputGain: 0.5)), locale: Self.locale)
        #expect(gain.map(\.value) == ["Linear PCM", "Stereo", "48 kHz", "Wired", "50%"])
        #expect(VideoFacts.name(of: .builtIn) == "Built-in")
        #expect(VideoFacts.channels(4) == "4")
        #expect(VideoFacts.soundFormat(.init(channelCount: 1, sampleRate: 48_000, codec: "alac")) == "Apple Lossless")
        // A format the app has no name for keeps the file's.
        #expect(VideoFacts.soundFormat(.init(channelCount: 1, sampleRate: 48_000, codec: "ac-3")) == "ac-3")
    }

    @Test func namesAreShownOnlyWhileTheFileHoldsThem() {
        #expect(VideoFacts.lensAndCamera(Self.details()).isEmpty)
        #expect(
            VideoFacts.lensAndCamera(Self.details(camera: "Apple iPhone", lens: "Main Camera"))
                == [VideoFact(.lens, "Main Camera"), VideoFact(.camera, "Apple iPhone")])
    }

    @Test func theFileSaysWhereItIs() throws {
        let plan = try Self.plan()
        let photos = VideoFacts.file(Self.recording(plan))
        #expect(photos.map(\.id) == [.size, .savedTo] && photos.last?.value == "Photos")
        #expect(VideoFacts.place(of: Self.recording(plan)) == nil)
        let onDrive = Self.recording(plan, place: .drive(Self.drive, fileName: "Kitchen_T3.mov", clipName: nil))
        #expect(VideoFacts.file(onDrive).map(\.id) == [.size, .savedTo, .fileName])
        #expect(VideoFacts.file(onDrive).suffix(2).map(\.value) == ["T7 Shield", "Kitchen_T3.mov"])
        #expect(VideoFacts.place(of: onDrive) == "On T7 Shield")
    }

    @Test func timingHasNoStopForATimeLapse() throws {
        let timecode = MovieTimecode(frameNumber: 90, frameRate: 30)
        let normal = VideoFacts.timing(Self.recording(try Self.plan()), Self.details(timecode: timecode), locale: Self.locale)
        #expect(normal.map(\.id) == [.started, .stopped, .timecode])
        #expect(normal[0].value != normal[1].value)
        #expect(normal[2].value == timecode.text && normal[2].spokenValue == VideoTimecodeText.spoken(timecode, locale: Self.locale))
        let lapse = try Self.plan { $0.timeLapseInterval = 2; $0.isTimeLapse = true }
        #expect(VideoFacts.timing(Self.recording(lapse), Self.details(), locale: Self.locale).map(\.id) == [.started])
    }

    /// A video with a pause in it says so, and its stop is the time it stopped, not the start plus the
    /// length of the file.
    @Test func aPausedVideoSaysSo() throws {
        let timecode = MovieTimecode(frameNumber: 90, frameRate: 30)
        var plan = try Self.plan()
        #expect(VideoDetailsText.timingNotes(Self.recording(plan), Self.details()).isEmpty)
        #expect(VideoDetailsText.timingNotes(Self.recording(plan), Self.details(timecode: timecode)).count == 1)
        plan.timePaused = .seconds(20)
        #expect(VideoDetailsText.timingNotes(Self.recording(plan), Self.details()) == [VideoDetailsText.paused])
        #expect(VideoDetailsText.timingNotes(Self.recording(plan), Self.details(timecode: timecode)).count == 2)
        let paused = VideoFacts.timing(Self.recording(plan, seconds: 10), Self.details(), locale: Self.locale)
        let unbroken = VideoFacts.timing(Self.recording(try Self.plan(), seconds: 30), Self.details(), locale: Self.locale)
        #expect(paused == unbroken)
    }

    @Test func aResultSaysThatTheVideoIsSavedAndWhyItIsNotSigned() throws {
        let plan = try Self.plan()
        #expect(VideoFacts.result(Self.recording(plan, signature: .signed)) == "Video saved and signed.")
        #expect(VideoFacts.result(Self.recording(plan)) == "Video saved.")
        #expect(
            VideoFacts.result(Self.recording(plan, signature: .failed))
                == "Video saved. The video isn't signed: the signature couldn't be created.")
        #expect(CaptureMessages.message(forSaved: [SavedPhoto(video: Self.recording(plan))]) == "Video saved.")
    }

    @Test func theSearchDoesntGiveAHiddenLocationAway() {
        let entries = [
            VideoDetails.Entry(id: 0, name: "com.apple.quicktime.location.ISO6709", place: .metadata, value: "+27.5", control: .setting(.location)),
            VideoDetails.Entry(id: 1, name: "vide/hvc1", place: .tracks, value: "HEVC", control: .alwaysSaved),
            VideoDetails.Entry(id: 2, name: "moov", place: .fileStructure, value: nil, control: .alwaysSaved),
        ]
        func found(_ query: String, _ revealed: Bool = false) -> [Int] {
            VideoFacts.matching(entries, query: query, revealed: revealed).map(\.id)
        }
        #expect(found(" ") == [0, 1, 2])
        #expect(found("LOCATION") == [0])
        #expect(found("27.5").isEmpty)
        #expect(found("27.5", true) == [0])
        #expect(found("hevc") == [1])
        #expect(found("nothing").isEmpty)
    }

    // MARK: - The viewer

    static func session(_ id: Int, _ recording: SavedRecording, preview: PhotoPreview? = PhotoViewerTests.preview) -> SessionPhoto {
        SessionPhoto(
            id: id, photo: SavedPhoto(video: recording), lens: PhotoViewerTests.wide, takenAt: start, preview: preview,
            previewWasReleased: preview == nil)
    }

    @Test func theViewerNamesAVideoItsFormatAndItsLength() throws {
        let plan = try Self.plan()
        let video = Self.session(1, Self.recording(plan, signature: .signed))
        let time = PhotoViewerFacts.time(Self.start)
        #expect(PhotoViewerFacts.formatNames(of: video.photo) == factLine("Apple Log · ProRes 422"))
        #expect(PhotoViewerFacts.label(of: 1, in: [video], isVideo: true) == "Video")
        #expect(PhotoViewerFacts.columnFactLines(of: video, in: [video]) == [factLine("Video · \(VideoFacts.length(12.6))"), "1×", time])
        let photos = [PhotoViewerTests.photo(0), video]
        #expect(PhotoViewerFacts.spokenLabel(of: video, in: photos) == "Video 2 of 2")
        #expect(PhotoViewerFacts.caption(of: video, in: photos) == factLine("2 of 2 · Video · \(VideoFacts.length(12.6)) · 1× · \(time)"))
        #expect(PhotoViewerFacts.factsValue(of: video).contains(factLine("Apple Log · ProRes 422, ")))
        #expect(PhotoViewerFacts.factsValue(of: video).contains("Signed"))
        #expect(PhotoViewerFacts.factsValue(of: Self.session(1, Self.recording(plan))).contains("Not signed"))
    }

    /// Where to play a video is on the picture's lower edge, and under the whole picture at the
    /// accessibility text sizes, where the note is taller than the picture's lower half.
    @Test(arguments: [DynamicTypeSize.large, .accessibility1, .accessibility5])
    func theNoteLeavesThePictureClearAtTheAccessibilityTextSizes(textSize: DynamicTypeSize) async throws {
        // The saver has the app's limits, so the session keeps the preview.
        let app = NopeConfiguration.app
        let saver = PhotoSaver(
            developer: GatedCopier(), signer: nil, reader: EmptyReader(), library: NoLibrary(), appVersion: "1.3.0", softwareName: TestBrand.softwareName,
            shareStaging: NoStaging(), metadataPolicy: app.metadataPolicy, metadataText: app.metadataText, dngPreview: app.dngPreview, viewer: app.viewer)
        let model = CameraModel(
            driveOptions: DriveConfig.options, timingOptions: TimingConfig.options,
            backend: SimulatedCaptureBackend(permission: .authorized, capturePreference: .bayerRAWWhereAvailable), saver: saver)
        model.keepInSession(
            (SavedPhoto(video: Self.recording(try Self.plan())), PhotoViewerTests.preview), lens: PhotoViewerTests.wide, takenAt: Self.start)
        let (probe, window) = await PhotoViewerTests.hostViewer(model, in: CGSize(width: 402, height: 874), textSize: textSize)
        defer { window.isHidden = true }
        let picture = try #require(probe.frames["photo"])
        let note = try #require(probe.frames["note.video"])
        #expect(picture.height >= NopeSize.scrollingPicture - 0.5)
        if textSize.isAccessibilitySize {
            #expect(note.minY >= picture.maxY - 0.5, "\(textSize): \(note) covers \(picture)")
        } else {
            #expect(picture.insetBy(dx: -0.5, dy: -0.5).contains(note), "\(textSize): \(note) in \(picture)")
        }
    }

    /// A video is played in Photos and never shared from the app, which keeps no copy of it.
    @Test func theViewerSaysWhereToPlayAVideo() throws {
        let plan = try Self.plan()
        let video = Self.session(1, Self.recording(plan))
        #expect(PhotoViewerFacts.spokenValue(of: video, isZoomed: false) == "Video saved. " + VideoDetailsText.playInPhotos)
        #expect(PhotoViewerFacts.spokenValue(of: video, isZoomed: true) == "Video saved. Zoomed in. " + VideoDetailsText.playInPhotos)
        let released = Self.session(1, Self.recording(plan), preview: nil)
        #expect(PhotoViewerFacts.spokenValue(of: released, isZoomed: true) == "Video saved. " + VideoDetailsText.playInPhotos)
        let onDrive = Self.session(1, Self.recording(plan, place: .drive(Self.drive, fileName: "a.mov", clipName: nil)))
        #expect(PhotoViewerFacts.spokenValue(of: onDrive, isZoomed: false) == "Video saved to T7 Shield. On T7 Shield.")
        #expect(!PhotoViewerFacts.showsShareNote(of: video, canShare: true, holdsFiles: false, showsFailure: false))
    }

    /// The approved words (texts 76 to 85; docs/design/release-1.3-ux.md, section 7).
    @Test func theApprovedWordsAreInTheApp() throws {
        #expect(VideoDetailsText.playInPhotos == "Play it in Photos. The app keeps no copy of the video.")
        let zero = VideoDetailsText.explanation(of: MovieTimecode(frameNumber: 0, frameRate: 30), countsRecordRun: false)
        let timeOfDay = VideoDetailsText.explanation(of: MovieTimecode(frameNumber: 1, frameRate: 30), countsRecordRun: false)
        #expect(zero != timeOfDay)
    }

    /// Record Run's timecode is never called the time of day, and its first one is zero like any other.
    @Test func recordRunHasASentenceOfItsOwn() {
        let zero = MovieTimecode(frameNumber: 0, frameRate: 30), later = MovieTimecode(frameNumber: 1, frameRate: 30)
        let words = VideoDetailsText.explanation(of: later, countsRecordRun: true)
        #expect(words != VideoDetailsText.explanation(of: later, countsRecordRun: false))
        #expect(words != VideoDetailsText.explanation(of: zero, countsRecordRun: true))
        #expect(
            VideoDetailsText.explanation(of: zero, countsRecordRun: true)
                == VideoDetailsText.explanation(of: zero, countsRecordRun: false))
    }
}
