import Foundation
import Synchronization
import Testing

@testable @_spi(NopeInternals) import NopeCore

/// A recording that still holds what its plan leaves out, after the copy that was to remove it
/// couldn't be made: refused by default, kept or deleted by the person's answer when the app asks
/// (the maintainer's decisions of 2026-12-30).
@Suite(.timeLimit(.minutes(1)))
@MainActor
struct HeldRecordingTests {
    /// What the person was asked, and the answer to give.
    final class Asked: Sendable {
        let details = Mutex<[[HeldDetail]]>([])
        let answer: Bool
        init(answer: Bool) { self.answer = answer }
        var keeps: @Sendable ([HeldDetail]) async -> Bool {
            { held in
                self.details.withLock { $0.append(held) }
                return self.answer
            }
        }
    }

    @Test func thePolicyRefusesUnlessTheAppAsks() {
        #expect(MovieMetadataPolicy(fields: []).blockedEntries == .refused)
        #expect(MovieMetadataPolicy.documented.blockedEntries == .refused)
        #expect(BlockedEntries.allCases == [.refused, .asked])
    }

    @Test func aKeptRecordingIsSavedAsItIs() async throws {
        let library = RecordingSaverTests.FakeMovieLibrary(), asked = Asked(answer: true)
        let (result, isLeft) = try await RecordingSaverTests.save(RecordingSaverTests.located, library: library, keeps: asked.keeps)
        #expect(try result.get().byteCount == Int64(RecordingSaverTests.located.count))
        #expect(await library.added == [Data(RecordingSaverTests.located)])
        #expect(asked.details.withLock { $0 } == [[.setting(.location)]])
        #expect(!isLeft)
    }

    @Test func aRecordingThePersonDeletesIsNotSaved() async throws {
        let library = RecordingSaverTests.FakeMovieLibrary(), asked = Asked(answer: false)
        let (result, isLeft) = try await RecordingSaverTests.save(RecordingSaverTests.located, library: library, keeps: asked.keeps)
        #expect(result == .failure(.metadataNotAllowed))
        #expect(await library.added.isEmpty)
        #expect(asked.details.withLock { $0 } == [[.setting(.location)]])
        #expect(!isLeft)
    }

    /// The times in the headers can be removed from any file, so they are before the person is
    /// asked: the question names only what couldn't be removed, and the kept file has no times.
    /// With both of the date's switches on the times stay, as in every recording.
    @Test func aKeptRecordingHasNoHeaderTimesUnlessTheDateIsKept() async throws {
        let location = MovieBuilder.metadata([("com.apple.quicktime.location.ISO6709", "+1+1/")]), time = 3_900_000_000
        let recorded = RecordingSaverTests.timed(time, location)
        let library = RecordingSaverTests.FakeMovieLibrary(), asked = Asked(answer: true)
        _ = try await RecordingSaverTests.save(recorded, library: library, keeps: asked.keeps).result.get()
        #expect(await library.added == [Data(RecordingSaverTests.timed(0, location))])
        #expect(asked.details.withLock { $0 } == [[.setting(.location)]])

        let dated = RecordingSaverTests.FakeMovieLibrary(), askedWithDate = Asked(answer: true)
        _ = try await RecordingSaverTests.save(
            recorded, library: dated, items: [.dateAndTime, .timeZone], keeps: askedWithDate.keeps
        ).result.get()
        #expect(await dated.added == [Data(recorded)])
        #expect(askedWithDate.details.withLock { $0 } == [[.setting(.location)]])
    }

    /// The copy comes first: a recording whose copy passes is never asked about.
    @Test func aRecordingWhoseCopyPassesIsNotAskedAbout() async throws {
        let library = RecordingSaverTests.FakeMovieLibrary(), asked = Asked(answer: false)
        let rewriter = RecordingSaverTests.FakeRewriter(MovieBuilder.clean)
        let (result, _) = try await RecordingSaverTests.save(
            RecordingSaverTests.located, library: library, rewriter: rewriter, keeps: asked.keeps)
        #expect(try result.get().byteCount == Int64(MovieBuilder.clean.count))
        #expect(asked.details.withLock { $0 }.isEmpty)
    }

