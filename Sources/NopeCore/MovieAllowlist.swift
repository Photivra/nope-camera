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
        MovieAllowlist(
            boxes: playableBoxes, handlers: ["vide", "soun"], codecs: codecs(of: codec).union(["lpcm", "in24", "sowt", "mp4a"]),
            entryExtensions: [
                // Picture: the decoder's setup, color, clean aperture, pixel shape, fields and gamma.
                "hvcC", "colr", "clap", "pasp", "fiel", "gama",
                // Sound: the decoder's setup and the channels' places.
                "wave", "esds", "chan",
            ], items: [], timedKeys: [], allowsHeaderDates: false)
    }

    /// The sample entry codes of a codec.
    ///
    /// - Parameter codec: The codec.
    /// - Returns: The codes: `hvc1` and `hev1` for HEVC (ISO/IEC 14496-15, 8.4.1), `apch` for ProRes
    ///   422 HQ and `aprn`/`aprh` for ProRes RAW and ProRes RAW HQ (Apple's ProRes sample types,
    ///   `kCMVideoCodecType_AppleProResRAW` and `...RAWHQ`).
    static func codecs(of codec: VideoFormat.Codec) -> Set<String> {
        switch codec {
        case .hevc: ["hvc1", "hev1"]
        case .proRes422HQ: ["apch"]
        case .proResRAW: ["aprn", "aprh"]
        }
    }

    /// The boxes that say where the samples are, how they are timed and how they are shown.
    private static let playableBoxes: Set<String> = {
        let sampleTable = [
            "stsd", "stts", "ctts", "cslg", "stss", "stps", "sdtp", "stsc", "stsz", "stco", "co64", "sgpd", "sbgp",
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
                violations += entry.extensions.filter { !entryExtensions.contains($0) }.map(MovieViolation.unexpectedBox)
                violations += entry.timedKeys.filter { !timedKeys.contains($0) }.map(MovieViolation.unexpectedItem)
            }
        }
        if !inventory.tracks.contains(where: { $0.handler == "vide" && !$0.entries.isEmpty }) {
            violations.append(.noPicture)
        }
        violations += inventory.items.filter { !items.contains($0.key) }.map { .unexpectedItem($0.key) }
        if !allowsHeaderDates { violations += inventory.datedHeaders.map(MovieViolation.unexpectedDate) }
        return violations
    }
}

/// One reason a read-back movie fails its allowlist.
@_spi(NopeInternals) public enum MovieViolation: Hashable, Sendable {
    /// Part of the file couldn't be read, so it can't be shown to be clean.
    case unreadable(String)
    /// A box that isn't on the list, by path.
    case unexpectedBox(String)
    /// A track of a kind that isn't on the list, by handler.
    case unexpectedTrack(String)
    /// A codec that isn't the one recorded.
    case unexpectedCodec(String)
    /// A metadata item that isn't on the list, by key.
    case unexpectedItem(String)
    /// A header holds the time of recording while the date detail is off, by path.
    case unexpectedDate(String)
    /// There is no picture track.
    case noPicture
}
