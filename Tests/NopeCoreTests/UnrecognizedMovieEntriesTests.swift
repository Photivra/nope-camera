import Foundation
import Testing

@testable @_spi(NopeInternals) import NopeCore

/// A recording with an entry no list names: refused by the package's own policy, kept and marked by
/// a policy that keeps such entries. What a policy knows and blocks is never kept.
struct UnrecognizedMovieEntriesTests {
    typealias B = MovieBuilder
    typealias Plans = MovieMetadataPlanTests

    /// A plan with nothing optional on, under a policy that refuses or keeps.
    static func plan(_ entries: UnrecognizedEntries, codec: VideoFormat.Codec = .hevc) -> MovieMetadataPlan {
        var options = Plans.options()
        options = MovieMetadataOptions(
            policy: MovieMetadataPolicy(fields: MovieMetadataField.catalog, unrecognizedEntries: entries),
            softwareName: options.softwareName, appVersion: options.appVersion, systemVersion: options.systemVersion,
            timecodeWithoutDate: options.timecodeWithoutDate)
        return Plans.plan([], options: options, codec: codec)
    }

    /// A movie with a picture, a sound track and more.
    static func movie(_ more: [UInt8]...) -> MovieInventory {
        MovieReaderTests.read(B.movie(B.header("mvhd"), B.picture, B.sound, more.flatMap { $0 }))
    }

    @Test func thePackagesOwnPoliciesRefuse() {
        #expect(MovieMetadataPolicy.documented.unrecognizedEntries == .refused)
        #expect(MovieMetadataPolicy(fields: []).unrecognizedEntries == .refused)
        #expect(MovieMetadataPolicy(fields: []).blockedKeys == MovieMetadataField.knownIdentifiers)
        #expect(UnrecognizedEntries.allCases == [.refused, .kept])
        let inventory = Self.movie(B.box("abcd", [1]))
        let list = Self.plan(.refused).allowlist()
        #expect(list.blocking(in: inventory) == list.violations(in: inventory))
        #expect(list.blocking(in: inventory) == [.unexpectedBox("moov/abcd")])
    }

    @Test func aPolicyKnowsItsFieldsAndTheBlockedKeys() {
        let policy = MovieMetadataPolicy(fields: [.make], blockedKeys: ["com.example.id", "\u{A9}xyz"])
        #expect(policy.knownKeys == ["mdta:com.apple.quicktime.make", "mdta:com.example.id", "\u{A9}xyz"])
        #expect(Self.plan(.kept).allowlist().knownKeys.contains("mdta:com.apple.quicktime.content.identifier"))
    }

    @Test func anEntryNoListNamesIsKept() {
        let list = Self.plan(.kept).allowlist()
        let inventory = Self.movie(B.box("abcd", [1]), B.metadata([("com.example.new", "1")]))
        #expect(list.violations(in: inventory).contains(.unexpectedItem("mdta:com.example.new")))
        #expect(list.blocking(in: inventory).isEmpty)
        for violation: MovieViolation in [
            .unexpectedBox("moov/abcd"), .unexpectedBox("abcd"), .unexpectedTrack("abcd"), .unexpectedCodec("abcd"),
            .unexpectedName("A"), .unexpectedItem("mdta:com.example.new"),
        ] {
            #expect(list.isUnrecognized(violation), "\(violation)")
        }
    }

