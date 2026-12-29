import Foundation
import NopeCore
import SwiftUI
import Testing

@testable import NopeUI

/// The words of recording to an external drive, and the choices of Save To (issue #251;
/// docs/design/release-1.3.md, sections 3 and 8).
@MainActor
struct ExternalDriveTextTests {
    static let drive = ExternalDrive(id: "ssd", name: "T7", freeBytes: 1)

    /// A recording saved to the drive.
    static func saved(
        as fileName: String = "IMG_0001.MOV", clip: String? = nil, end: RecordingEnd = .person,
        signature: RecordingSignature = .off, isMissingTimecode: Bool = false, isUnevenlySpaced: Bool = false
    ) throws -> SavedRecording {
        SavedRecording(
            duration: 3, byteCount: 10, plan: try #require(VideoControlsTests.plan(.standard)), end: end, signature: signature,
            isMissingTimecode: isMissingTimecode, isUnevenlySpaced: isUnevenlySpaced,
            place: .drive(drive, fileName: fileName, clipName: clip))
    }

    @Test func aPlaceHasAName() {
        #expect(ExternalDriveText.name(of: .device) == "Photos")
        #expect(ExternalDriveText.name(of: .device) == PhotoDriveText.name(ofChoice: nil, connected: []), "both Save To pages name it the same")
        #expect(ExternalDriveText.name(of: .drive(Self.drive)) == "T7")
        #expect(ExternalDriveText.name(of: ExternalDrive(id: "a", name: "", freeBytes: nil)) == "External Drive")
        #expect(ExternalDriveText.name(of: .missingDrive) == "Drive not connected")
    }

