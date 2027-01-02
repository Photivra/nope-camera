import Foundation
import Testing

@testable @_spi(NopeInternals) import NopeCore

/// The details a recording may carry, for each switch (docs/PRIVACY.md, "Video").
struct MovieMetadataPlanTests {
    typealias Without = MovieMetadataOptions.TimecodeWithoutDate

    /// 2026-12-23 19:03:07.5 UTC.
    static let date = Date(timeIntervalSince1970: 1_798_052_587.5)
    static let newYork = TimeZone(identifier: "America/New_York")!
    static let place = PhotoLocation(latitude: 27.5916, longitude: 86.564, altitude: 8850)

    static func options(
        name: String = "Example", version: String = "1.3.0", system: String = "27.2", without: Without = .fromZero
    ) -> MovieMetadataOptions {
        MovieMetadataOptions(
            policy: .documented, softwareName: name, appVersion: version, systemVersion: system, timecodeWithoutDate: without)
    }

    /// What an HEVC file needs to play, with what the plan's policy knows and how it treats an entry
    /// it doesn't.
    static func playable(_ plan: MovieMetadataPlan) -> MovieAllowlist {
        var list = MovieAllowlist.playable(.hevc)
        list.knownKeys = plan.options.policy.knownKeys
        list.unrecognizedEntries = plan.options.policy.unrecognizedEntries
        return list
    }

    /// A plan with only these details on.
    static func plan(
        _ items: Set<MetadataItem>, options: MovieMetadataOptions = options(), codec: VideoFormat.Codec = .hevc,
        location: PhotoLocation? = place, owner: String = "Ann", copyright: String = "© Ann", zone: TimeZone = newYork,
        playback: VideoSettings.SlowMotionPlayback? = nil, logCurve: VideoFormat.LogCurve? = nil
    ) -> MovieMetadataPlan {
        var settings = MetadataSettings()
        for item in MetadataItem.allCases { settings.set(item, isOn: items.contains(item)) }
        settings.ownerName = owner
        settings.copyrightNotice = copyright
        return MovieMetadataPlan(
            settings: settings, options: options, codec: codec, startedAt: date, timeZone: zone, location: location,
            playback: playback, logCurve: logCurve)
    }

    static func texts(_ plan: MovieMetadataPlan) -> [String: String] {
        Dictionary(uniqueKeysWithValues: plan.items.map { ($0.key.replacingOccurrences(of: "com.apple.quicktime.", with: ""), $0.text) })
    }

    // MARK: - Each switch

    /// With every detail off, the list is exactly what a file needs to play.
    @Test func nothingIsWrittenOrKeptByDefault() {
        let plan = Self.plan([])
        #expect(plan.items.isEmpty && plan.keptKeys.isEmpty)
        #expect(plan.allowlist() == Self.playable(plan))
        let empty = Self.plan(Set(MetadataItem.allCases), options: .nothing)
        // The one detail that is no metadata item, the viewing environment, still follows its switch.
        var withAnyRoom = Self.playable(empty)
        withAnyRoom.allowViewingEnvironment()
        #expect(empty.items.isEmpty && empty.allowlist() == withAnyRoom)
    }

    /// Exactly these keys for each switch alone.
    @Test(arguments: [
        (MetadataItem.location, ["location.ISO6709"]), (.dateAndTime, ["creationdate"]), (.timeZone, []),
        (.cameraMakeAndModel, ["make", "model"]), (.lensMakeAndModel, ["camera.lens_model"]),
        (
            .exposureSettings,
            [
                "camera.focal_length.35mm_equivalent", "camera.framereadouttimeinmicroseconds", "camera.lens_irisfnumber",
                "org.smpte.rdd18.camera.isosensitivity", "org.smpte.rdd18.camera.shutterspeed_angle",
                "org.smpte.rdd18.camera.shutterspeed_time", "org.smpte.rdd18.camera.whitebalance",
            ]
        ), (.systemVersion, ["software"]), (.appNameAndVersion, ["software"]), (.nameAndCopyright, ["author", "copyright"]),
        (.lensCorrections, []), (.noiseData, []), (.makerNotes, []), (.viewingEnvironment, []),
    ])
    func eachSwitchKeepsItsOwnKeys(item: MetadataItem, keys: [String]) {
        let plan = Self.plan([item])
        let full = keys.map { $0.hasPrefix("org.") ? $0 : "com.apple.quicktime.\($0)" }
        #expect(plan.keptKeys.sorted() == full.sorted())
        #expect(plan.allowlist().items.sorted() == full.map { "mdta:\($0)" }.sorted())
        #expect(plan.allowlist().timedKeys.isEmpty && !plan.allowlist().allowsHeaderDates)
    }

