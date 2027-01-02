import Foundation

/// One metadata item a recording may carry: its QuickTime key, and what controls it.
///
/// Stability: stable since 1.3.
///
/// The video counterpart of ``MetadataField``, with the same switches (``MetadataItem``):
/// ``catalog`` lists every one of the documented policy (``MovieMetadataPolicy/documented``), and
/// nothing outside an app's policy is ever written or accepted.
public struct MovieMetadataField: Hashable, Sendable {
    /// What controls a field.
    public enum Group: Hashable, Sendable {
        /// Kept while any of these optional details is on.
        case optional(Set<MetadataItem>)
        /// Always kept in a recording of one of these codecs, which can't be developed without it.
        case needed(Set<VideoFormat.Codec>)
        /// Always written in a recording of a high frame rate (``VideoPlan/isHighFrameRate``), whose
        /// player has to be told whether to slow it down.
        case highFrameRate
    }

    /// The key without its namespace, such as `com.apple.quicktime.make`.
    public let key: String

    /// The switch or the codec that controls the field.
    public let group: Group

    /// Creates a field, for an app's own ``MovieMetadataPolicy``.
    ///
    /// - Parameters:
    ///   - key: The key in QuickTime's `mdta` namespace.
    ///   - group: What controls it.
    public init(_ key: String, _ group: Group) {
        self.key = key
        self.group = group
    }

    /// The key as the read-back names it (``MovieInventory/Item/key``): with the `mdta` namespace.
    var inventoryKey: String { "mdta:\(key)" }
}

extension MovieMetadataField {
    /// Where the recording started, as ISO 6709 text (Apple's QuickTime File Format, "QuickTime
    /// metadata keys"). One point, never a path.
    public static let location = MovieMetadataField("com.apple.quicktime.location.ISO6709", .optional([.location]))
    /// When the recording started.
    public static let creationDate = MovieMetadataField("com.apple.quicktime.creationdate", .optional([.dateAndTime]))
    /// The device's maker, as iOS writes it.
    public static let make = MovieMetadataField("com.apple.quicktime.make", .optional([.cameraMakeAndModel]))
    /// The device's model, as iOS writes it.
    public static let model = MovieMetadataField("com.apple.quicktime.model", .optional([.cameraMakeAndModel]))
    /// The lens's model, as iOS writes it.
    public static let lensModel = MovieMetadataField(
        "com.apple.quicktime.camera.lens_model", .optional([.lensMakeAndModel]))
    /// The app and system that made the file.
    public static let software = MovieMetadataField(
        "com.apple.quicktime.software", .optional([.systemVersion, .appNameAndVersion]))
    /// The person's name, written only when they entered it.
    public static let author = MovieMetadataField("com.apple.quicktime.author", .optional([.nameAndCopyright]))
    /// The person's copyright notice, written only when they entered it.
    public static let copyright = MovieMetadataField("com.apple.quicktime.copyright", .optional([.nameAndCopyright]))

    /// Whether a high frame rate recording is meant to play at the rate recorded (1) or in slow motion
    /// (0) (Apple, `AVMetadataKey.quickTimeMetadataKeyFullFrameRatePlaybackIntent`).
    public static let fullFrameRatePlaybackIntent = MovieMetadataField(
        "com.apple.quicktime.full-frame-rate-playback-intent", .highFrameRate)