    /// A file that can't be read, or holds another codec than the plan's, can't be kept.
    @Test func whatCannotBeNamedIsRefusedWithoutAsking() async throws {
        let cases: [([UInt8]?, VideoFormat)] = [(MovieBuilder.clean, .appleLogProRes), ([1, 2, 3], .standard), (nil, .standard)]
        for (bytes, format) in cases {
            let library = RecordingSaverTests.FakeMovieLibrary(), asked = Asked(answer: true)
            let (result, isLeft) = try await RecordingSaverTests.save(bytes, library: library, format: format, keeps: asked.keeps)
            #expect(result == .failure(.metadataNotAllowed))
            #expect(asked.details.withLock { $0 }.isEmpty && !isLeft)
            #expect(await library.added.isEmpty)
        }
    }

    @Test func heldDetailsAreNamedBySwitchOrByEntry() {
        let plan = MovieMetadataPlanTests.plan([], options: MovieMetadataPlanTests.options(), codec: .hevc)
        #expect(plan.heldDetails(for: []) == nil)
        // A metadata box alone is named; beside an item it holds, it isn't.
        #expect(plan.heldDetails(for: [.unexpectedBox("moov/meta"), .unexpectedBox("moov/meta/keys")]) == [.entry("moov/meta"), .entry("moov/meta/keys")])
        #expect(plan.heldDetails(for: [.unexpectedBox("moov/meta"), .unexpectedItem("\u{A9}xyz")]) == [.entry("\u{A9}xyz")])
        #expect(plan.heldDetails(for: [.unreadable("x")]) == nil)
        #expect(plan.heldDetails(for: [.unexpectedItem("mdta:com.apple.quicktime.make"), .noPicture]) == nil)
        #expect(plan.heldDetails(for: [.unexpectedCodec("ap4h")]) == nil)
        let details = plan.heldDetails(for: [
            .unexpectedItem("mdta:com.apple.quicktime.make"), .unexpectedItem("mdta:com.apple.quicktime.model"),
            .unexpectedText("mdta:com.apple.quicktime.location.ISO6709"), .unexpectedDate("mvhd"),
            .unexpectedItem("mdta:com.apple.quicktime.content.identifier"), .unexpectedItem("\u{A9}xyz"), .unexpectedTimecode,
            .unexpectedBox("moov/udta/name"), .unexpectedTrack("text"), .unexpectedName("Core Media Video"),
            .unexpectedItem("mdta:com.apple.quicktime.full-frame-rate-playback-intent"),
        ])
        #expect(
            details == [
                .setting(.cameraMakeAndModel), .setting(.location), .setting(.dateAndTime),
                .entry("com.apple.quicktime.content.identifier"), .entry("\u{A9}xyz"), .entry("tmcd"), .entry("moov/udta/name"),
                .entry("text"), .entry("Core Media Video"), .entry("com.apple.quicktime.full-frame-rate-playback-intent"),
            ])
    }

    /// A saver that asks about every recording, as the package's does for one that holds a detail.
    struct AskingSaver: RecordingSaving {
        /// What the second file holds.
        var second: [HeldDetail] = [.setting(.location)]

        func save(
            _ movie: RecordedMovie, plan: VideoPlan, end: RecordingEnd, settings: SaveSettings, details: MovieMetadataPlan,
            to destination: RecordingDestination, progress: @escaping @Sendable (RecordingSaveStep) -> Void
        ) async throws(RecordingError) -> SavedRecording {
            throw .metadataNotAllowed
        }

        func save(
            _ movie: RecordedMovie, plan: VideoPlan, end: RecordingEnd, settings: SaveSettings, details: MovieMetadataPlan,
            to destination: RecordingDestination, keeps: (@Sendable ([HeldDetail]) async -> Bool)?,
            progress: @escaping @Sendable (RecordingSaveStep) -> Void
        ) async throws(RecordingError) -> SavedRecording {
            // Twice, as for a recording with an unmodified file beside it.
            guard let keeps, await keeps([.setting(.location)]), await keeps(second) else { throw .metadataNotAllowed }
            return SavedRecording(duration: 1, byteCount: 1, plan: plan, end: end, signature: .off, place: .photos)
        }
    }

    /// Records with a model whose policy asks or refuses, up to the point where the save waits or ends.
    static func record(
        _ blocked: BlockedEntries, second: [HeldDetail] = [.setting(.location)]
    ) async throws -> (model: CameraModel, events: Task<Void, Never>) {
        var policy = MovieMetadataPolicy.documented
        policy.blockedEntries = blocked
        let backend = ScriptedVideoBackend()
        let (model, events) = await VideoModelTests.recordingModel(backend, saver: AskingSaver(second: second)) { model in
            model.video.metadataOptions = MovieMetadataOptions(
                policy: policy, softwareName: "Example", appVersion: "1.3.0", systemVersion: "27.2", timecodeWithoutDate: .fromZero)
        }
        await model.send(.video(.startRecording))
        backend.emit(.recordingFinished(VideoModelTests.movie()))
        return (model, events)
    }

    @Test(arguments: [true, false])
    func theModelAsksOnceAndTakesTheAnswer(keep: Bool) async throws {
        let (model, events) = try await Self.record(.asked)
        defer { events.cancel() }
        // Nothing is held yet: an answer now does nothing.
        await model.send(.video(.answerHeldRecording(keep: !keep)))
        await waitUntil { model.video.heldDetails != nil }
        #expect(model.video.heldDetails == [.setting(.location)] && model.video.state == .saving)
        await model.send(.video(.answerHeldRecording(keep: keep)))
        #expect(model.video.heldDetails == nil)
        await waitUntil { model.video.state != .saving }
        if keep {
            guard case .saved = model.video.state else {
                Issue.record("a kept recording is saved")
                return
            }
        } else {
            // Deleted by the person's choice: no failure is reported.
            #expect(model.video.state == .idle)
        }
        // The second file took the first answer.
        #expect(model.video.heldDetails == nil)
    }

    /// Privacy: "keep" covers what the person was shown. A second file that holds another detail is
    /// asked about with its own details; after a "no" nothing more is asked.
    @Test(arguments: [true, false])
    func aSecondFileWithAnotherDetailIsAskedAbout(keepFirst: Bool) async throws {
        let second: [HeldDetail] = [.setting(.location), .entry("second")]
        let (model, events) = try await Self.record(.asked, second: second)
        defer { events.cancel() }
        await waitUntil { model.video.heldDetails != nil }
        #expect(model.video.heldDetails == [.setting(.location)])
        await model.send(.video(.answerHeldRecording(keep: keepFirst)))
        guard keepFirst else {
            await waitUntil { model.video.state != .saving }
            #expect(model.video.heldDetails == nil && model.video.state == .idle)
            return
        }
        await waitUntil { model.video.heldDetails != nil }
        #expect(model.video.heldDetails == second && model.video.state == .saving)
        await model.send(.video(.answerHeldRecording(keep: true)))
        await waitUntil { model.video.state != .saving }
        guard case .saved = model.video.state else {
            Issue.record("a recording kept twice is saved")
            return
        }
        #expect(model.video.heldDetails == nil)
    }

    @Test func aModelWhosePolicyRefusesNeverAsks() async throws {
        let (model, events) = try await Self.record(.refused)
        defer { events.cancel() }
        await waitUntil { model.video.state != .saving && model.video.state.isActive == false }
        #expect(model.video.heldDetails == nil)
        guard case .failed(.metadataNotAllowed, _) = model.video.state else {
            Issue.record("a refused recording fails")
            return
        }
    }

    @Test func aSaverThatCannotHoldARecordingIgnoresTheQuestion() async throws {
        struct Plain: RecordingSaving {
            func save(
                _ movie: RecordedMovie, plan: VideoPlan, end: RecordingEnd, settings: SaveSettings, details: MovieMetadataPlan,
                to destination: RecordingDestination, progress: @escaping @Sendable (RecordingSaveStep) -> Void
            ) async throws(RecordingError) -> SavedRecording {
                SavedRecording(duration: 1, byteCount: 1, plan: plan, end: end, signature: .off, place: .photos)
            }
        }
        let plan = try #require(
            VideoPlan(
                settings: .neutral, options: [VideoFixture.option(.standard)], app: VideoFixture.app, hasDrive: false,
                microphoneIsAllowed: true))
        let movie = RecordedMovie(url: URL(fileURLWithPath: "/nonexistent.mov"), duration: 1, byteCount: 1)
        let saved = try await Plain().save(
            movie, plan: plan, end: .person, settings: SaveSettings(), details: MovieMetadataPlanTests.plan([]), to: .photos,
            keeps: { _ in false }, progress: { _ in })
        #expect(saved.duration == 1)
    }
}
