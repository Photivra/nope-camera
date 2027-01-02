import Foundation
import Testing

@testable import NopeCore

/// The stabilization levels of video: their order, how they are stored, and which one a recording uses.
@MainActor
struct VideoStabilizationTests {
    /// An option with levels that differ by frame rate.
    nonisolated static let option = VideoFixture.option(
        .standard, rates: [24, 30, 60, 120],
        levels: [
            .off: [24], .standard: [60, 30, 24, 240], .cinematic: [24, 30], .cinematicExtendedEnhanced: [24], .cinematicExtended: [48],
        ])

    /// The plan for a level at a frame rate.
    static func plan(_ level: VideoStabilization, _ rate: VideoFrameRate) throws -> VideoPlan {
        let settings = VideoPlanTests.settings {
            $0.stabilization = level
            $0.frameRate = rate
        }
        return try #require(VideoPlanTests.plan(settings, options: [option]))
    }

    @Test func theLevelsAreInOrder() {
        #expect(VideoStabilization.allCases.sorted() == VideoStabilization.allCases)
        #expect(VideoStabilization.off < .standard && !(VideoStabilization.cinematic < .cinematic))
    }

    /// Changing a stored name would lose what people chose.
    @Test func theStoredNamesAreFixed() {
        #expect(VideoStabilization.allCases.map(\.rawValue) == ["off", "standard", "cinematic", "extended", "enhanced"])
    }

    /// Off isn't a level to list, and a rate the option doesn't have is left out.
    @Test func anOptionListsItsLevelsByFrameRate() {
        #expect(Self.option.stabilization == [.standard: [24, 30, 60], .cinematic: [24, 30], .cinematicExtendedEnhanced: [24]])
        #expect(Self.option.stabilizationLevels(at: 24) == [.standard, .cinematic, .cinematicExtendedEnhanced])
        #expect(Self.option.stabilizationLevels(at: 60) == [.standard])
        #expect(Self.option.stabilizationLevels(at: 120).isEmpty)
    }

    /// A level that isn't offered gives way to the strongest weaker one, never to a stronger one.
    @Test(arguments: [
        (.off, 24, .off), (.standard, 24, .standard), (.cinematicExtended, 24, .cinematic),
        (.cinematicExtendedEnhanced, 24, .cinematicExtendedEnhanced), (.cinematicExtendedEnhanced, 30, .cinematic),
        (.cinematic, 60, .standard), (.cinematic, 120, .off),
    ] as [(VideoStabilization, VideoFrameRate, VideoStabilization)])
    func theRecordingUsesTheNearestWeakerLevel(_ chosen: VideoStabilization, _ rate: VideoFrameRate, _ used: VideoStabilization) throws {
        let plan = try Self.plan(chosen, rate)
        #expect(plan.stabilization == used)
        #expect(plan.stabilizes == (used != .off))
    }

    @Test func aWeakerLevelThatIsMissingIsNone() {
        #expect(VideoStabilization.standard.nearest(in: [.cinematic]) == .off)
    }

    /// The switch 1.3's test builds stored is read as a level; anything else not understood is the base's.
    @Test(arguments: [
        ("true", .standard), ("false", .off), (#""extended""#, .cinematicExtended), (#""later""#, .cinematic), ("7", .cinematic),
    ] as [(String, VideoStabilization)])
    func aStoredSwitchReadsAsALevel(_ stored: String, _ level: VideoStabilization) {
        var base = VideoSettings.neutral
        base.stabilization = .cinematic
        #expect(VideoSettings.decoded(from: Data(#"{"stabilizes": \#(stored)}"#.utf8), base: base).stabilization == level)
        #expect(VideoSettings.decoded(from: Data("{}".utf8), base: base).stabilization == .cinematic)
    }

    /// Siri's switch: on gives Standard, and leaves a level already chosen.
    @Test func theSwitchKeepsAChosenLevel() {
        let settings = NopeSettings(store: InMemorySettingsStore(), configuration: .test)
        settings.setVideoSwitch(.stabilization, isOn: true)
        #expect(settings.video.stabilization == .standard && settings.video.stabilizes)
        var video = settings.video
        video.stabilization = .cinematicExtended
        settings.setVideo(video)
        settings.setVideoSwitch(.stabilization, isOn: true)
        #expect(settings.video.stabilization == .cinematicExtended)
        settings.setVideoSwitch(.stabilization, isOn: false)
        #expect(settings.video.stabilization == .off && !settings.video.stabilizes)
    }

    /// A file is described with what the camera reported, or with the plan when it reported nothing.
    @Test(arguments: [(nil, .cinematic), (.standard, .standard), (.off, .off)] as [(VideoStabilization?, VideoStabilization)])
    func aFileIsDescribedWithWhatTheCameraReported(_ reported: VideoStabilization?, _ described: VideoStabilization) async throws {
        let backend = ScriptedVideoBackend(recordable: VideoCapabilities(options: ["wide": [Self.option]]))
        let model = VideoModelTests.model(backend)
        model.video.settings.stabilization = .cinematic
        let saver = FakeRecordingSaver()
        model.video.saver = saver
        await model.send(.start)
        await model.send(.video(.setMode(.video)))
        await model.send(.video(.startRecording))
        #expect(model.video.plan?.stabilization == .cinematic)
        model.video.didFinish(
            RecordedMovie(url: URL(fileURLWithPath: "/dev/null/a.mov"), duration: 1, byteCount: 1, stabilization: reported))
        await waitUntil { if case .saved = model.video.state { true } else { false } }
        #expect(await saver.saved.first?.plan.stabilization == described)
    }
}
