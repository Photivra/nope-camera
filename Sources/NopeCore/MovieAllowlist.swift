import Foundation

/// What one recording may carry, and the check of a read-back movie against it (AGENTS.md,
/// "Metadata is allowlisted and verified"; docs/plans/1.3.0.md, 3.2).
///
/// ``playable(_:)`` is what a file needs to play. Everything else, such as a location or a device
/// model, is added only for the details the person turned on.
@_spi(NopeInternals) public struct MovieAllowlist: Equatable, Sendable {
    /// The boxes a file may hold, by path (``MovieInventory/boxes``).
    public var boxes: Set<String>
    /// The kinds of track (``MovieInventory/Track/handler``).
    public var handlers: Set<String>
    /// The codecs of the sample entries.
    public var codecs: Set<String>
    /// The boxes inside a sample entry.
    public var entryExtensions: Set<String>
    /// The metadata items, by key (``MovieInventory/Item/key``), wherever they are.
    public var items: Set<String>
    /// The keys timed metadata tracks may declare.
    public var timedKeys: Set<String>
    /// Whether the movie, track and media headers may hold the time of recording: only while the
    /// person's date detail is on.
    public var allowsHeaderDates: Bool
    /// What the text of an item must be, by key. An item without a rule may hold any value: iOS's
    /// own.
    public var textRules: [String: MetadataAllowlist.TextRule] = [:]
    /// The one timecode track the file must have, or `nil` for a file that must have none.
    public private(set) var timecode: MovieTimecodeTrack?
    /// The names a handler may carry (``MovieInventory/handlerNames``). A handler's name is free
    /// text, so one that isn't listed fails the check.
    ///
    /// **Assumption:** these are the names Core Media gives its handlers, not yet read from a file
    /// an iPhone recorded; device check VS1 confirms or corrects them.
    public var handlerNames: Set<String> = [
        "Core Media Video", "Core Media Audio", "Core Media Time Code", "Core Media Metadata", "Core Media Data Handler",
    ]
    /// The names an encoder may write into a picture's sample entry
    /// (``MovieInventory/SampleEntry/compressorName``); an entry without a name always passes. The
    /// name is free text, so one that isn't listed fails the check.
    ///
    /// **Assumption:** these are the codecs' names as Core Media writes them, not yet read from a
    /// file an iPhone recorded; device check VS1 confirms or corrects them.
    public var compressorNames: Set<String> = [
        "HEVC", "Apple ProRes 422 HQ", "Apple ProRes 422", "Apple ProRes 422 LT", "Apple ProRes 422 Proxy", "Apple ProRes RAW",
        "Apple ProRes RAW HQ",
    ]

    /// The name of the log curve the picture's `logs` box must hold (``MovieInventory/SampleEntry/logCurveName``),
    /// or `nil` for a recording that isn't Log, which may have no such box. The text is compared, because
    /// the box could hold any.
    public private(set) var logCurveName: String?

    /// The keys of metadata items the app's policy knows (``MovieMetadataPolicy/knownKeys``): one of
    /// them in a file without being on ``items`` is blocked, not unrecognized.
    public var knownKeys: Set<String> = []
    /// What happens to a file with an entry that is neither on the list nor known and blocked
    /// (``MovieMetadataPolicy/unrecognizedEntries``).
    public var unrecognizedEntries: UnrecognizedEntries = .refused

    /// The boxes inside a sample entry the list knows and never allows: `name`, a timecode track's
    /// reel name (Apple's QuickTime File Format, "Timecode sample description").
    static let blockedEntryExtensions: Set<String> = ["name"]

    /// The one value an `amve` box may hold (``MovieInventory/SampleEntry/ambientViewingEnvironments``):
    /// 314 lux, x 0.3127, y 0.3290, in units of 0.0001 lux and 0.00002 (ITU-T H.274, "Ambient viewing
    /// environment SEI message").
    ///
    /// iOS wrote exactly this in every standard ProRes recording read so far (iPhone17,2, iOS 27.3.1).
    /// It is the light of a nominal room (100 cd/m² of white, times π, in D65), not a measurement. Any
    /// other value could tell about the place of recording, so it is never kept as an entry the list
    /// doesn't know: it stops the save, or the person is asked (``BlockedEntries/asked``), in every
    /// codec, unless the person keeps the detail (``allowViewingEnvironment()``).
    static let nominalViewingEnvironment: [UInt8] = [0x00, 0x2F, 0xE9, 0xA0, 0x3D, 0x13, 0x40, 0x42]