    /// The white balance tables ProRes RAW is developed with stay whatever the switches say.
    @Test func rawKeepsWhatDevelopingNeeds() {
        for codec in VideoFormat.Codec.allCases {
            let keys = Self.plan([], codec: codec).keptKeys
            #expect(keys.count == (codec.isRAW ? 2 : 0), "\(codec)")
            #expect(keys.allSatisfy { $0.hasPrefix("com.apple.proresraw.whitebalance.bycct.") })
        }
    }

    /// A high frame rate recording says how it is meant to be played, whatever the switches say: Apple's
    /// 1 is the rate recorded, 0 slow motion.
    @Test(arguments: [(VideoSettings.SlowMotionPlayback.atRateRecorded, 1), (.markedAsSlowMotion, 0)])
    func aHighFrameRateSaysHowItPlays(playback: VideoSettings.SlowMotionPlayback, value: Int) {
        let key = "com.apple.quicktime.full-frame-rate-playback-intent"
        let plan = Self.plan([], playback: playback)
        #expect(plan.items == [MovieMetadataItem(key: key, number: value)] && plan.keptKeys == [key])
        #expect(plan.items.map(\.text) == [String(value)])
        #expect(plan.allowlist().textRules["mdta:\(key)"] == .exactly(String(value)))
        #expect(Self.plan([], options: .nothing, playback: playback).items.isEmpty, "the app's policy leaves it out")
    }

