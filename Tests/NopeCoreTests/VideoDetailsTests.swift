import Foundation
import Testing

@testable @_spi(NopeInternals) import NopeCore

/// What's in This Video's facts, read back from the file (issue #22).
struct VideoDetailsTests {
    typealias B = MovieBuilder
    typealias Plans = MovieMetadataPlanTests

    /// Every key iOS or the app may write for the details below.
    static let all: [(String, String?)] = [
        ("com.apple.quicktime.location.ISO6709", "+27.59160+086.56400+8850.000/"),
        ("com.apple.quicktime.creationdate", "2026-12-23T14:03:07-0500"), ("com.apple.quicktime.make", "Apple"),
        ("com.apple.quicktime.model", "iPhone 18 Pro"), ("com.apple.quicktime.software", "Example 1.3.0 (27.2)"),
        ("com.apple.quicktime.author", "Ann"), ("com.apple.quicktime.camera.lens_model", "Main Camera"),
        ("org.smpte.rdd18.camera.isosensitivity", nil),
    ]

    static func details(
        _ items: [(String, String?)] = [], on: Set<MetadataItem> = [], options: MovieMetadataOptions = Plans.options(),
        _ more: [UInt8] = [], timecode: MovieTimecode? = nil, hasTimecode: Bool = true
    ) -> VideoDetails {
        var plan = Plans.plan(on, options: options)
        plan.timecode = timecode
        let bytes = B.movie(B.header("mvhd"), B.picture, B.sound, items.isEmpty ? [] : B.metadata(items), more)
        return VideoDetails(MovieReaderTests.read(bytes), plan: plan, hasTimecode: hasTimecode)
    }

    static func receipt(_ item: MetadataItem, in details: VideoDetails) -> PhotoDetails.ItemReceipt? {
        details.items.first { $0.item == item }
    }