    /// Metadata items the package knows and no switch turns on: each ties a file to a device, a place
    /// or another file, or is text iOS can fill in from the person's library.
    ///
    /// The `com.apple.quicktime` keys are those of Apple's `AVMetadataKey` for QuickTime metadata; the
    /// four-character ones are the user data types of Apple's QuickTime File Format ("User data
    /// atoms") that hold a place, a maker, a model, a program and a date. **Assumption:** the list
    /// holds what the documentation names; which of them a camera writes is settled by the device
    /// sweep (docs/TESTING.md, "Entry sweep"). The keys from `live-photo.auto` on are named by
    /// ExifTool's QuickTime Keys table (exiftool.org/TagNames/QuickTime.html, read 2026-12-30), which
    /// lists what its authors found in files, not by Apple's documentation: a Live Photo's pairing
    /// and scores, the Photos variation, the orientation, still image time and detected faces of
    /// timed metadata, the scene's light, and the spatial and style items.
    ///
    /// Three were read from an iPhone's own recordings before the app's copy removed them (iPhone17,2,
    /// iOS 27.3.1, 2026-12-30): Apple's maker notes 74 and 97 on a track, and the segment identifier
    /// of a timed metadata track.
    public static let knownIdentifiers: Set<String> = [
        "com.apple.quicktime.apple-maker-note.74", "com.apple.quicktime.apple-maker-note.97",
        "com.apple.quicktime.segment-identifier",
        "com.apple.quicktime.content.identifier", "com.apple.quicktime.camera.identifier",
        "com.apple.quicktime.location.name", "com.apple.quicktime.location.body",
        "com.apple.quicktime.location.note", "com.apple.quicktime.location.role",
        "com.apple.quicktime.location.date", "com.apple.quicktime.direction.facing",
        "com.apple.quicktime.direction.motion", "com.apple.quicktime.location.accuracy.horizontal",
        "\u{A9}xyz", "\u{A9}mak", "\u{A9}mod", "\u{A9}swr", "\u{A9}day",
        "com.apple.quicktime.live-photo.auto", "com.apple.quicktime.live-photo.vitality-score",
        "com.apple.quicktime.live-photo.vitality-scoring-version", "com.apple.quicktime.live-photo-info",
        "com.apple.photos.variation-identifier", "com.apple.quicktime.still-image-time",
        "com.apple.quicktime.video-orientation", "com.apple.quicktime.detected-face",
        "com.apple.quicktime.detected-face.bounds", "com.apple.quicktime.detected-face.face-id",
        "com.apple.quicktime.detected-face.roll-angle", "com.apple.quicktime.detected-face.yaw-angle",
        "com.apple.quicktime.scene-illuminance", "com.apple.quicktime.spatial.format-version",
        "com.apple.quicktime.spatial.aggressors-seen", "com.apple.quicktime.smartstyle-info",
        "com.apple.quicktime.smartstyle.rendering-version", "com.apple.quicktime.smartstyle.tone",
        "com.apple.quicktime.smartstyle.color", "com.apple.quicktime.smartstyle.intensity",
        "com.apple.quicktime.smartstyle.bypassed", "com.apple.quicktime.smartstyle.cast",
        "com.apple.quicktime.comment", "com.apple.quicktime.description", "com.apple.quicktime.title",
        "com.apple.quicktime.keywords", "com.apple.quicktime.displayname", "com.apple.quicktime.rating.user",
        "com.apple.quicktime.collection.user",
        // User data and item list types that hold a name, a text, a place, a device or another
        // file, by their four-character codes in ExifTool's QuickTime UserData and ItemList tables.
        "\u{A9}cpy", "cprt", "\u{A9}ART", "auth", "\u{A9}aut", "\u{A9}cmt", "\u{A9}nam", "titl", "\u{A9}des", "dscp",
        "desc", "\u{A9}inf", "\u{A9}too", "\u{A9}enc", "\u{A9}fmt", "loci", "clid", "cmid", "cmnm", "clfn", "date", "manu",
        "modl", "reel", "slno", "scen", "shot", "kywd", "keyw", "coll", "urat", "rtng", "XMP_", "fsid", "finm", "ownr",
        "GUID", "tnal", "snal", "cust", "Xtra",
    ]

    /// The fields whose text the app writes and the read-back compares; every other field's value
    /// is iOS's own, kept or removed.
    static let writtenByTheApp: Set<MovieMetadataField> = [
        location, creationDate, software, author, copyright, fullFrameRatePlaybackIntent,
    ]