    /// The app writes only what it knows; the device's model and the exposure stay iOS's own.
    @Test func theAppsTextsAreWrittenAndCompared() {
        let plan = Self.plan(Set(MetadataItem.allCases))
        #expect(
            Self.texts(plan) == [
                "location.ISO6709": "+27.59160+086.56400+8850.000/", "creationdate": "2026-12-23T14:03:07-0500",
                "software": "Example 1.3.0 (27.2)", "author": "Ann", "copyright": "© Ann",
            ])
        let rules = plan.allowlist().textRules
        #expect(rules.count == 5 && rules["mdta:com.apple.quicktime.author"] == .exactly("Ann"))
        #expect(plan.allowlist().allowsHeaderDates)
    }

    /// A detail that is on without a value isn't left to iOS to fill in.
    @Test func whatTheAppDoesntKnowIsNotKept() {
        let plan = Self.plan(
            [.location, .nameAndCopyright, .systemVersion], options: Self.options(system: ""), location: nil, owner: "",
            copyright: "")
        #expect(plan.items.isEmpty && plan.keptKeys.isEmpty)
        #expect(plan.allowlist() == Self.playable(plan))
    }

    @Test func theSoftwareIsTheAppTheSystemOrBoth() {
        func software(_ items: Set<MetadataItem>, _ options: MovieMetadataOptions = Self.options()) -> String? {
            Self.texts(Self.plan(items, options: options))["software"]
        }
        #expect(software([.appNameAndVersion]) == "Example 1.3.0")
        #expect(software([.systemVersion]) == "27.2")
        #expect(software([.appNameAndVersion, .systemVersion], Self.options(name: "")) == "27.2")
        #expect(software([.appNameAndVersion], Self.options(version: "")) == "Example")
    }

    // MARK: - Values

    /// Without the Time Zone detail the text has no offset, and no header may hold a UTC time.
    @Test func aDateHasItsZoneOnlyWhenKept() throws {
        let local = Self.plan([.dateAndTime])
        #expect(Self.texts(local) == ["creationdate": "2026-12-23T14:03:07"])
        #expect(!local.allowlist().allowsHeaderDates)
        let both = Self.plan([.dateAndTime, .timeZone], zone: try #require(TimeZone(identifier: "Asia/Kolkata")))
        #expect(Self.texts(both) == ["creationdate": "2026-12-24T00:33:07+0530"])
        #expect(both.allowlist().allowsHeaderDates)
        var undated = Self.options()
        undated = MovieMetadataOptions(
            policy: MovieMetadataPolicy(fields: [.make]), softwareName: undated.softwareName, appVersion: "",
            timecodeWithoutDate: .omitted)
        #expect(!Self.plan([.dateAndTime, .timeZone], options: undated).allowlist().allowsHeaderDates)
    }

    @Test func aLocationIsOnePoint() {
        let south = PhotoLocation(latitude: -5.25, longitude: -70.125, altitude: nil)
        #expect(MovieMetadataPlan.iso6709(south) == "-05.25000-070.12500/")
        let sea = PhotoLocation(latitude: 0, longitude: 0, altitude: -3.5)
        #expect(MovieMetadataPlan.iso6709(sea) == "+00.00000+000.00000-003.500/")
    }

    @Test func aSystemVersionLeavesOutAPatchOfZero() {
        typealias Version = OperatingSystemVersion
        #expect(MovieMetadataOptions.text(of: Version(majorVersion: 27, minorVersion: 2, patchVersion: 0)) == "27.2")
        #expect(MovieMetadataOptions.text(of: Version(majorVersion: 27, minorVersion: 2, patchVersion: 1)) == "27.2.1")
        #expect(!MovieMetadataOptions.runningSystemVersion.isEmpty)
    }

    // MARK: - Timecode

    /// Privacy: the time of day is in the file only while the date detail is on, or the app says so.
    @Test func aTimecodeTellsTheTimeOnlyWithTheDate() {
        func text(_ source: VideoSettings.TimecodeSource, _ items: Set<MetadataItem>, _ without: Without) -> String? {
            Self.plan(items, options: Self.options(without: without)).timecode(source, frameRate: 30, at: Self.date)?.text
        }
        for without in Without.allCases {
            #expect(text(.fromZero, [], without) == "00:00:00:00")
            #expect(text(.fromZero, [.dateAndTime], without) == "00:00:00:00")
            #expect(text(.timeOfDay, [.dateAndTime], without) == "14:03:07:15")
        }
        #expect(text(.timeOfDay, [], .fromZero) == "00:00:00:00")
        #expect(text(.timeOfDay, [], .omitted) == nil)
        #expect(text(.timeOfDay, [], .timeOfDay) == "14:03:07:15")
        #expect(text(.midi, [.dateAndTime], .fromZero) == "14:03:07:15")
    }

    /// A Log recording's file may name its own curve, and no other recording's file may name any.
    @Test(arguments: VideoFormat.allCases) func theAllowlistTakesTheRecordingsLogCurve(format: VideoFormat) {
        let list = Self.plan([], codec: format.codec, logCurve: format.logCurve).allowlist()
        #expect(list.logCurveName == format.logCurve?.movieName)
        #expect(list.entryExtensions.contains("logs") == (format.logCurve != nil))
    }

    @Test func theAllowlistAsksForTheTimecode() {
        var plan = Self.plan([])
        plan.timecode = MovieTimecode(frameNumber: 7, frameRate: 24)
        #expect(plan.allowlist().timecode == MovieTimecodeTrack(frameRate: 24, sampleCount: 1, firstFrame: 7))
        #expect(plan.allowlist(withTimecode: false) == Self.playable(plan))
        #expect(MovieRewrite(plan).timecode == plan.timecode)
        plan.timecode = MovieTimecode(frameNumber: 7, frameRate: .fps59_94)
        #expect(plan.allowlist().timecode == MovieTimecodeTrack(frameRate: 60, isDropFrame: true, sampleCount: 1, firstFrame: 7))
    }
}

/// Counting hours, minutes, seconds and frames.
struct MovieTimecodeTests {
    @Test func aFrameNumberIsReadAsATimecode() {
        let timecode = MovieTimecode(frameNumber: ((1 * 60 + 30) * 60 + 15) * 24 + 7, frameRate: 24)
        #expect(timecode.text == "01:30:15:07")
        #expect(timecode.hours == 1 && timecode.minutes == 30 && timecode.seconds == 15 && timecode.frames == 7)
        #expect(MovieTimecode(frameNumber: 119, frameRate: 120).text == "00:00:00:119")
    }

    @Test func itStartsAgainAfterADay() {
        let last = MovieTimecode(frameNumber: -1, frameRate: 30)
        #expect(last.text == "23:59:59:29")
        #expect(last.advanced(by: .milliseconds(34)).text == "00:00:00:00")
        #expect(last.advanced(by: .seconds(3 * 86_400)) == last)
        #expect(last.advanced(by: .seconds(-5)) == last)
        #expect(MovieTimecode(frameNumber: 3, frameRate: 0).text == "00:00:03:00")
    }