    /// Creates an allowlist.
    ///
    /// - Parameters:
    ///   - boxes: See ``boxes``.
    ///   - handlers: See ``handlers``.
    ///   - codecs: See ``codecs``.
    ///   - entryExtensions: See ``entryExtensions``.
    ///   - items: See ``items``.
    ///   - timedKeys: See ``timedKeys``.
    ///   - allowsHeaderDates: See ``allowsHeaderDates``.
    public init(
        boxes: Set<String>, handlers: Set<String>, codecs: Set<String>, entryExtensions: Set<String>,
        items: Set<String>, timedKeys: Set<String>, allowsHeaderDates: Bool
    ) {
        self.boxes = boxes
        self.handlers = handlers
        self.codecs = codecs
        self.entryExtensions = entryExtensions
        self.items = items
        self.timedKeys = timedKeys
        self.allowsHeaderDates = allowsHeaderDates
    }

    /// What a file of a format needs to play, and nothing else: the "Needed to play" row of the
    /// video allowlist.
    ///
    /// **Assumption:** the box and codec names come from the specifications, not yet from a file an
    /// iPhone recorded. Device check VS1 dumps one of each format and confirms or corrects them;
    /// until then a real recording may fail this check, which means it is not saved (AGENTS.md,
    /// "Fail closed"), never that something unlisted is.
    ///
    /// - Parameter codec: The codec recorded.
    /// - Returns: The allowlist.
    public static func playable(_ codec: VideoFormat.Codec) -> MovieAllowlist {
        var list = MovieAllowlist(
            boxes: playableBoxes, handlers: ["vide", "soun"],
            codecs: codecs(of: codec).union(VideoDetails.Sound.linearPCM).union([VideoDetails.Sound.lossless, "mp4a"]),
            entryExtensions: [
                // Picture: the decoder's setup, color, clean aperture, pixel shape, fields and gamma.
                "hvcC", "colr", "clap", "pasp", "fiel", "gama",
                // Sound: the decoder's setup and the channels' places.
                "wave", "esds", "chan", VideoDetails.Sound.lossless,
            ], items: [], timedKeys: [], allowsHeaderDates: false)
        // The room a picture is meant to be seen in, with one fixed value: see `nominalViewingEnvironment`.
        if [.proRes422HQ, .proRes422, .proRes422LT, .proRes422Proxy].contains(codec) { list.entryExtensions.insert("amve") }
        return list
    }

    /// The sample entry codes of a codec.
    ///
    /// - Parameter codec: The codec.
    /// - Returns: The codes: `hvc1` and `hev1` for HEVC (ISO/IEC 14496-15, 8.4.1); `apch`, `apcn`,
    ///   `apcs` and `apco` for ProRes 422 HQ, 422, 422 LT and 422 Proxy
    ///   (`kCMVideoCodecType_AppleProRes422HQ`, `...422`, `...422LT` and `...422Proxy`); `aprh` and
    ///   `aprn` for ProRes RAW HQ and ProRes RAW (`kCMVideoCodecType_AppleProResRAWHQ` and
    ///   `...RAW`). A file holds the one codec it was recorded in, so one of another ProRes type
    ///   fails the check.
    static func codecs(of codec: VideoFormat.Codec) -> Set<String> {
        switch codec {
        case .hevc: ["hvc1", "hev1"]
        case .proRes422HQ: ["apch"]
        case .proRes422: ["apcn"]
        case .proRes422LT: ["apcs"]
        case .proRes422Proxy: ["apco"]
        case .proResRAWHQ: ["aprh"]
        case .proResRAW: ["aprn"]
        }
    }