    /// Every field the documented policy holds (docs/plans/1.3.0.md, 3.2, "The starting video
    /// allowlist").
    ///
    /// **Assumption:** which of these iOS writes, and where, is not documented; device check VS1
    /// dumps a recording of each format. The names are AVFoundation's constants, some of them SMPTE
    /// RDD 18's and ProRes RAW's: `MovieMetadataMappingTests` in `NopeCaptureTests` compares every
    /// one. A wrong name can only
    /// remove an item, never let one through.
    public static let catalog: [MovieMetadataField] = [
        location, creationDate, make, model, software, author, copyright, lensModel, fullFrameRatePlaybackIntent,
        exposure("com.apple.quicktime.camera.focal_length.35mm_equivalent"),
        exposure("com.apple.quicktime.camera.lens_irisfnumber"),
        exposure("com.apple.quicktime.camera.framereadouttimeinmicroseconds"),
        exposure("org.smpte.rdd18.camera.isosensitivity"), exposure("org.smpte.rdd18.camera.shutterspeed_time"),
        exposure("org.smpte.rdd18.camera.shutterspeed_angle"), exposure("org.smpte.rdd18.camera.whitebalance"),
        MovieMetadataField("com.apple.proresraw.whitebalance.bycct.colormatrices", .needed(rawCodecs)),
        MovieMetadataField("com.apple.proresraw.whitebalance.bycct.whitebalancefactors", .needed(rawCodecs)),
    ]

    /// ProRes RAW HQ and ProRes RAW, whose files both need the white balance data to be developed.
    private static let rawCodecs: Set<VideoFormat.Codec> = [.proResRAWHQ, .proResRAW]

    /// A camera value kept with the exposure settings.
    ///
    /// - Parameter key: The key.
    /// - Returns: The field.
    private static func exposure(_ key: String) -> MovieMetadataField {
        MovieMetadataField(key, .optional([.exposureSettings]))
    }
}

/// The metadata a recording may carry: the fields, and the switch of each one (AGENTS.md,
/// "Metadata is allowlisted and verified"). The video counterpart of ``MetadataPolicy``.
///
/// Stability: stable since 1.3.
///
/// What a file needs to play, and the read-back itself, are fixed whatever a policy holds.
public struct MovieMetadataPolicy: Equatable, Sendable {
    /// The fields.
    public var fields: [MovieMetadataField]
    /// The keys of metadata items the policy knows and never saves, whatever the switches say:
    /// identifiers and other items no field covers (``MovieMetadataField/knownIdentifiers``). A key
    /// of ``fields`` whose switch is off is blocked too, without being listed here.
    public var blockedKeys: Set<String>
    /// What happens to a recording that holds an entry the policy doesn't name.
    public var unrecognizedEntries: UnrecognizedEntries
    /// What happens to a recording that still holds a blocked entry that couldn't be removed. The
    /// built-in value refuses it.
    public var blockedEntries: BlockedEntries = .refused

    /// Creates a policy.
    ///
    /// - Parameters:
    ///   - fields: The fields a recording may carry.
    ///   - blockedKeys: See ``blockedKeys``.
    ///   - unrecognizedEntries: See ``unrecognizedEntries``. The built-in value refuses such a
    ///     recording, the most private choice.
    public init(
        fields: [MovieMetadataField], blockedKeys: Set<String> = MovieMetadataField.knownIdentifiers,
        unrecognizedEntries: UnrecognizedEntries = .refused
    ) {
        self.fields = fields
        self.blockedKeys = blockedKeys
        self.unrecognizedEntries = unrecognizedEntries
    }

    /// The documented allowlist: ``MovieMetadataField/catalog``, listed in `docs/PRIVACY.md`.
    public static let documented = MovieMetadataPolicy(fields: MovieMetadataField.catalog)

    /// Every key the policy knows and a recording may not hold while its switch is off, as
    /// ``MovieInventory/Item/key`` names it: the fields' keys and ``blockedKeys``.
    var knownKeys: Set<String> {
        Set(fields.map(\.inventoryKey)).union(blockedKeys.map { $0.count == 4 ? $0 : "mdta:\($0)" })
    }
}