    /// Drop-frame timecode leaves out the first numbers of every minute but each tenth (SMPTE ST 12-1).
    @Test(arguments: [
        (.fps29_97, 1799, "00:00:59;29"), (.fps29_97, 1800, "00:01:00;02"), (.fps29_97, 3597, "00:01:59;29"),
        (.fps29_97, 3598, "00:02:00;02"), (.fps29_97, 17_981, "00:09:59;29"), (.fps29_97, 17_982, "00:10:00;00"),
        (.fps29_97, 19_782, "00:11:00;02"), (.fps29_97, 107_892, "01:00:00;00"), (.fps29_97, -1, "23:59:59;29"),
        (.fps59_94, 3599, "00:00:59;59"), (.fps59_94, 3600, "00:01:00;04"), (.fps59_94, 35_964, "00:10:00;00"),
        (.fps59_94, 5_178_815, "23:59:59;59"), (.fps59_94, 5_178_816, "00:00:00;00"),
        // 23.98 leaves out none.
        (.fps23_98, 1440, "00:01:00:00"), (.fps23_98, 24 * 86_400 - 1, "23:59:59:23"),
    ] as [(VideoFrameRate, Int, String)])
    func dropFrameTimecodeLeavesNumbersOut(rate: VideoFrameRate, frame: Int, text: String) {
        #expect(MovieTimecode(frameNumber: frame, frameRate: rate).text == text)
    }

    /// Each frame of a day has the number after the last one's, but for the ones left out.
    @Test func everyNumberFollowsTheLast() {
        var last = MovieTimecode(frameNumber: 0, frameRate: .fps29_97), skipped = 0
        for frame in 1..<107_892 {
            let next = MovieTimecode(frameNumber: frame, frameRate: .fps29_97)
            let step = next.secondOfDay * 30 + next.frames - last.secondOfDay * 30 - last.frames
            if step == 3 { skipped += 1 } else if step != 1 { Issue.record("\(last.text) to \(next.text)") }
            last = next
        }
        #expect(skipped == 54, "every minute of the hour but six")
    }

    /// The time of day stays with the clock at 29.97 and 59.94; at 23.98 the start does.
    @Test(arguments: [.fps29_97, .fps59_94] as [VideoFrameRate]) func dropFrameTimecodeStaysWithTheClock(rate: VideoFrameRate) {
        for second in stride(from: 0, to: 86_400, by: 977) {
            let timecode = MovieTimecode(timeOfDay: Date(timeIntervalSince1970: Double(second) + 0.5), in: .gmt, frameRate: rate)
            let shown = Double(timecode.secondOfDay) + Double(timecode.frames) / Double(rate.countedFrames)
            #expect(abs(shown - Double(second) - 0.5) < 0.2, "\(timecode.text)")
        }
        let start = MovieTimecode(timeOfDay: Date(timeIntervalSince1970: 0), in: .gmt, frameRate: rate)
        #expect(start.advanced(by: .seconds(3600)).text == "01:00:00;00")
    }

    @Test func aFilmRateStartsAtTheClocksTimeAndCountsTwentyFour() {
        let noon = MovieTimecode(timeOfDay: Date(timeIntervalSince1970: 43_200.5), in: .gmt, frameRate: .fps23_98)
        #expect(noon.text == "12:00:00:12" && !noon.isDropFrame)
        // An hour has 86,313 frames, 87 fewer than the 86,400 numbers of an hour of timecode.
        let zero = MovieTimecode(frameNumber: 0, frameRate: .fps23_98)
        #expect(zero.advanced(by: .seconds(3600)).frameNumber == 86_313)
        #expect(zero.advanced(by: .seconds(3600)).text == "00:59:56:09")
    }

    @Test func theTimeOfDayIsTheZones() throws {
        let zone = try #require(TimeZone(identifier: "Asia/Kolkata"))
        #expect(MovieTimecode(timeOfDay: MovieMetadataPlanTests.date, in: zone, frameRate: 60).text == "00:33:07:30")
        // Before 1970, and with a rate that isn't one.
        let old = MovieTimecode(timeOfDay: Date(timeIntervalSince1970: -1), in: .gmt, frameRate: 0)
        #expect(old.text == "23:59:59:00")
    }
}

/// The names of recordings.
struct ClipNameTests {
    /// The name of a clip with these parts.
    static func name(
        camera: String = "", reel: Int = 1, scene: String, take: Int, pattern: ClipNamePattern = VideoFixture.clipNames
    ) -> String {
        var settings = VideoSettings.neutral
        settings.clipCamera = camera
        settings.clipReel = reel
        settings.clipScene = scene
        settings.clipTake = take
        return pattern.name(for: settings)
    }