    @Test func aFileWithNothingOptionalSaysSo() {
        let details = Self.details()
        #expect(details.startedAt == Plans.date)
        #expect(details.camera == nil && details.lensModel == nil && details.timecode == nil && details.microphone == nil)
        // The details a video can hold, in the order Settings lists them; the name isn't offered.
        #expect(
            details.items.map(\.item) == [
                .location, .dateAndTime, .timeZone, .cameraMakeAndModel, .lensMakeAndModel, .exposureSettings,
                .systemVersion, .nameAndCopyright, .appNameAndVersion,
            ])
        #expect(details.items.allSatisfy { $0.state == .removed && $0.value == nil })
        #expect(!details.entries.contains { $0.place == .metadata || $0.place == .contentCredentials })
    }

    @Test func writtenDetailsShowTheirValues() {
        let details = Self.details(Self.all, on: Set(MetadataItem.allCases))
        #expect(details.camera == "Apple iPhone 18 Pro" && details.lensModel == "Main Camera")
        #expect(details.items.allSatisfy { $0.state == .written })
        let values: [MetadataItem: PhotoDetails.ItemValue?] = [
            .location: .location(Plans.place), .dateAndTime: .date(Plans.date), .timeZone: .text("-0500"),
            .cameraMakeAndModel: .text("Apple iPhone 18 Pro"), .lensMakeAndModel: .text("Main Camera"),
            .exposureSettings: nil, .systemVersion: .text("27.2"),
            .appNameAndVersion: .text("Example 1.3.0 (27.2)"), .nameAndCopyright: nil,
        ]
        #expect(details.items.count == values.count)
        for receipt in details.items { #expect(receipt.value == values[receipt.item] ?? nil, "\(receipt.item)") }
    }

    /// A switch that is on for something the file doesn't hold says that there was nothing to write.
    @Test func aDetailThatIsOnAndMissingHadNothingToWrite() {
        let missing = Self.details(on: [.location, .dateAndTime, .timeZone])
        #expect(Self.receipt(.location, in: missing)?.state == .nothingToWrite)
        #expect(Self.receipt(.timeZone, in: missing)?.state == .nothingToWrite)
        // The two details that share a text: only the one that has a part in it was written.
        let software = [("com.apple.quicktime.software", String?.some("27.2"))]
        let system = Self.details(software, on: [.systemVersion, .appNameAndVersion], options: Plans.options(name: ""))
        #expect(Self.receipt(.systemVersion, in: system)?.state == .written)
        #expect(Self.receipt(.appNameAndVersion, in: system)?.state == .nothingToWrite)
        let app = Self.details(software, on: [.systemVersion, .appNameAndVersion], options: Plans.options(system: ""))
        #expect(Self.receipt(.systemVersion, in: app)?.state == .nothingToWrite)
        #expect(Self.receipt(.appNameAndVersion, in: app)?.state == .written)
    }

    @Test func aDetailWithoutAFieldIsLeftOut() {
        let options = MovieMetadataOptions(
            policy: MovieMetadataPolicy(fields: [.location]), softwareName: "", appVersion: "", systemVersion: "",
            timecodeWithoutDate: .omitted)
        #expect(Self.details(options: options).items.map(\.item) == [.location])
    }

    @Test func everythingInTheFileIsListedOnce() throws {
        let details = Self.details(Self.all + [("com.example.other", "x")], on: Set(MetadataItem.allCases))
        let metadata = details.entries.filter { $0.place == .metadata }
        // The reader lists an item without text after the others.
        #expect(metadata.map(\.name) == Self.all.dropLast().map(\.0) + ["mdta:com.example.other", "org.smpte.rdd18.camera.isosensitivity"])
        #expect(metadata.map(\.value) == Self.all.dropLast().map(\.1) + ["x", nil])
        #expect(metadata.first?.control == .setting(.location) && metadata[7].control == .notRecognized)
        #expect(metadata[4].control == .setting(.systemVersion))
        // Only a location is hidden until asked for.
        #expect(details.entries.filter(\.hidesValue).map(\.name) == ["com.apple.quicktime.location.ISO6709"])
        let tracks = details.entries.filter { $0.place == .tracks }
        #expect(tracks.map(\.name) == ["vide/hvc1", "vide/hvc1/hvcC", "vide/hvc1/colr", "soun/lpcm", "soun/lpcm/chan"])
        #expect(tracks.map(\.value) == ["HEVC", nil, nil, nil, nil] && tracks.allSatisfy { $0.control == .alwaysSaved })
        let boxes = details.entries.filter { $0.place == .fileStructure }
        #expect(boxes.first?.name == "ftyp" && boxes.filter { $0.name == "moov/trak" }.count == 1)
        #expect(boxes.first?.value == "qt  ")
        #expect(boxes.dropFirst().allSatisfy { $0.value == nil })
        #expect(boxes.allSatisfy { $0.control == .alwaysSaved || $0.name.hasPrefix("moov/meta") })
        #expect(details.entries.map(\.id) == Array(details.entries.indices))
    }

    /// A codec's own values are always saved; a header's time follows the date's switch.
    @Test func whatControlsAnEntry() {
        let proRes = Self.details([("com.apple.proresraw.whitebalance.bycct.colormatrices", "m")])
        #expect(proRes.entries.first?.control == .alwaysSaved)
        let dated = VideoDetails(
            MovieReaderTests.read(B.movie(B.header("mvhd", created: 5), B.picture)), plan: Plans.plan([]), hasTimecode: false)
        #expect(dated.entries.first { $0.name == "moov/mvhd" }?.control == .setting(.dateAndTime))
        #expect(dated.sound == nil)
    }

    @Test func theTimecodeIsShownOnlyWhereTheFileHasIt() {
        let timecode = MovieTimecode(frameNumber: 90, frameRate: 30)
        #expect(Self.details(timecode: timecode).timecode == timecode)
        #expect(Self.details(timecode: timecode, hasTimecode: false).timecode == nil)
    }

    /// Whether it goes on from the recording before is said of a timecode the file has only.
    @Test func recordRunIsSaidOfTheTimecode() {
        var plan = Plans.plan([])
        plan.timecode = MovieTimecode(frameNumber: 90, frameRate: 30)
        let inventory = MovieReaderTests.read(B.clean)
        #expect(!VideoDetails(inventory, plan: plan, hasTimecode: true).countsRecordRun)
        plan.countsRecordRun = true
        #expect(VideoDetails(inventory, plan: plan, hasTimecode: true).countsRecordRun)
        #expect(!VideoDetails(inventory, plan: plan, hasTimecode: false).countsRecordRun)
    }

    // MARK: - Sound

    /// A sound entry of a version with these channels and rate, where that version keeps them.
    static func sound(version: Int, channels: Int, rate: Double) -> VideoDetails.Sound? {
        var fixed = [UInt8](repeating: 0, count: [0: 28, 1: 44, 2: 64][version] ?? 28)
        fixed[9] = UInt8(version)
        if version == 2 {
            fixed.replaceSubrange(32..<40, with: (0..<8).map { UInt8(truncatingIfNeeded: rate.bitPattern >> (56 - 8 * $0)) })
            fixed.replaceSubrange(40..<44, with: B.be(channels, 4))
        } else {
            fixed.replaceSubrange(16..<18, with: B.be(channels, 2))
            fixed.replaceSubrange(24..<28, with: B.be(Int(rate * 65_536), 4))
        }
        let track = B.track("soun", entry: B.box("lpcm", fixed))
        return MovieReaderTests.read(B.movie(B.header("mvhd"), B.picture, track)).tracks[1].entries[0].sound
    }

    @Test(arguments: [0, 1, 2])
    func theSoundIsReadInEveryVersion(version: Int) {
        #expect(Self.sound(version: version, channels: 2, rate: 48_000) == VideoDetails.Sound(channelCount: 2, sampleRate: 48_000, codec: "lpcm"))
        #expect(Self.sound(version: version, channels: 1, rate: 44_100)?.channelCount == 1)
    }

    /// Linear PCM isn't compressed, by any of its names a recording may hold; Apple Lossless and AAC are.
    @Test(arguments: [
        ("lpcm", true), ("twos", true), ("sowt", true), ("in24", true), ("in32", true), ("fl32", true), ("fl64", true),
        ("alac", false), ("mp4a", false),
    ])
    func theSoundsFormatIsTheFiles(codec: String, isUncompressed: Bool) {
        var fixed = [UInt8](repeating: 0, count: 28)
        fixed.replaceSubrange(16..<18, with: B.be(2, 2))
        fixed.replaceSubrange(24..<28, with: B.be(48_000 * 65_536, 4))
        let track = B.track("soun", entry: B.box(codec, fixed))
        let sound = MovieReaderTests.read(B.movie(B.header("mvhd"), B.picture, track)).tracks[1].entries[0].sound
        #expect(sound?.codec == codec && sound?.isUncompressed == isUncompressed && sound?.isLossless == (codec == "alac"))
        #expect(MovieAllowlist.playable(.hevc).codecs.contains(codec))
    }

    /// The numbers are only shown, so ones that can't be right are left out.
    @Test func damagedSoundNumbersAreLeftOut() {
        for channels in [0, 65] { #expect(Self.sound(version: 0, channels: channels, rate: 48_000) == nil) }
        for rate in [0, -1, .nan, .infinity, 1e9] { #expect(Self.sound(version: 2, channels: 2, rate: rate) == nil) }
        #expect(Self.sound(version: 2, channels: 4_000_000_000, rate: 48_000) == nil)
    }

    /// A sound entry with fewer bytes than its version needs has no sound to show.
    @Test func aSoundEntryThatIsTooShortHasNoSound() {
        let secondVersion = [UInt8](repeating: 0, count: 9) + [2] + [UInt8](repeating: 0, count: 33)
        #expect(MovieReader.sound(fixedPart: [UInt8](repeating: 0, count: 27), codec: "lpcm") == nil)
        #expect(MovieReader.sound(fixedPart: secondVersion, codec: "lpcm") == nil)
    }

    /// An entry shorter than its version's fields, in a movie cut to fit.
    @Test func aShortSoundEntryIsAProblem() {
        var fixed = [UInt8](repeating: 0, count: 30)
        fixed[9] = 2
        let movie = MovieReaderTests.read(B.movie(B.header("mvhd"), B.track("soun", entry: B.box("lpcm", fixed))))
        #expect(movie.tracks[0].entries.isEmpty && !movie.problems.isEmpty)
    }
}

/// The first frame's pictures, the saver that hands them on, and the record Last Photo shows.
@Suite(.timeLimit(.minutes(1)))
@MainActor
struct SavedVideoTests {
    /// A reader that gives one frame, or none, and says what it was asked.
    actor FakeFrameReader: MovieFrameReading {
        private let frame: PhotoThumbnail?
        private(set) var asked: [Int] = []
        init(_ frame: PhotoThumbnail?) { self.frame = frame }
        func firstFrame(of url: URL, maximumPixelSize: Int) async -> PhotoThumbnail? {
            asked.append(maximumPixelSize)
            return FileManager.default.fileExists(atPath: url.path) ? frame : nil
        }
    }

    /// A previewer whose compressed bytes are the pixels.
    struct PixelPreviewer: PhotoPreviewing {
        func preview(of file: PhotoFile, maximumPixelSize: Int) -> PhotoPreview? { nil }
        func preview(of picture: PhotoThumbnail) -> PhotoPreview? {
            PhotoPreview(width: picture.width, height: picture.height, data: picture.rgba)
        }
        func decode(_ preview: PhotoPreview, maximumPixelSize: Int?) -> PhotoThumbnail? {
            maximumPixelSize == TestConfiguration.viewer.thumbnailPixelSize ? SavedVideoTests.small : nil
        }
    }

    /// A previewer from before videos: it makes previews of files only.
    struct FilePreviewer: PhotoPreviewing {
        func preview(of file: PhotoFile, maximumPixelSize: Int) -> PhotoPreview? { nil }
        func decode(_ preview: PhotoPreview, maximumPixelSize: Int?) -> PhotoThumbnail? { nil }
    }

    nonisolated static let frame = PhotoThumbnail(width: 2, height: 1, rgba: Data(repeating: 7, count: 8))!
    nonisolated static let small = PhotoThumbnail(width: 1, height: 1, rgba: Data(repeating: 7, count: 4))!
    nonisolated static let details = VideoDetails(
        startedAt: Date(timeIntervalSince1970: 100), sound: .init(channelCount: 2, sampleRate: 48_000, codec: "lpcm"), timecode: nil,
        camera: nil, lensModel: nil, items: [], entries: [], microphone: nil)
    nonisolated static let preview = PhotoPreview(width: 2, height: 1, data: Data([1]))!
    nonisolated static let contents = RecordingContents(preview: preview, thumbnail: small, details: details)

    static func recording(
        _ signature: RecordingSignature = .off, contents: RecordingContents? = contents
    ) throws -> SavedRecording {
        let plan = try #require(
            VideoPlan(
                settings: .neutral, options: [VideoFixture.option(.standard)], app: VideoFixture.app, hasDrive: false,
                microphoneIsAllowed: true))
        return SavedRecording(duration: 4, byteCount: 1, plan: plan, end: .person, signature: signature, contents: contents)
    }

    @Test func theFirstFrameBecomesAPreviewAndAThumbnail() async throws {
        let library = RecordingSaverTests.FakeMovieLibrary(), reader = FakeFrameReader(Self.frame)
        let limits = TestConfiguration.viewer
        for (previewer, hasPicture) in [(PixelPreviewer() as any PhotoPreviewing, true), (FilePreviewer(), false)] {
            let pictures = MoviePictures(reader: reader, previewer: previewer, limits: limits)
            let saved = try await RecordingSaverTests.save(MovieBuilder.clean, library: library, pictures: pictures).result.get()
            #expect((saved.contents?.preview?.data == Self.frame.rgba) == hasPicture)
            #expect((saved.contents?.thumbnail == Self.small) == hasPicture)
            #expect(saved.contents?.details.sound == nil, "the fixture's sound entry holds no numbers")
        }
        #expect(await reader.asked == [limits.previewMaximumPixelSize, limits.previewMaximumPixelSize])
    }

    /// A frame that can't be read never fails the save, and the details are there all the same.
    @Test func aMissingFrameDoesNotFailTheSave() async throws {
        let library = RecordingSaverTests.FakeMovieLibrary()
        let pictures = MoviePictures(
            reader: FakeFrameReader(nil), previewer: PixelPreviewer(), limits: TestConfiguration.viewer)
        let saved = try await RecordingSaverTests.save(MovieBuilder.clean, library: library, pictures: pictures).result.get()
        #expect(saved.contents?.preview == nil && saved.contents?.thumbnail == nil)
        #expect(saved.contents?.details.entries.isEmpty == false)
        #expect(await library.added.count == 1)
    }

    /// The signature is listed in a signed file only.
    @Test func aSignedVideosDetailsListTheSignature() async throws {
        for signs in [true, false] {
            let saved = try await RecordingSaverTests.save(
                MovieBuilder.clean, library: .init(), signs: signs, signer: .init()
            ).result.get()
            let entries = try #require(saved.contents?.details.entries)
            #expect(entries.contains { $0.place == .contentCredentials && $0.control == .signature } == signs)
        }
    }

    @Test func aVideosRecordHasNoFormatsAndNoPreview() throws {
        let photo = SavedPhoto(video: try Self.recording())
        #expect(photo.formats.isEmpty && photo.metadata.isEmpty && photo.details == nil && photo.bracket == nil)
        #expect(photo.thumbnail == Self.small && photo.videoDetails == Self.details && !photo.isProcessedFallback)
        #expect(photo.video?.contents == nil && photo.video?.duration == 4)
        let signatures: [(RecordingSignature, SignatureStatus)] = [
            (.off, .unsigned(.turnedOff)), (.signed, .signed), (.failed, .unsigned(.failed)), (.noRoom, .unsigned(.failed)),
        ]
        for (signature, expected) in signatures {
            #expect(SavedPhoto(video: try Self.recording(signature)).signature == expected)
        }
    }

    /// A saver that reports a recording with contents.
    struct ContentsSaver: RecordingSaving {
        let contents: RecordingContents?
        func save(
            _ movie: RecordedMovie, plan: VideoPlan, end: RecordingEnd, settings: SaveSettings, details: MovieMetadataPlan,
            to destination: RecordingDestination, progress: @escaping @Sendable (RecordingSaveStep) -> Void
        ) async throws(RecordingError) -> SavedRecording {
            SavedRecording(duration: 4, byteCount: 1, plan: plan, end: end, signature: .off, contents: contents)
        }
    }

    /// Records once with these contents and returns the model.
    static func recorded(_ contents: RecordingContents?, sound: SoundStatus? = nil, leaves: Bool = false) async -> CameraModel {
        let backend = ScriptedVideoBackend()
        let (model, events) = await VideoModelTests.recordingModel(
            backend, saver: ContentsSaver(contents: contents), photoSaver: SessionPhotosTests.saver())
        defer { events.cancel() }
        if let sound { model.video.sound.handle(.status(sound), at: .now) }
        await model.send(.video(.startRecording))
        if leaves { await model.send(.setInForeground(false)) }
        backend.emit(.recordingFinished(VideoModelTests.movie()))
        await waitUntil { if case .saved = model.video.state { true } else { false } }
        return model
    }

    @Test func aSavedVideoIsInTheSession() async throws {
        let microphone = Microphone(id: "a", name: "Ann's Mic", kind: .wired)
        let status = SoundStatus(
            microphones: [microphone], currentMicrophoneID: "a", inputGain: 0.5, headphones: .none, supportsStereo: true)
        let model = await Self.recorded(Self.contents, sound: status)
        let video = try #require(model.sessionPhotos.newest)
        #expect(video.preview == Self.preview && !video.previewWasReleased && video.lens?.id == "wide")
        #expect(video.takenAt == model.video.details?.startedAt)
        #expect(video.photo.videoDetails?.microphone == .init(kind: .wired, inputGain: 0.5))
        // Privacy: the state holds no picture, so releasing the preview releases it everywhere.
        guard case .saved(let recording) = model.video.state else { Issue.record("not saved"); return }
        #expect(recording.contents == nil)
        #expect(model.lastPressPhotos.isEmpty)
    }

    @Test func aVideoSavedInTheBackgroundHasNoPreview() async throws {
        let model = await Self.recorded(Self.contents, leaves: true)
        let video = try #require(model.sessionPhotos.newest)
        #expect(video.preview == nil && video.previewWasReleased && video.isReleased)
        #expect(video.photo.videoDetails?.microphone == nil, "the camera named none")
    }

    /// Without a known start the video has the time it was kept.
    @Test func aVideoWithNoKnownStartHasTheTimeItWasSaved() async throws {
        let recording = try #require(await Self.recorded(nil).sessionPhotos.newest?.photo.video)
        let model = await Self.recorded(nil)
        model.video.details = nil
        let before = Date.now
        model.keepInSession(recording)
        let takenAt = try #require(model.sessionPhotos.newest?.takenAt)
        #expect((before...Date.now).contains(takenAt))
    }

    @Test func aVideoWithoutContentsOrSoundIsKeptToo() async throws {
        let bare = try #require(await Self.recorded(nil).sessionPhotos.newest)
        #expect(bare.photo.video != nil && bare.photo.videoDetails == nil && bare.preview == nil && !bare.previewWasReleased)
        let silent = VideoDetails(
            startedAt: .now, sound: nil, timecode: nil, camera: nil, lensModel: nil, items: [], entries: [], microphone: nil)
        let kept = await Self.recorded(RecordingContents(preview: nil, thumbnail: nil, details: silent))
        #expect(kept.sessionPhotos.newest?.photo.videoDetails == silent)
    }
}
