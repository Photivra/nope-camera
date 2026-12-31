import Foundation
import Testing

@testable import NopeCore

/// A 4K video with a picture style and the unmodified video beside it records at up to
/// ``VideoPlan/fastestRateOfTwoFiles``: no device measured encodes two faster ones without losing frames.
struct TwoFilesRateTests {
    /// 4K up to 120 fps, Full HD up to 240.
    static let options = [
        VideoFixture.option(.standard, rates: [24, 30, 60, 120]),
        VideoFixture.option(.standard, .hd1080, rates: [30, 60, 120, 240]),
        VideoFixture.option(.appleLogProRes422, rates: [24, 30, 60]),
    ]

    static func choices(
        _ rate: VideoFrameRate = 60, options: [VideoFormatOption] = options, app: VideoOptions = LargestSizeTests.app,
        style: Bool = true, unmodified: Bool = true, _ change: (inout VideoSettings) -> Void = { _ in }
    ) -> VideoChoices {
        var settings = VideoSettings()
        settings.format = .standard
        settings.frameRate = rate
        settings.alsoSavesUnmodified = unmodified
        change(&settings)
        return VideoChoices(
            settings: settings, options: options, app: app, hasDrive: false, microphoneIsAllowed: true, usesPictureStyle: style)
    }

    @Test func fourKIsLimitedWithBoth() {
        let both = Self.choices()
        #expect(both.plan?.frameRate == 30 && both.plan?.option.resolution == .uhd4K)
        #expect(both.frameRates == [24, 30, 60, 120, 240], "the dimmed rates stay in the list")
        #expect(both.frameRatesTooFastForTwoFiles == [60, 120])
        #expect(Self.choices(24).plan?.frameRate == 24)
        let fullHD = Self.choices(240)
        #expect(fullHD.plan?.frameRate == 240 && fullHD.plan?.option.resolution == .hd1080, "only 4K is limited")
    }

    @Test func oneFileKeepsTheRate() {
        let one = [
            Self.choices(style: false), Self.choices(unmodified: false), Self.choices { $0.format = .appleLogProRes422 },
            Self.choices { $0.isTimeLapse = true },
        ]
        #expect(one.allSatisfy { $0.frameRatesTooFastForTwoFiles.isEmpty })
        #expect(one.dropLast().allSatisfy { $0.plan?.frameRate == 60 })
    }

    /// Where the person chooses the size, only a 4K one is limited.
    @Test func theChosenSizeDecides() {
        let uhd = Self.choices(app: VideoFixture.app) { $0.resolution = .uhd4K }
        #expect(uhd.plan?.frameRate == 30 && uhd.frameRatesTooFastForTwoFiles == [60, 120])
        let hd = Self.choices(app: VideoFixture.app) { $0.resolution = .hd1080 }
        #expect(hd.plan?.frameRate == 60 && hd.frameRatesTooFastForTwoFiles.isEmpty)
    }

    /// A lens with nothing slower records what it has.
    @Test func aLensWithoutASlowerRateKeepsIts() {
        let fast = Self.choices(options: [VideoFixture.option(.standard, rates: [60])])
        #expect(fast.plan?.frameRate == 60 && fast.frameRatesTooFastForTwoFiles.isEmpty)
        let none = Self.choices(options: [])
        #expect(none.plan == nil && none.frameRatesTooFastForTwoFiles.isEmpty)
    }

    /// Choosing a style or none restarts the camera at the other rate, and the person's own comes back.
    @Test @MainActor func theCameraFollowsTheStyle() async throws {
        let backend = ScriptedVideoBackend()
        let (model, events) = await VideoModelTests.recordingModel(backend, saver: FakeRecordingSaver())
        defer { events.cancel() }
        let style = try PhotoSaverStyleTests.style()
        model.pictureStyles = PictureStyleLibrary(styles: [style], capacity: 1)
        var settings = VideoSettings()
        settings.format = .standard
        settings.frameRate = 60
        settings.alsoSavesUnmodified = true
        await model.send(.video(.setSettings(settings)))
        #expect(model.video.plan?.frameRate == 60)
        model.saveSettings.chosenPictureStyle = style.id
        await model.videoLookChange?.value
        #expect(model.video.plan?.frameRate == 60, "an app without styles in Video makes one file")
        model.saveSettings.chosenPictureStyle = nil
        model.video.pictureStyleOptions = PhotoSaverStyleTests.options
        model.saveSettings.chosenPictureStyle = style.id
        await model.videoLookChange?.value
        #expect(model.video.plan?.frameRate == 30)
        #expect(await backend.videoStarts.last?.plan.frameRate == 30)
        model.saveSettings.chosenPictureStyle = nil
        await model.videoLookChange?.value
        #expect(model.video.plan?.frameRate == 60)
    }
}