    @Test func aClipIsNamedBySceneAndTake() {
        #expect(Self.name(scene: "Kitchen", take: 3) == "Kitchen_T3")
        #expect(Self.name(scene: "  ", take: 1) == "T1")
        #expect(Self.name(scene: "../a/b:c\u{7}", take: 2) == "-a-b-c-_T2")
        #expect(Self.name(scene: "..", take: 2) == "T2")
        // A dot behind a space would otherwise lead the name, and the file wouldn't show.
        #expect(Self.name(scene: ". .hidden", take: 1) == "hidden_T1")
        #expect(Self.name(scene: " . . ", take: 1) == "T1")
        let long = Self.name(camera: "A", reel: 999, scene: String(repeating: "👩‍👩‍👧‍👦", count: 40), take: 9999)
        #expect(long.utf8.count <= ClipName.maximumSceneBytes + 11 && long.hasSuffix("👩‍👩‍👧‍👦_T9999"))
    }

    /// The camera and its reel come first; without a camera the reel isn't used.
    @Test func aCameraAndItsReelComeFirst() {
        #expect(Self.name(camera: "A", scene: "Kitchen", take: 3) == "A001_Kitchen_T3")
        #expect(Self.name(camera: "Z", reel: 12, scene: "", take: 1) == "Z012_T1")
        #expect(Self.name(camera: "B", reel: 999, scene: "Hall", take: 2) == "B999_Hall_T2")
        #expect(Self.name(reel: 12, scene: "Kitchen", take: 3) == "Kitchen_T3")
        for refused in ["a", "AB", "/", ".", "É", "1"] {
            #expect(Self.name(camera: refused, scene: "Kitchen", take: 3) == "Kitchen_T3", "\(refused)")
        }
        #expect(VideoSettings.clipCameraLetters.count == 26)
    }

    /// An app's own pattern, with nothing in it that a file's name can't hold.
    @Test func anAppChoosesThePattern() {
        let own = ClipNamePattern(reelDigits: 2, takePrefix: "Take-", goodTakeSuffix: "-OK")
        #expect(Self.name(camera: "C", reel: 7, scene: "Hall", take: 4, pattern: own) == "C07_Hall_Take-4")
        #expect(Self.name(camera: "C", reel: 123, scene: "Hall", take: 4, pattern: own) == "C123_Hall_Take-4")
        let unsafe = ClipNamePattern(reelDigits: 9, takePrefix: "../é", goodTakeSuffix: "/. 123456789")
        #expect(unsafe.reelDigits == 3 && unsafe.takePrefix.isEmpty && unsafe.goodTakeSuffix == "12345678")
        #expect(ClipNamePattern(reelDigits: 0, takePrefix: "", goodTakeSuffix: "").reelDigits == 1)
    }

    @Test func aTakenNameGetsANumber() {
        let taken: Set<String> = ["A_T1", "A_T1 2"]
        #expect(ClipName.free("A_T1", isTaken: taken.contains) == "A_T1 3")
        #expect(ClipName.free("A_T2", isTaken: taken.contains) == "A_T2")
    }

    /// As a photo's: the date only when the file holds it, and Neutral File Names is off.
    @Test func otherRecordingsAreNamedByTheirDate() {
        func name(_ text: String?, neutral: Bool = false) -> String {
            var inventory = MovieInventory(reading: MovieData([]))
            if let text { inventory.items = [.init(place: "moov/meta", key: "mdta:com.apple.quicktime.creationdate", text: text)] }
            return ClipName.base(for: inventory, neutral: neutral, random: { "RANDOM" })
        }
        #expect(name("2026-12-23T14:03:07-0500") == "2026-12-23 14.03.07")
        #expect(name("2026-12-23T14:03:07", neutral: true) == "RANDOM")
        #expect(name("2026") == "RANDOM" && name(nil) == "RANDOM")
    }

    @Test func aNewSceneStartsAtTakeOne() {
        let pattern = VideoFixture.clipNames
        var settings = VideoSettings.neutral
        settings.setClipScene("Kitchen")
        settings.advanceClipTake(after: pattern.name(for: settings), pattern: pattern)
        #expect(pattern.name(for: settings) == "Kitchen_T2")
        settings.setClipScene("Kitchen")
        #expect(settings.clipTake == 2)
        settings.setClipScene(String(repeating: "a", count: 99))
        #expect(settings.clipTake == 1 && settings.clipScene.count == VideoSettings.maximumSceneLength)
        settings.clipTake = 9999
        settings.advanceClipTake(after: pattern.name(for: settings), pattern: pattern)
        #expect(settings.clipTake == 9999)
        #expect(VideoSettings.offeredTimecodeSources == [.timeOfDay, .fromZero, .recordRun], "MIDI isn't read yet")
    }
}
