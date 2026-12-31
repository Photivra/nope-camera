import Foundation
import Testing

@testable import NopeCore

/// A 4K video with a picture style and the unmodified video beside it records at up to
/// ``VideoPlan/fastestRateOfTwoFiles``, and open gate at up to ``VideoPlan/fastestRateOfTwoOpenGateFiles``: no
/// device measured encodes two faster ones without losing frames.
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

    /// Open gate up to 30 fps and 4K up to 60, as an iPhone 16 Pro Max has them in HEVC.
    static let openGate = [
        VideoFormatOption(
            format: .standard, resolution: .openGate, dimensions: PhotoDimensions(width: 4032, height: 3024),
            frameRates: [24, 25, 30], stabilization: [.standard: [24, 25, 30]]),
        VideoFixture.option(.standard, rates: [24, 25, 30, 60], levels: [.standard: [24, 25, 30, 60], .cinematic: [30]]),
        VideoFixture.option(.standard, .hd1080, rates: [30, 60, 240]),
    ]

    /// Two open gate files keep up at 25 fps and not at 30, so 30 fps is recorded in 4K and stays 30.
    @Test func openGateGivesWayToFourKAtThirty() {
        let both = Self.choices(30, options: Self.openGate)
        #expect(both.plan?.frameRate == 30 && both.plan?.option.resolution == .uhd4K)
        #expect(both.frameRatesTooFastForTwoFiles == [60])
        #expect([24, 25, 30, 240].map { both.resolution(at: $0) } == [.openGate, .openGate, .uhd4K, .hd1080])
        #expect(both.resolution(at: 60) == .uhd4K, "a dimmed rate keeps its size")
        #expect(both.stabilizationLevels == [.standard, .cinematic], "4K's levels")
        let slower = Self.choices(25, options: Self.openGate)
        #expect(slower.plan?.frameRate == 25 && slower.plan?.option.resolution == .openGate)
        let faster = Self.choices(60, options: Self.openGate)
        #expect(faster.plan?.frameRate == 30 && faster.plan?.option.resolution == .uhd4K)
        let one = Self.choices(30, options: Self.openGate, unmodified: false)
        #expect(one.plan?.option.resolution == .openGate && one.resolution(at: 30) == .openGate, "one file keeps open gate")
    }

    /// Without a 4K that has the rate, open gate is limited itself; also where the person chose the size.
    @Test func openGateAloneIsLimited() {
        let alone = Self.choices(30, options: [Self.openGate[0]])
        #expect(alone.plan?.frameRate == 25 && alone.plan?.option.resolution == .openGate)
        #expect(alone.frameRatesTooFastForTwoFiles == [30])
        let chosen = Self.choices(30, options: Self.openGate, app: VideoFixture.app) { $0.resolution = .openGate }
        #expect(chosen.plan?.frameRate == 25 && chosen.frameRatesTooFastForTwoFiles == [30])
        // Nothing slower: it records what it has.
        let only = VideoFormatOption(
            format: .standard, resolution: .openGate, dimensions: PhotoDimensions(width: 4032, height: 3024), frameRates: [30])
        #expect(Self.choices(30, options: [only]).plan?.frameRate == 30)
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