/// What an app decides about the details of its recordings, for everyone (principle 211).
///
/// Stability: stable since 1.3.
///
/// ```swift
/// model.video.metadataOptions = MovieMetadataOptions(
///     policy: .documented, softwareName: "Example Camera", appVersion: "1.3.0", timecodeWithoutDate: .fromZero)
/// ```
public struct MovieMetadataOptions: Equatable, Sendable {
    /// What a recording's timecode does when the person chose the time of day and their Date and
    /// Time detail is off, since the timecode would then say when the video was recorded.
    public enum TimecodeWithoutDate: Equatable, Sendable, CaseIterable {
        /// It counts from zero.
        case fromZero
        /// The recording has none.
        case omitted
        /// It is the time of day all the same.
        case timeOfDay
    }

    /// The fields a recording may carry.
    public let policy: MovieMetadataPolicy
    /// The app's name as written while ``MetadataItem/appNameAndVersion`` is on; empty for none.
    public let softwareName: String
    /// The app's version, written with its name.
    public let appVersion: String
    /// The system's version, written while ``MetadataItem/systemVersion`` is on.
    public let systemVersion: String
    /// See ``TimecodeWithoutDate``.
    public let timecodeWithoutDate: TimecodeWithoutDate
    /// Whether ``VideoSettings/TimecodeSource/recordRun`` goes on counting while the person's Date and
    /// Time detail is off. It then says how much was recorded since the counter was last reset, never when. With
    /// `false`, such a recording follows ``timecodeWithoutDate-swift.property`` like one with the time of day.
    public let keepsRecordRunWithoutDate: Bool

    /// Creates options.
    ///
    /// - Parameters:
    ///   - policy: See ``policy``.
    ///   - softwareName: See ``softwareName``.
    ///   - appVersion: See ``appVersion``.
    ///   - systemVersion: See ``systemVersion``. Defaults to the version of the running system.
    ///   - timecodeWithoutDate: See ``timecodeWithoutDate-swift.property``.
    ///   - keepsRecordRunWithoutDate: See ``keepsRecordRunWithoutDate``. Defaults to `false`, the more
    ///     private choice.
    public init(
        policy: MovieMetadataPolicy, softwareName: String, appVersion: String,
        systemVersion: String = Self.runningSystemVersion, timecodeWithoutDate: TimecodeWithoutDate,
        keepsRecordRunWithoutDate: Bool = false
    ) {
        self.policy = policy
        self.softwareName = softwareName
        self.appVersion = appVersion
        self.systemVersion = systemVersion
        self.timecodeWithoutDate = timecodeWithoutDate
        self.keepsRecordRunWithoutDate = keepsRecordRunWithoutDate
    }

    /// Whether a recording with a timecode source counts on from ``VideoModel/recordRun``. An interface
    /// shows the next start only then.
    ///
    /// - Parameters:
    ///   - source: The person's choice (``VideoSettings/timecode``).
    ///   - settings: The details the person keeps in each file.
    /// - Returns: `true` for Record Run, unless the Date and Time detail is off and sets it aside.
    public func countsRecordRun(_ source: VideoSettings.TimecodeSource, settings: MetadataSettings) -> Bool {
        source == .recordRun
            && (settings.isOn(.dateAndTime) || keepsRecordRunWithoutDate || timecodeWithoutDate == .timeOfDay)
    }

    /// Nothing but what a file needs to play: what a camera uses until the app sets its own.
    public static let nothing = MovieMetadataOptions(
        policy: MovieMetadataPolicy(fields: []), softwareName: "", appVersion: "", systemVersion: "",
        timecodeWithoutDate: .omitted)

    /// The running system's version, such as `27.2.1`, or `27.2` without a patch number.
    public static var runningSystemVersion: String {
        text(of: ProcessInfo.processInfo.operatingSystemVersion)
    }

    /// A system version as text.
    ///
    /// - Parameter version: The version.
    /// - Returns: The text, without a patch number of zero.
    static func text(of version: OperatingSystemVersion) -> String {
        let short = "\(version.majorVersion).\(version.minorVersion)"
        return version.patchVersion == 0 ? short : "\(short).\(version.patchVersion)"
    }
}