    @Test func whatThePolicyKnowsStillStopsTheSave() {
        let list = Self.plan(.kept).allowlist()
        let known = Self.movie(B.metadata([("com.apple.quicktime.make", "Apple"), ("com.apple.quicktime.content.identifier", "A")]))
        #expect(
            list.blocking(in: known) == [
                .unexpectedItem("mdta:com.apple.quicktime.make"), .unexpectedItem("mdta:com.apple.quicktime.content.identifier"),
            ])
        for violation: MovieViolation in [
            .unreadable("a"), .unexpectedBox("name"), .unexpectedItem("\u{A9}xyz"), .unexpectedText("a"), .unexpectedTimecode,
            .unexpectedDate("moov/mvhd"), .noPicture,
        ] {
            #expect(!list.isUnrecognized(violation), "\(violation)")
        }
        let dated = MovieReaderTests.read(B.movie(B.header("mvhd", created: 5), B.picture))
        #expect(list.blocking(in: dated) == [.unexpectedDate("moov/mvhd")])
    }

    /// A room light other than the nominal one could be a measurement of the place: it stops the
    /// save also for an app that keeps entries its lists don't name, in a codec that lists the box
    /// and in one that doesn't, and the person is asked about it by its switch. With the switch on
    /// it passes in both, and the details show it under that switch either way.
    @Test(arguments: [VideoFormat.Codec.proRes422HQ, .hevc]) func aMeasuredRoomLightIsNeverKeptUnasked(codec: VideoFormat.Codec) {
        var list = MovieAllowlist.playable(codec)
        list.unrecognizedEntries = .kept
        let code = MovieAllowlist.codecs(of: codec).sorted()[0]
        func blocking(_ room: [UInt8]) -> [MovieViolation] {
            let entry = B.videoEntry(code, compressor: "", B.box("amve", room))
            return list.blocking(in: MovieReaderTests.read(B.movie(B.header("mvhd"), B.track("vide", entry: entry))))
        }
        #expect(blocking(MovieAllowlist.nominalViewingEnvironment).isEmpty)
        var measured = MovieAllowlist.nominalViewingEnvironment
        measured[3] += 1
        #expect(blocking(measured) == [.unexpectedValue("amve")])
        let plan = MovieMetadataPlanTests.plan([], codec: codec)
        #expect(plan.heldDetails(for: blocking(measured)) == [.setting(.viewingEnvironment)])
        let entry = MovieInventory.SampleEntry(
            codec: code, compressorName: "", extensions: ["amve"], timedKeys: [], logCurveName: nil,
            ambientViewingEnvironments: [measured])
        #expect(!plan.allowlist().accepts(extension: "amve", of: entry))

        let keeping = MovieMetadataPlanTests.plan([.viewingEnvironment], codec: codec)
        let file = MovieReaderTests.read(B.movie(B.header("mvhd"), B.track("vide", entry: B.videoEntry(code, compressor: "", B.box("amve", measured)))))
        #expect(keeping.allowlist().violations(in: file).isEmpty)
        #expect(keeping.allowlist().accepts(extension: "amve", of: entry))
        for plan in [plan, keeping] {
            let shown = VideoDetails(file, plan: plan, hasTimecode: false).entries.first { $0.name.hasSuffix("/amve") }
            #expect(shown?.control == .setting(.viewingEnvironment))
        }
        let nominal = MovieReaderTests.read(
            B.movie(B.header("mvhd"), B.track("vide", entry: B.videoEntry(code, compressor: "", B.box("amve", MovieAllowlist.nominalViewingEnvironment)))))
        let plain = VideoDetails(nominal, plan: keeping, hasTimecode: false).entries.first { $0.name.hasSuffix("/amve") }
        #expect(plain?.control == .alwaysSaved)
    }

    @Test func aListedBoxWithAnotherValueIsNotAccepted() {
        var list = MovieAllowlist.playable(.proRes422HQ)
        func entry(_ name: String?, _ rooms: [[UInt8]] = []) -> MovieInventory.SampleEntry {
            MovieInventory.SampleEntry(
                codec: "apch", compressorName: "", extensions: [], timedKeys: [], logCurveName: name,
                ambientViewingEnvironments: rooms)
        }
        #expect(!list.accepts(extension: "abcd", of: entry(nil)))
        #expect(list.accepts(extension: "amve", of: entry(nil, [MovieAllowlist.nominalViewingEnvironment])))
        #expect(!list.accepts(extension: "amve", of: entry(nil, [[1]])))
        #expect(!list.accepts(extension: "logs", of: entry("A")), "no curve was allowed")
        list.allowLogCurve(.appleLog)
        #expect(list.accepts(extension: "logs", of: entry(VideoFormat.LogCurve.appleLog.movieName)))
        #expect(list.accepts(extension: "logs", of: entry(nil)))
        #expect(!list.accepts(extension: "logs", of: entry("A")))
    }

    @Test func theDetailsMarkWhatIsNotRecognized() {
        let more = B.track("vide", entry: B.videoEntry("wxyz", compressor: "New", B.box("efgh", [1]), B.box("efgh", [1])))
        let bytes = B.movie(
            B.header("mvhd"), B.picture, B.sound, more, B.box("abcd", [1]), B.metadata([("com.example.new", "1")]))
        let details = VideoDetails(MovieReaderTests.read(bytes), plan: Self.plan(.kept), hasTimecode: true)
        func control(_ name: String) -> PhotoDetails.TagEntry.Control? { details.entries.first { $0.name == name }?.control }
        #expect(control("ftyp") == .alwaysSaved)
        #expect(details.entries.first { $0.name == "ftyp" }?.value == "qt  ")
        #expect(control("vide/hvc1") == .alwaysSaved && control("vide/hvc1/hvcC") == .alwaysSaved)
        #expect(control("vide/wxyz") == .notRecognized && control("vide/wxyz/efgh") == .notRecognized)
        #expect(details.entries.filter { $0.name == "vide/wxyz/efgh" }.count == 1)
        #expect(control("moov/abcd") == .notRecognized && control("mdta:com.example.new") == .notRecognized)
        #expect(control("moov/trak") == .alwaysSaved)
        #expect(details.unrecognizedEntryNames.contains("moov/abcd"))
        #expect(Set(details.unrecognizedEntryNames).count == details.unrecognizedEntryNames.count)
        let clean = VideoDetails(Self.movie(), plan: Self.plan(.kept), hasTimecode: true)
        #expect(clean.unrecognizedEntryNames.isEmpty)
    }

    /// A timed key and a handler's name have no box of their own, so they are listed by themselves.
    @Test func aTimedKeyAndAHandlerNameAreMarkedToo() {
        var inventory = Self.movie(), timed = MovieInventory.Track()
        timed.handler = "meta"
        timed.entries = [
            MovieInventory.SampleEntry(
                codec: "mebx", compressorName: "", extensions: [], timedKeys: ["mdta:com.example.timed", "mdta:com.example.timed"],
                logCurveName: nil)
        ]
        inventory.tracks.append(timed)
        inventory.handlerNames.append("Example Handler")
        let details = VideoDetails(inventory, plan: Self.plan(.kept), hasTimecode: true)
        #expect(details.entries.filter { $0.name == "meta/mebx/mdta:com.example.timed" }.map(\.control) == [.notRecognized])
        #expect(details.entries.contains { $0.name == "hdlr" && $0.value == "Example Handler" && $0.control == .notRecognized })
    }

    /// The whole save: the same file is refused by one policy, and saved and marked by the other,
    /// without a copy being made.
    @Test func aRecordingIsSavedWithAnEntryNoListNames() async throws {
        let bytes = B.movie(B.header("mvhd"), B.picture, B.sound, B.box("abcd", [1]))
        let refused = try await RecordingSaverTests.save(bytes, library: RecordingSaverTests.FakeMovieLibrary(), options: Self.plan(.refused).options)
        #expect(refused.result == .failure(.metadataNotAllowed) && !refused.isLeft)
        let library = RecordingSaverTests.FakeMovieLibrary()
        let rewriter = RecordingSaverTests.FakeRewriter(B.clean)
        let kept = try await RecordingSaverTests.save(bytes, library: library, rewriter: rewriter, options: Self.plan(.kept).options)
        let saved = try kept.result.get()
        #expect(saved.contents?.details.unrecognizedEntryNames == ["moov/abcd"])
        #expect(await rewriter.rewrites.isEmpty)
        // What the policy knows still fails, with the entry beside it.
        let known = B.movie(
            B.header("mvhd"), B.picture, B.box("abcd", [1]), B.metadata([("com.apple.quicktime.content.identifier", "A")]))
        let blocked = try await RecordingSaverTests.save(known, library: RecordingSaverTests.FakeMovieLibrary(), options: Self.plan(.kept).options)
        #expect(blocked.result == .failure(.metadataNotAllowed))
    }
}