    /// The boxes that say where the samples are, how they are timed and how they are shown.
    private static let playableBoxes: Set<String> = {
        let sampleTable = [
            "stsd", "stts", "ctts", "cslg", "stss", "stps", "sdtp", "stsc", "stsz", "stco", "co64", "sgpd", "sbgp",
            // QuickTime's compact form of `sbgp`, which samples belong to which group (mp4ra.org, "csgm").
            // iOS writes it for HEVC at 60 frames a second and above (iPhone17,2, iOS 27.3.1).
            "csgm",
        ]
        let media = [
            "mdhd", "hdlr", "minf", "minf/vmhd", "minf/smhd", "minf/hdlr", "minf/dinf", "minf/dinf/dref", "minf/stbl",
        ]
        let track = ["tkhd", "tapt", "tapt/clef", "tapt/prof", "tapt/enof", "edts", "edts/elst", "mdia"]
        var boxes = ["ftyp", "wide", "free", "skip", "mdat", "moov", "moov/mvhd", "moov/trak"]
        boxes += track.map { "moov/trak/\($0)" }
        boxes += media.map { "moov/trak/mdia/\($0)" }
        boxes += sampleTable.map { "moov/trak/mdia/minf/stbl/\($0)" }
        return Set(boxes)
    }()

    /// Allows metadata items, with the boxes that hold them, in the movie and in its tracks.
    ///
    /// - Parameter keys: The items' keys (``MovieInventory/Item/key``).
    mutating func allowMetadata(_ keys: Set<String>) {
        items.formUnion(keys)
        for place in ["moov/meta", "moov/trak/meta"] {
            boxes.formUnion([place, "\(place)/hdlr", "\(place)/keys", "\(place)/ilst"])
        }
    }

    /// Allows the box that marks the picture as Log, holding this curve's name and nothing else. A file
    /// without the box passes too: it is the same recording, only not marked.
    ///
    /// - Parameter curve: The curve recorded.
    mutating func allowLogCurve(_ curve: VideoFormat.LogCurve) {
        entryExtensions.insert("logs")
        logCurveName = curve.movieName
    }

    /// Whether an `amve` box passes with any value, in every codec: the person keeps
    /// ``MetadataItem/viewingEnvironment``. `false` accepts the nominal value only.
    var allowsAnyViewingEnvironment = false

    /// Lets an `amve` box pass with whatever it holds, in every codec.
    ///
    /// Privacy rule (AGENTS.md, "Honesty"): a detail that could tie a file to a place is off until
    /// its switch turns it on. Call this only for ``MetadataItem/viewingEnvironment`` turned on.
    mutating func allowViewingEnvironment() {
        allowsAnyViewingEnvironment = true
        entryExtensions.insert("amve")
    }

    /// Asks for one timecode track that starts at a timecode: the track, the picture's reference to
    /// it, and its own media header (Apple's QuickTime File Format, "Timecode media").
    ///
    /// The sample description's `name` box, which can hold a reel's name, stays off the list.
    ///
    /// - Parameter timecode: The timecode.
    mutating func allowTimecode(_ timecode: MovieTimecode) {
        self.timecode = MovieTimecodeTrack(timecode)
        handlers.insert("tmcd")
        codecs.insert("tmcd")
        let header = "moov/trak/mdia/minf/gmhd"
        boxes.formUnion([
            "moov/trak/tref", "moov/trak/tref/tmcd", header, "\(header)/gmin", "\(header)/tmcd", "\(header)/tmcd/tcmi",
        ])
    }

    /// Lists every way a movie breaks the list.
    ///
    /// - Parameter inventory: What the read-back found.
    /// - Returns: The violations; empty means the file passes. A movie without a picture track
    ///   never passes.
    public func violations(in inventory: MovieInventory) -> [MovieViolation] {
        var violations = inventory.problems.map(MovieViolation.unreadable)
        violations += inventory.boxes.filter { !boxes.contains($0) }.map(MovieViolation.unexpectedBox)
        for track in inventory.tracks {
            if !handlers.contains(track.handler) { violations.append(.unexpectedTrack(track.handler)) }
            for entry in track.entries {
                if !codecs.contains(entry.codec) { violations.append(.unexpectedCodec(entry.codec)) }
                if !entry.compressorName.isEmpty, !compressorNames.contains(entry.compressorName) {
                    violations.append(.unexpectedName(entry.compressorName))
                }
                if let name = entry.logCurveName, let logCurveName, name != logCurveName { violations.append(.unexpectedName(name)) }
                if !allowsAnyViewingEnvironment,
                    entry.ambientViewingEnvironments.contains(where: { $0 != Self.nominalViewingEnvironment }) {
                    violations.append(.unexpectedValue("amve"))
                }
                violations += entry.extensions.filter { !entryExtensions.contains($0) }.map(MovieViolation.unexpectedBox)
                violations += entry.timedKeys.filter { !timedKeys.contains($0) }.map(MovieViolation.unexpectedItem)
            }
        }
        violations += inventory.handlerNames.filter { !handlerNames.contains($0) }.map(MovieViolation.unexpectedName)
        if !inventory.tracks.contains(where: { $0.handler == "vide" && !$0.entries.isEmpty }) {
            violations.append(.noPicture)
        }
        violations += inventory.items.filter { !items.contains($0.key) }.map { .unexpectedItem($0.key) }
        for item in inventory.items where items.contains(item.key) && textRules[item.key]?.accepts(item.text) == false {
            violations.append(.unexpectedText(item.key))
        }
        if inventory.tracks.filter({ $0.handler == "tmcd" }).map(\.timecode) != (timecode.map { [$0] } ?? []) {
            violations.append(.unexpectedTimecode)
        }
        if !allowsHeaderDates { violations += inventory.datedHeaders.map(MovieViolation.unexpectedDate) }
        return violations
    }