    /// Settings says where files go now: Photos while the chosen drive is missing (the maintainer's
    /// decision of 2026-12-29).
    @Test func theSettingsRowSaysWhereFilesGoNow() {
        #expect(ExternalDriveText.summary(of: .device) == "Photos")
        #expect(ExternalDriveText.summary(of: .drive(Self.drive)) == "T7")
        #expect(ExternalDriveText.summary(of: .missingDrive) == "Photos · No drive")
        #expect(ExternalDriveText.missingForVideos == "The drive chosen for videos isn't connected. Until it is, videos are saved to Photos.")
        #expect(
            ExternalDriveText.missingForVideos
                == PhotoDriveText.sentence(for: .notConnected).replacingOccurrences(of: "photos", with: "videos"),
            "the photo page's sentence, for videos")
    }

    /// The sentences about a drive send the person to the choice by its name in Save To.
    @Test func theSentencesNameTheChoiceForPhotos() {
        for error: RecordingError in [.driveNotConnected, .driveFull, .driveDisconnected] {
            #expect(VideoText.sentence(for: error).hasSuffix("or choose \(ExternalDriveText.photosApp) in Save To."))
        }
    }

    /// The drive is the format line's first value, in words, and nothing shows for the device.
    @Test func theFormatLineStartsWithTheDrive() throws {
        let plan = try #require(VideoControlsTests.plan(.standard))
        let line = { VideoText.formatLine(plan, place: $0, isRecording: $1) }
        #expect(line(.device, true) == factLine("HEVC · Processed · 4K · 30 fps"))
        #expect(line(.drive(Self.drive), false) == factLine("Drive · HEVC · Processed · 4K · 30 fps"))
        #expect(line(.drive(Self.drive), true) == factLine("Recording to T7 · HEVC · Processed · 4K · 30 fps"))
        let lapse = try #require(VideoControlsTests.plan(.standard, timeLapse: TimeLapse(interval: nil, playbackRate: 30)))
        #expect(VideoText.formatLine(lapse, place: .drive(Self.drive)).hasPrefix(factLine("Drive · Time-lapse, automatic interval · ")))
        // A missing drive: the video goes to Photos, also the one being recorded.
        #expect(line(.missingDrive, false) == factLine("Saving to Photos · HEVC · Processed · 4K · 30 fps"))
        #expect(line(.missingDrive, true) == line(.missingDrive, false))
    }

    @Test func everyDriveSymbolExists() {
        #expect(ExternalDriveText.symbol(for: .device, isRecording: true) == nil)
        let symbols = [
            ExternalDriveText.symbol(for: .drive(Self.drive), isRecording: false),
            ExternalDriveText.symbol(for: .drive(Self.drive), isRecording: true),
            ExternalDriveText.symbol(for: .missingDrive, isRecording: false),
        ].compactMap(\.self)
        #expect(Set(symbols).count == 3)
        for symbol in symbols { #expect(UIImage(systemName: symbol) != nil, "\(symbol)") }
    }

    @Test func theStartAndTheResultNameTheDrive() throws {
        #expect(ExternalDriveText.started(.device) == VideoText.started)
        #expect(ExternalDriveText.started(.drive(Self.drive)) == "Recording to T7")
        #expect(VideoText.announcement(for: .saved(try Self.saved())) == "Video saved to T7.")
        #expect(VideoText.saved(try Self.saved(signature: .signed)) == "Video saved to T7 and signed.")
        #expect(VideoText.saved(try Self.saved(as: "Kitchen_T3.mov", clip: "Kitchen_T3")) == "Video saved to T7.")
        #expect(RecordingNotice(.saved(try Self.saved())) == nil)
    }

    /// A file that couldn't get its clip name says so.
    @Test func anotherNameIsSaid() throws {
        let sentence = "The file couldn't get its clip name. It has the name the device gave it."
        let alone = try #require(RecordingNotice(.saved(try Self.saved(clip: "Kitchen_T3"))))
        #expect(alone.title == "Video Saved Under Another Name" && alone.sentence == sentence)
        let untimed = try #require(RecordingNotice(.saved(try Self.saved(clip: "Kitchen_T3", isMissingTimecode: true))))
        #expect(untimed.title == "Video Saved Without Timecode" && untimed.sentence.hasSuffix(sentence))
        let uneven = try #require(RecordingNotice(.saved(try Self.saved(clip: "Kitchen_T3", isUnevenlySpaced: true))))
        #expect(uneven.title == "Time-lapse Saved Unevenly Spaced")
        #expect(uneven.sentence == "\(VideoText.unevenTimeLapse) \(sentence)")
        #expect(ExternalDriveText.otherName(.photos) == nil)
    }

    // MARK: - A good take (issue #22)

    /// Every state of the mark, for a video with nothing else to say of it.
    @Test(arguments: [
        (GoodTakeMark.offered, "Video Saved", "Mark Good Take adds _G to the video's name on the drive.", NoticeSeverity.information, false),
        (.marking, "Video Saved", "Mark Good Take adds _G to the video's name on the drive.", .information, false),
        (.marked, "Good Take Marked", "_G was added to the video's name on the drive.", .information, true),
        (
            .driveNotConnected, "Good Take Not Marked",
            "The drive isn't connected, so the video keeps its name. Connect the drive to try again.", .warning, true
        ),
        (.failed, "Good Take Not Marked", "The video couldn't be renamed, so it keeps its name.", .warning, true),
    ])
    func aGoodTakesMarkIsSaid(mark: GoodTakeMark, title: String, sentence: String, severity: NoticeSeverity, announces: Bool) throws {
        let state = RecordingState.saved(try Self.saved(as: "Kitchen_T3.mov", clip: "Kitchen_T3"))
        let notice = try #require(RecordingNotice(state, goodTake: mark, suffix: "_G"))
        #expect(notice.title == title && notice.sentence == sentence)
        #expect(notice.severity == severity && notice.announces == announces)
        #expect(!notice.sentence.contains("Kitchen"), "no text shows a file's name")
        #expect(VideoText.announcement(for: state) == "Video saved to T7.", "the save itself is announced once")
    }

    /// A problem keeps its title and comes before the offer; what became of the mark comes first.
    @Test func aProblemIsSaidBesideTheMark() throws {
        let state = RecordingState.saved(try Self.saved(as: "Kitchen_T3.mov", clip: "Kitchen_T3", isMissingTimecode: true))
        let offer = "Mark Good Take adds _G to the video's name on the drive."
        let offered = try #require(RecordingNotice(state, goodTake: .offered, suffix: "_G"))
        #expect(offered.title == "Video Saved Without Timecode" && offered.sentence == "\(VideoText.noTimecode) \(offer)")
        #expect(offered.severity == .warning && offered.announces)
        let marking = try #require(RecordingNotice(state, goodTake: .marking, suffix: "_G"))
        #expect(marking.sentence == offered.sentence && !marking.announces)
        let marked = try #require(RecordingNotice(state, goodTake: .marked, suffix: "_G"))
        #expect(marked.title == "Good Take Marked" && marked.severity == .warning)
        #expect(marked.sentence == "_G was added to the video's name on the drive. \(VideoText.noTimecode)")
    }

    /// Names a recording's file on the drive, as the app's saver does.
    private struct NamingSaver: RecordingSaving {
        let storage: SimulatedExternalStorage

        func save(
            _ movie: RecordedMovie, plan: VideoPlan, end: RecordingEnd, settings: SaveSettings, details: MovieMetadataPlan,
            to destination: RecordingDestination, progress: @escaping @Sendable (RecordingSaveStep) -> Void
        ) async throws(RecordingError) -> SavedRecording {
            guard case .drive(let drive, let clipName) = destination else { throw .saveFailed }
            let fileName = await storage.finish(movie.url, named: clipName ?? "Video")
            return SavedRecording(
                duration: 1, byteCount: 1, plan: plan, end: end, signature: .off,
                place: .drive(drive, fileName: fileName, clipName: clipName))
        }
    }

    /// The banner's button renames the file on the drive, and is gone once it did.
    @Test func theBannersButtonMarksAGoodTake() async throws {
        let option = VideoFormatOption(
            format: .standard, resolution: .uhd4K, dimensions: PhotoDimensions(width: 3840, height: 2160), frameRates: [30])
        let storage = SimulatedExternalStorage(drives: [Self.drive])
        defer { try? FileManager.default.removeItem(at: storage.root) }
        let model = CameraModel(
            driveOptions: DriveConfig.options, timingOptions: TimingConfig.options,
            backend: SimulatedCaptureBackend(
                permission: .authorized,
                capabilities: DeviceCapabilities(lenses: [Lens(id: "wide", kind: .wide, bayerRAWFormat: "bgg4")]),
                recordable: VideoCapabilities(options: ["wide": [option]]), capturePreference: .bayerRAWWhereAvailable))
        model.video.options = VideoConfig.options
        model.video.storage = storage
        model.video.saver = NamingSaver(storage: storage)
        #expect(RecordingBanner.markGoodTake(model) == nil, "nothing is recorded")
        var video = VideoConfig.settings
        video.driveID = Self.drive.id
        video.namesClips = true
        video.clipCamera = "A"
        video.setClipScene("Kitchen")
        await model.send(.video(.setSettings(video)))
        await model.send(.start)
        await model.send(.video(.setMode(.video)))
        let events = Task { await model.observeEvents() }
        defer { events.cancel() }
        await model.send(.video(.startRecording))
        await model.send(.video(.stopRecording))
        await waitUntil { model.video.goodTake == .offered }

        let button = try #require(RecordingBanner.markGoodTake(model))
        #expect(button.title == "Mark Good Take" && button.canPerform)
        #expect(ImageRenderer(content: RecordingBanner(model: model)).uiImage != nil)
        button.perform()
        await waitUntil { model.video.goodTake == .marked }
        #expect(RecordingBanner.markGoodTake(model) == nil)
        #expect(ImageRenderer(content: RecordingBanner(model: model)).uiImage != nil)
        guard case .drive(_, let fileName, _) = model.sessionPhotos.photos.last?.photo.video?.place else {
            Issue.record("a recording on the drive expected")
            return
        }
        #expect(fileName.hasPrefix("A001_Kitchen_T1_G."), "Last Photo has the new name")
    }

    /// Lets the camera's events arrive.
    private func waitUntil(_ condition: () -> Bool) async {
        for _ in 0..<10_000 where !condition() { await Task.yield() }
        #expect(condition())
    }

    // MARK: - Clip Names in Settings

    /// The next name follows the camera, reel, scene and take, and the rows draw in each state.
    @Test func theClipNamesRowsShowTheNextName() {
        let pattern = VideoConfig.options.clipNames
        var video = VideoConfig.settings
        video.namesClips = true
        video.setClipScene("Kitchen")
        video.clipTake = 3
        #expect(pattern.name(for: video) == "Kitchen_T3")
        for (camera, shown) in [("", ClipNamePattern?.none), ("", pattern), ("A", pattern)] {
            video.clipCamera = camera
            let form = Form { ClipNamesSettingRows(video: .constant(video), pattern: shown) }
            #expect(UIHostingController(rootView: form).sizeThatFits(in: CGSize(width: 393, height: 2000)).height > 0)
        }
        #expect(pattern.name(for: video) == "A001_Kitchen_T3")
        #expect(VideoTimecodeText.name(ofCamera: "") == "None")
        #expect(VideoTimecodeText.name(ofCamera: "B") == "B")
        #expect(String(localized: VideoTimecodeText.camera) == "Camera" && String(localized: VideoTimecodeText.reel) == "Reel")
    }

    // MARK: - What went wrong

    /// What became of a recording never claims more than the app checked.
    @Test func theDrivesFailuresSayWhatToDo() throws {
        let full = try #require(RecordingNotice(.saved(try Self.saved(end: .storageFull))))
        #expect(full.title == "Recording Stopped" && full.sentence.hasPrefix("The drive is full. What was recorded is saved."))
        let removed = try #require(RecordingNotice(.failed(.driveDisconnected, .driveDisconnected)))
        #expect(removed.title == "Recording Stopped" && removed.sentence.contains("may be on it"))
        for error in [RecordingError.driveNotConnected, .driveFull, .driveDisconnected] {
            #expect(VideoText.sentence(for: error).hasSuffix("in Save To."))
        }
        #expect(VideoText.sentence(for: .driveAccessDenied).contains("isn't allowed to use drives"))
    }

    /// The chosen drive stays in the list while it isn't connected, so the page says why.
    @Test func theChoicesAreTheDeviceAndTheDrives() {
        #expect(RecordToSettingsView.choices([], chosen: nil) == [nil])
        #expect(RecordToSettingsView.choices([Self.drive], chosen: "ssd") == [nil, "ssd"])
        #expect(RecordToSettingsView.choices([Self.drive], chosen: "other") == [nil, "ssd", "other"])
    }

    /// Under a drive iOS doesn't recommend: its reason where iOS names one, each in its own words, and
    /// the plain line where it names none (before iOS 27, or a reason the app doesn't know).
    @Test func aDriveThatIsNotRecommendedSaysWhy() {
        let plain = ExternalDrive(id: "stick", name: "Stick", freeBytes: nil, isRecommended: false)
        var lines = [ExternalDriveText.notRecommended(plain)]
        #expect(lines[0] == Text("iOS doesn't recommend this drive for recording.", bundle: .module))
        for concern in DriveConcern.allCases {
            let drive = ExternalDrive(id: "stick", name: "Stick", freeBytes: nil, isRecommended: false, concerns: [concern])
            let line = ExternalDriveText.notRecommended(drive)
            #expect(!lines.contains(line), "each reason has its own line")
            lines.append(line)
            let row = UIHostingController(rootView: SettingLabel(title: Text(verbatim: drive.name), explanation: line))
            #expect(row.sizeThatFits(in: CGSize(width: 393, height: 852)).height > 0)
        }
        #expect(lines.count == DriveConcern.allCases.count + 1)
    }

    /// The page draws in each state of the access, and with each kind of drive.
    @Test func thePageIsDrawnInEveryState() async {
        let slow = ExternalDrive(id: "stick", name: "Stick", freeBytes: nil, isRecommended: false, concerns: [.slow])
        for access in DriveAccess.allCases {
            for drives in [[], [Self.drive, slow]] {
                let model = CameraModel(
                    driveOptions: DriveConfig.options, timingOptions: TimingConfig.options,
                    backend: SimulatedCaptureBackend(
                        permission: .authorized, capabilities: DeviceCapabilities(lenses: []),
                        capturePreference: .bayerRAWWhereAvailable))
                model.video.storage = SimulatedExternalStorage(drives: drives, access: access)
                let settings = NopeSettings(store: InMemorySettingsStore(), configuration: .app)
                settings.changeVideo { $0.driveID = "other" }
                await model.send(.start)
                let page = UIHostingController(rootView: RecordToSettingsView(settings: settings, camera: model))
                #expect(page.sizeThatFits(in: CGSize(width: 393, height: 852)).height > 0)
            }
        }
    }
}
