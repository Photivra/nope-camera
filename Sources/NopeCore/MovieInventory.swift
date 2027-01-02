import Foundation

/// Everything a QuickTime or MP4 movie carries beside its samples, as ``MovieReader`` found it.
///
/// It names what is in the file, so it can be compared with a ``MovieAllowlist``. Values are kept
/// only for the tests and for rules about a value; they are never logged (AGENTS.md, "Photos never
/// linger").
@_spi(NopeInternals) public struct MovieInventory: Equatable, Sendable {
    /// One metadata item: a key of a `meta` box, or an entry of a `udta` box.
    public struct Item: Equatable, Sendable {
        /// Where it is, such as `moov/meta` or `moov/udta`.
        public let place: String
        /// Its key: the namespace and name of a `keys` entry, such as
        /// `mdta:com.apple.quicktime.make`, or the four-character type, such as `©xyz`.
        public let key: String
        /// Its value where it is text, or `nil`.
        public let text: String?

        /// Creates an item.
        ///
        /// - Parameters:
        ///   - place: See ``place``.
        ///   - key: See ``key``.
        ///   - text: See ``text``.
        init(place: String, key: String, text: String?) {
            self.place = place
            self.key = key
            self.text = text
        }
    }

    /// One way a track's samples are coded: an entry of its `stsd` box.
    public struct SampleEntry: Equatable, Sendable {
        /// The four-character codec, such as `hvc1`.
        public let codec: String
        /// The name an encoder wrote into a video entry, or empty.
        public let compressorName: String
        /// The four-character types of the boxes inside, in file order, such as `hvcC` and `colr`.
        public let extensions: [String]
        /// The keys a timed metadata entry (`mebx`) declares, as ``Item/key``.
        public let timedKeys: [String]
        /// The channels and the sample rate of a sound entry, or `nil` for any other entry and one
        /// whose numbers can't be right.
        public let sound: VideoDetails.Sound?
        /// What the entry's `logs` box says, the name of the picture's log curve, or `nil` without one.
        public let logCurveName: String?
        /// What each of the entry's `amve` boxes holds, the light of the room the picture is meant to be
        /// seen in, byte for byte; empty bytes for a box that can't be read.
        public let ambientViewingEnvironments: [[UInt8]]

        /// Creates an entry.
        ///
        /// - Parameters:
        ///   - codec: See ``codec``.
        ///   - compressorName: See ``compressorName``.
        ///   - extensions: See ``extensions``.
        ///   - timedKeys: See ``timedKeys``.
        ///   - sound: See ``sound``.
        ///   - logCurveName: See ``logCurveName``.
        ///   - ambientViewingEnvironments: See ``ambientViewingEnvironments``.
        init(
            codec: String, compressorName: String, extensions: [String], timedKeys: [String],
            sound: VideoDetails.Sound? = nil, logCurveName: String? = nil,
            ambientViewingEnvironments: [[UInt8]] = []
        ) {
            self.codec = codec
            self.compressorName = compressorName
            self.extensions = extensions
            self.timedKeys = timedKeys
            self.sound = sound
            self.logCurveName = logCurveName
            self.ambientViewingEnvironments = ambientViewingEnvironments
        }
    }

    /// One track.
    public struct Track: Equatable, Sendable {
        /// The media handler, such as `vide`, `soun`, `tmcd` or `meta`.
        public var handler = ""
        /// Its sample entries.
        public var entries: [SampleEntry] = []
        /// How a timecode track counts and where it starts, or `nil` for any other track and a
        /// timecode that can't be read.
        public var timecode: MovieTimecodeTrack?

        /// Creates a track nothing is known of yet.
        init() {}
    }

    /// The path of the box that holds a movie's Content Credentials: a top-level `uuid` box with the
    /// C2PA identifier `D8FEC3D6-1B0E-483C-9297-5828877EC481` (C2PA 2.2, appendix A.5), as in a HEIF.
    static let contentCredentialsBox = "uuid:d8fec3d61b0e483c92975828877ec481"

    /// The major brand, then the compatible ones, once each.
    public internal(set) var brands: [String] = []
    /// Every box's path from the top of the file, in file order, such as `moov/trak/tkhd`. A `uuid`
    /// box carries its identifier: `uuid:<32 hexadecimal digits>`. A `free` or `skip` box that
    /// holds anything but zeros ends in `:data`.
    public internal(set) var boxes: [String] = []
    /// The tracks, in file order.
    public internal(set) var tracks: [Track] = []
    /// The metadata items, in file order.
    public internal(set) var items: [Item] = []
    /// The paths of the headers that hold a creation or modification time other than zero.
    public internal(set) var datedHeaders: [String] = []
    /// The names handlers carry, such as `Core Media Video`, once each.
    public internal(set) var handlerNames: [String] = []
    /// What couldn't be read. A file with any problem can't be shown to be clean.
    public internal(set) var problems: [String] = []

    /// Creates an empty inventory, which ``MovieReader`` fills.
    init() {}
}
