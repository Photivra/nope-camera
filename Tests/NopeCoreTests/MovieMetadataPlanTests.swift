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

    /// A plan with only these details on.
    static func plan(
        _ items: Set<MetadataItem>, options: MovieMetadataOptions = options(), codec: VideoFormat.Codec = .hevc,
        location: PhotoLocation? = place, owner: String = "Ann", copyright: String = "© Ann", zone: TimeZone = newYork,
        playback: VideoSettings.SlowMotionPlayback? = nil
    ) -> MovieMetadataPlan {
        var settings = MetadataSettings()
        for item in MetadataItem.allCases { settings.set(item, isOn: items.contains(item)) }
        settings.ownerName = owner
        settings.copyrightNotice = copyright
        return MovieMetadataPlan(
            settings: settings, options: options, codec: codec, startedAt: date, timeZone: zone, location: location,
            playback: playback)
    }

    static func texts(_ plan: MovieMetadataPlan) -> [String: String] {
        Dictionary(uniqueKeysWithValues: plan.items.map { ($0.key.replacingOccurrences(of: "com.apple.quicktime.", with: ""), $0.text) })
    }

    // MARK: - Each switch

    /// With every detail off, the list is exactly what a file needs to play.
    @Test func nothingIsWrittenOrKeptByDefault() {
        let plan = Self.plan([])
        #expect(plan.items.isEmpty && plan.keptKeys.isEmpty)
        #expect(plan.allowlist() == .playable(.hevc))
        let empty = Self.plan(Set(MetadataItem.allCases), options: .nothing)
        #expect(empty.items.isEmpty && empty.allowlist() == .playable(.hevc))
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
        (.lensCorrections, []), (.noiseData, []), (.makerNotes, []),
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
        let keys = Self.plan([], codec: .proResRAW).keptKeys
        #expect(keys.count == 2 && keys.allSatisfy { $0.hasPrefix("com.apple.proresraw.whitebalance.bycct.") })
        #expect(Self.plan([], codec: .proRes422HQ).keptKeys.isEmpty)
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
        #expect(plan.allowlist() == .playable(.hevc))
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

    @Test func theAllowlistAsksForTheTimecode() {
        var plan = Self.plan([])
        plan.timecode = MovieTimecode(frameNumber: 7, frameRate: 24)
        #expect(plan.allowlist().timecode == MovieTimecodeTrack(frameRate: 24, sampleCount: 1, firstFrame: 7))
        #expect(plan.allowlist(withTimecode: false) == .playable(.hevc))
        #expect(MovieRewrite(plan).timecode == plan.timecode)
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
    @Test func aClipIsNamedBySceneAndTake() {
        #expect(ClipName.base(scene: "Kitchen", take: 3) == "Kitchen_T3")
        #expect(ClipName.base(scene: "  ", take: 1) == "T1")
        #expect(ClipName.base(scene: "../a/b:c\u{7}", take: 2) == "-a-b-c-_T2")
        #expect(ClipName.base(scene: "..", take: 2) == "T2")
        // A dot behind a space would otherwise lead the name, and the file wouldn't show.
        #expect(ClipName.base(scene: ". .hidden", take: 1) == "hidden_T1")
        #expect(ClipName.base(scene: " . . ", take: 1) == "T1")
        let long = ClipName.base(scene: String(repeating: "👩‍👩‍👧‍👦", count: 40), take: 9999)
        #expect(long.utf8.count <= ClipName.maximumSceneBytes + 6 && long.hasSuffix("👩‍👩‍👧‍👦_T9999"))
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
        var settings = VideoSettings.neutral
        settings.setClipScene("Kitchen")
        settings.advanceClipTake(after: settings.nextClipName)
        #expect(settings.nextClipName == "Kitchen_T2")
        settings.setClipScene("Kitchen")
        #expect(settings.clipTake == 2)
        settings.setClipScene(String(repeating: "a", count: 99))
        #expect(settings.clipTake == 1 && settings.clipScene.count == VideoSettings.maximumSceneLength)
        settings.clipTake = 9999
        settings.advanceClipTake(after: settings.nextClipName)
        #expect(settings.clipTake == 9999)
        #expect(!VideoSettings.offeredTimecodeSources.contains(.midi))
    }
}