    /// What stops a file from being saved: every violation, or with ``UnrecognizedEntries/kept`` only
    /// those that aren't an entry the list has never heard of.
    ///
    /// Privacy rule (AGENTS.md, "Metadata"): what the policy knows and the person turned off is never
    /// kept. Only an entry no list names passes, and the file's details mark it.
    ///
    /// - Parameter inventory: What the read-back found.
    /// - Returns: The violations that stop the save; empty means the file is saved.
    public func blocking(in inventory: MovieInventory) -> [MovieViolation] {
        let violations = violations(in: inventory)
        guard unrecognizedEntries == .kept else { return violations }
        return violations.filter { !isUnrecognized($0) }
    }

    /// Whether a violation is an entry the list doesn't know, and not one it knows and blocks.
    ///
    /// - Parameter violation: The violation.
    /// - Returns: `true` for a box, a track, a codec, a name or an item no list names. A file that
    ///   can't be read, a known item, a known box with another value than the list's, a text or a
    ///   timecode that isn't the app's, a date and a missing picture are never unrecognized.
    func isUnrecognized(_ violation: MovieViolation) -> Bool {
        switch violation {
        case .unexpectedBox(let box): !Self.blockedEntryExtensions.contains(box)
        case .unexpectedItem(let key): !knownKeys.contains(key)
        case .unexpectedTrack, .unexpectedCodec, .unexpectedName: true
        case .unreadable, .unexpectedValue, .unexpectedText, .unexpectedTimecode, .unexpectedDate, .noPicture: false
        }
    }

    /// Whether a box inside a sample entry is on the list with a value the list accepts.
    ///
    /// - Parameters:
    ///   - box: The box's four-character type.
    ///   - entry: The sample entry that holds it.
    /// - Returns: `false` for a type that isn't listed, for a `logs` box that names another curve, and
    ///   for an `amve` box that holds anything but the nominal room while the person doesn't keep
    ///   that detail.
    func accepts(extension box: String, of entry: MovieInventory.SampleEntry) -> Bool {
        guard entryExtensions.contains(box) else { return false }
        if box == "logs", let name = entry.logCurveName, let logCurveName, name != logCurveName { return false }
        return box != "amve" || allowsAnyViewingEnvironment
            || entry.ambientViewingEnvironments.allSatisfy { $0 == Self.nominalViewingEnvironment }
    }
}

/// One reason a read-back movie fails its allowlist.
@_spi(NopeInternals) public enum MovieViolation: Hashable, Sendable {
    /// Part of the file couldn't be read, so it can't be shown to be clean.
    case unreadable(String)
    /// A box that isn't on the list, by path.
    case unexpectedBox(String)
    /// A box the list knows holds another value than the one the list accepts, by type.
    case unexpectedValue(String)
    /// A track of a kind that isn't on the list, by handler.
    case unexpectedTrack(String)
    /// A codec that isn't the one recorded.
    case unexpectedCodec(String)
    /// A handler, an encoder or a log curve carries a name that isn't on the list, by that name.
    case unexpectedName(String)
    /// A metadata item that isn't on the list, by key.
    case unexpectedItem(String)
    /// An item the app writes doesn't hold the app's text, by key.
    case unexpectedText(String)
    /// The timecode is missing, starts elsewhere, or shouldn't be there.
    case unexpectedTimecode
    /// A header holds the time of recording while the date detail is off, by path.
    case unexpectedDate(String)
    /// There is no picture track.
    case noPicture
}
