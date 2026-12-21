import Foundation
import NopeCore
import Synchronization
import Testing

/// Records each interval's begin and end, in order.
final class SignpostRecorder: SaveSignposting {
    /// A begin or an end of a stage's interval.
    enum Event: Equatable {
        case begin(SaveSignpostStage)
        case end(SaveSignpostStage)
    }

    /// The events so far.
    private let recorded = Mutex<[Event]>([])

    var events: [Event] { recorded.withLock { $0 } }

    func begin(_ stage: SaveSignpostStage) -> SaveSignpostInterval {
        recorded.withLock { $0.append(.begin(stage)) }
        return SaveSignpostInterval { [recorded] in recorded.withLock { $0.append(.end(stage)) } }
    }
}

/// The save path's signposts (issue #254): Save, Sign and Read back, each begun and ended once
/// around its stage, whether the stage succeeds or fails, with stable names.
struct SaveSignpostTests {
    /// Every begin is followed at once by its own end: the stages run one at a time.
    static func eachIntervalEndsBeforeTheNext(_ events: [SignpostRecorder.Event]) -> Bool {
        guard events.count.isMultiple(of: 2) else { return false }
        return stride(from: 0, to: events.count, by: 2).allSatisfy { index in
            guard case .begin(let stage) = events[index] else { return false }
            return events[index + 1] == .end(stage)
        }
    }

    /// The stages begun, in order.
    static func stages(_ events: [SignpostRecorder.Event]) -> [SaveSignpostStage] {
        events.compactMap { event in
            if case .begin(let stage) = event { stage } else { nil }
        }
    }

    /// The names Instruments shows are the ones `docs/TESTING.md`, "Capture timing", lists.
    @Test func theStageNamesAreStable() {
        #expect(SaveSignpostStage.allCases.map(\.rawValue) == ["Save", "Sign", "Read back"])
    }

    @Test func anIntervalEndsWhenAsked() {
        let ended = Mutex(0)
        let interval = SaveSignpostInterval { ended.withLock { $0 += 1 } }
        #expect(ended.withLock { $0 } == 0)
        interval.end()
        #expect(ended.withLock { $0 } == 1)
    }

    /// A signed RAW and HEIF: each file is read back, signed and read back again, then the photo
    /// is added to Photos once.
    @Test func aSignedSaveMarksEachStage() async throws {
        let recorder = SignpostRecorder()
        let settings = SaveSettings.rawPlusHEIFSigned
        let saver = PhotoSaverTests.saver(signer: FakeSigner(rawSettings: settings.metadata), library: FakeLibrary())
            .signposted(by: recorder)
        let saved = try await saver.save(PhotoSaverTests.rawPhoto(), settings: settings)
        #expect(saved.signature == .signed)
        let events = recorder.events
        #expect(Self.eachIntervalEndsBeforeTheNext(events))
        #expect(Self.stages(events) == [.readBack, .sign, .readBack, .readBack, .sign, .readBack, .save])
    }

    /// With signing off, no Sign interval.
    @Test func anUnsignedSaveHasNoSignInterval() async throws {
        let recorder = SignpostRecorder()
        var settings = SaveSettings.rawPlusHEIFSigned
        settings.metadata.signsPhotos = false
        let saver = PhotoSaverTests.saver(library: FakeLibrary()).signposted(by: recorder)
        _ = try await saver.save(PhotoSaverTests.rawPhoto(), settings: settings)
        #expect(Self.stages(recorder.events) == [.readBack, .readBack, .save])
        #expect(Self.eachIntervalEndsBeforeTheNext(recorder.events))
    }

    /// A failed stage still ends its interval: the signer's, the reader's and the library's.
    @Test func aFailedSignStillEndsItsInterval() async throws {
        let recorder = SignpostRecorder()
        let saver = PhotoSaverTests.saver(signer: FakeSigner(failing: [.raw, .heif]), library: FakeLibrary())
            .signposted(by: recorder)
        let saved = try await saver.save(PhotoSaverTests.rawPhoto(), settings: SaveSettings.rawPlusHEIFSigned)
        #expect(saved.signature == .unsigned(.failed))
        #expect(Self.stages(recorder.events).contains(.sign))
        #expect(Self.eachIntervalEndsBeforeTheNext(recorder.events))
    }

    @Test func aFailedReadBackStillEndsItsInterval() async {
        let recorder = SignpostRecorder()
        let saver = PhotoSaverTests.saver(reader: BytesReader(error: .metadataNotAllowed), library: FakeLibrary())
            .signposted(by: recorder)
        await #expect(throws: CaptureError.metadataNotAllowed) {
            try await saver.save(PhotoSaverTests.rawPhoto(), settings: SaveSettings.rawPlusHEIFSigned)
        }
        #expect(recorder.events == [.begin(.readBack), .end(.readBack)])
    }

    @Test func aFailedAddToPhotosStillEndsItsInterval() async {
        let recorder = SignpostRecorder()
        var settings = SaveSettings.rawPlusHEIFSigned
        settings.metadata.signsPhotos = false
        let saver = PhotoSaverTests.saver(library: FakeLibrary(error: .saveFailed)).signposted(by: recorder)
        await #expect(throws: CaptureError.saveFailed) {
            try await saver.save(PhotoSaverTests.rawPhoto(), settings: settings)
        }
        #expect(recorder.events.suffix(2) == [.begin(.save), .end(.save)])
        #expect(Self.eachIntervalEndsBeforeTheNext(recorder.events))
    }

    /// A pipeline without a signposter saves the same files: the signposter only watches.
    @Test func theSignposterChangesNothingSaved() async throws {
        let plainLibrary = FakeLibrary()
        let markedLibrary = FakeLibrary()
        var settings = SaveSettings.rawPlusHEIFSigned
        settings.metadata.signsPhotos = false
        let plain = try await PhotoSaverTests.saver(library: plainLibrary).save(PhotoSaverTests.rawPhoto(), settings: settings)
        let marked = try await PhotoSaverTests.saver(library: markedLibrary).signposted(by: SignpostRecorder())
            .save(PhotoSaverTests.rawPhoto(), settings: settings)
        #expect(plain.formats == marked.formats)
        let plainFiles = await plainLibrary.added.flatMap { $0.map(\.primary.data) }
        let markedFiles = await markedLibrary.added.flatMap { $0.map(\.primary.data) }
        #expect(plainFiles == markedFiles)
    }
}
