import Foundation

/// "What's in this video": the facts about one recording the app just saved, read back from the
/// saved file (issue #22; docs/design/release-1.3-ux.md, section 7).
///
/// Stability: stable since 1.3.
///
/// The video counterpart of ``PhotoDetails``. ``RecordingSaver`` builds it from the read-back the
/// file passed; only ``microphone`` comes from the camera, because the file doesn't hold it. A value
/// the file doesn't hold is `nil` or missing, never estimated.
///
/// Privacy: built in memory for a recording that was just saved and shown on screen only; nothing is
/// logged, stored or copied (docs/PRIVACY.md, "Last photo and its details").
public struct VideoDetails: Equatable, Sendable {
    /// A recording's sound track.
    public struct Sound: Equatable, Sendable {
        /// The number of channels: 1 is mono, 2 is stereo.
        public let channelCount: Int
        /// The samples in a second, in hertz, such as 48,000.
        public let sampleRate: Double
        /// How the samples are coded: the type of the file's sample entry, such as `lpcm` for Linear PCM,
        /// `alac` for Apple Lossless or `mp4a` for AAC.
        public let codec: String

        /// Whether the samples are Linear PCM, which isn't compressed: `lpcm`, or one of QuickTime's
        /// older names for it that a recording may hold (``MovieAllowlist/playable(_:)``).
        public var isUncompressed: Bool { Self.linearPCM.contains(codec) }

        /// Whether the samples are stored as Apple Lossless: compressed, and the same again when played.
        public var isLossless: Bool { codec == Self.lossless }

        /// The sample entry types of Linear PCM (Apple's QuickTime File Format, "Sound sample
        /// descriptions").
        static let linearPCM: Set<String> = ["lpcm", "twos", "sowt", "in24", "in32", "fl32", "fl64"]

        /// The sample entry type of Apple Lossless, which is compressed and loses nothing
        /// (`kAudioFormatAppleLossless`, `CoreAudioBaseTypes.h`).
        static let lossless = "alac"

        /// Describes a sound track.
        ///
        /// - Parameters:
        ///   - channelCount: See ``channelCount``.
        ///   - sampleRate: See ``sampleRate``.
        ///   - codec: See ``codec``.
        public init(channelCount: Int, sampleRate: Double, codec: String) {
            self.channelCount = channelCount
            self.sampleRate = sampleRate
            self.codec = codec
        }
    }

    /// The microphone a recording started with. Its name is left out: the file doesn't hold it.
    public struct MicrophoneUse: Equatable, Sendable {
        /// The kind of microphone.
        public let kind: Microphone.Kind
        /// Its input gain, 0 to 1, or `nil` where the app can't set it.
        public let inputGain: Double?

        /// Describes a microphone.
        ///
        /// - Parameters:
        ///   - kind: See ``kind``.
        ///   - inputGain: See ``inputGain``.
        public init(kind: Microphone.Kind, inputGain: Double?) {
            self.kind = kind
            self.inputGain = inputGain
        }
    }

    /// One thing the file holds: a metadata item, a track or a part of the file.
    public struct Entry: Equatable, Sendable, Identifiable {
        /// Where an entry is.
        public enum Place: CaseIterable, Equatable, Sendable {
            /// The metadata items.
            case metadata
            /// The tracks and how they are coded.
            case tracks
            /// The boxes the file is made of.
            case fileStructure
            /// The Content Credentials signature.
            case contentCredentials
        }

        /// The entry's place in the list, from 0.
        public let id: Int
        /// Its name in the file, such as `com.apple.quicktime.make` or `moov/trak`. Not translated.
        public let name: String
        /// Where it is.
        public let place: Place
        /// Its text in the file, or `nil` when it has none.
        public let value: String?
        /// What decides whether it is saved.
        public let control: PhotoDetails.TagEntry.Control

        /// Describes an entry.
        ///
        /// - Parameters:
        ///   - id: See ``id``.
        ///   - name: See ``name``.
        ///   - place: See ``place``.
        ///   - value: See ``value``.
        ///   - control: See ``control``.
        public init(id: Int, name: String, place: Place, value: String?, control: PhotoDetails.TagEntry.Control) {
            self.id = id
            self.name = name
            self.place = place
            self.value = value
            self.control = control
        }

        /// Whether an interface hides the value until the person asks: a location.
        public var hidesValue: Bool { value != nil && control == .setting(.location) }
    }

    /// When the recording started, by the device's clock. In memory only; the file holds it only
    /// while its detail is on.
    public let startedAt: Date
    /// The sound track, or `nil` for a recording without one.
    public let sound: Sound?
    /// The first frame's timecode, or `nil` for a recording without one.
    public let timecode: MovieTimecode?
    /// Whether ``timecode`` goes on from the recording before (``RecordRun``).
    public internal(set) var countsRecordRun = false
    /// The device's maker and model as the file holds them, or `nil`.
    public let camera: String?
    /// The lens's model as the file holds it, or `nil`.
    public let lensModel: String?
    /// What happened to each detail a video can hold, in the order Settings lists them.
    public let items: [PhotoDetails.ItemReceipt]
    /// Everything the file holds.
    public let entries: [Entry]
    /// The microphone the recording started with, or `nil` without sound and where it isn't known.
    public internal(set) var microphone: MicrophoneUse?

    /// Describes a recording.
    ///
    /// - Parameters:
    ///   - startedAt: See ``startedAt``.
    ///   - sound: See ``sound-swift.property``.
    ///   - timecode: See ``timecode``.
    ///   - camera: See ``camera``.
    ///   - lensModel: See ``lensModel``.
    ///   - items: See ``items``.
    ///   - entries: See ``entries``.
    ///   - microphone: See ``microphone``.
    public init(
        startedAt: Date, sound: Sound?, timecode: MovieTimecode?, camera: String?, lensModel: String?,
        items: [PhotoDetails.ItemReceipt], entries: [Entry], microphone: MicrophoneUse?
    ) {
        self.startedAt = startedAt
        self.sound = sound
        self.timecode = timecode
        self.camera = camera
        self.lensModel = lensModel
        self.items = items
        self.entries = entries
        self.microphone = microphone
    }
}

extension VideoDetails {
    /// Builds the details of a file that passed its read-back.
    ///
    /// - Parameters:
    ///   - inventory: What the read-back found.
    ///   - plan: What the file was allowed to hold.
    ///   - hasTimecode: Whether the file has the plan's timecode.
    init(_ inventory: MovieInventory, plan: MovieMetadataPlan, hasTimecode: Bool) {
        startedAt = plan.startedAt
        sound = inventory.tracks.lazy.flatMap(\.entries).compactMap(\.sound).first
        timecode = hasTimecode ? plan.timecode : nil
        countsRecordRun = hasTimecode && plan.countsRecordRun
        camera = Self.camera(in: inventory)
        lensModel = inventory.text(of: .lensModel)
        items = Self.receipts(inventory, plan: plan)
        entries = Self.entries(inventory, policy: plan.options.policy)
    }

    /// What happened to each detail the app's policy has a field for.
    ///
    /// - Parameters:
    ///   - inventory: What the read-back found.
    ///   - plan: What the file was allowed to hold.
    /// - Returns: The receipts, in the order of `MetadataItem.allCases`.
    private static func receipts(_ inventory: MovieInventory, plan: MovieMetadataPlan) -> [PhotoDetails.ItemReceipt] {
        let found = Set(inventory.items.map(\.key))
        return MetadataItem.allCases.compactMap { item in
            // The zone is part of the date's text, not a field of its own.
            let source = item == .timeZone ? MetadataItem.dateAndTime : item
            let fields = plan.options.policy.fields.filter { field in
                if case .optional(let items) = field.group { items.contains(source) } else { false }
            }
            guard !fields.isEmpty else { return nil }
            guard plan.settings.isOn(item) else { return PhotoDetails.ItemReceipt(item: item, state: .removed) }
            let hasField = fields.contains { found.contains($0.inventoryKey) }
            guard hasField, isInSoftwareText(item, options: plan.options) else { return PhotoDetails.ItemReceipt(item: item, state: .nothingToWrite) }
            return PhotoDetails.ItemReceipt(item: item, state: .written, value: value(of: item, in: inventory, plan: plan))
        }
    }

    /// Whether a detail has a part in the `software` text, which two details share: one that is on
    /// with nothing to say, in an app without a name, is not in the file though the text is.
    ///
    /// - Parameters:
    ///   - item: A detail.
    ///   - options: The app's names.
    /// - Returns: `true` for every detail that isn't written there.
    private static func isInSoftwareText(_ item: MetadataItem, options: MovieMetadataOptions) -> Bool {
        switch item {
        case .systemVersion: !options.systemVersion.isEmpty
        case .appNameAndVersion: !options.softwareName.isEmpty
        default: true
        }
    }

    /// A written detail's value. The read-back compared the date, the location and the app's name
    /// with the plan, so the plan's own values are what the file holds.
    ///
    /// - Parameters:
    ///   - item: A detail the file holds.
    ///   - inventory: What the read-back found.
    ///   - plan: What the file was allowed to hold.
    /// - Returns: The value, or `nil` for one that is shown elsewhere or has no text.
    private static func value(
        of item: MetadataItem, in inventory: MovieInventory, plan: MovieMetadataPlan
    ) -> PhotoDetails.ItemValue? {
        switch item {
        case .location: return plan.location.map(PhotoDetails.ItemValue.location)
        case .dateAndTime: return .date(plan.startedAt)
        case .timeZone:
            // The offset ends the date's text: `-0500`.
            return inventory.text(of: .creationDate).map { .text(String($0.suffix(5))) }
        case .cameraMakeAndModel: return camera(in: inventory).map(PhotoDetails.ItemValue.text)
        case .lensMakeAndModel: return inventory.text(of: .lensModel).map(PhotoDetails.ItemValue.text)
        case .systemVersion: return .text(plan.options.systemVersion)
        case .appNameAndVersion: return inventory.text(of: .software).map(PhotoDetails.ItemValue.text)
        default: return nil
        }
    }

    /// The device's maker and model, as one name.
    ///
    /// - Parameter inventory: What the read-back found.
    /// - Returns: The name, or `nil` when the file holds neither.
    private static func camera(in inventory: MovieInventory) -> String? {
        PhotoDetails.LensAndCamera(
            lensModel: nil, lensMake: nil, make: inventory.text(of: .make), model: inventory.text(of: .model)
        ).camera
    }

    /// Lists everything the file holds: the metadata, the tracks, then the boxes, each once.
    ///
    /// - Parameters:
    ///   - inventory: What the read-back found.
    ///   - policy: The app's fields, which say what controls an item.
    /// - Returns: The entries.
    private static func entries(_ inventory: MovieInventory, policy: MovieMetadataPolicy) -> [Entry] {
        var entries: [Entry] = []
        func add(_ name: String, _ place: Entry.Place, _ value: String?, _ control: PhotoDetails.TagEntry.Control) {
            entries.append(Entry(id: entries.count, name: name, place: place, value: value, control: control))
        }
        for item in inventory.items {
            let field = policy.fields.first { $0.inventoryKey == item.key }
            add(field?.key ?? item.key, .metadata, item.text, control(of: field))
        }
        for track in inventory.tracks {
            for entry in track.entries {
                add("\(track.handler)/\(entry.codec)", .tracks, entry.compressorName.isEmpty ? nil : entry.compressorName, .alwaysSaved)
            }
        }
        var seen: Set<String> = []
        for box in inventory.boxes where seen.insert(box).inserted {
            if box == MovieInventory.contentCredentialsBox {
                add(box, .contentCredentials, nil, .signature)
            } else {
                add(box, .fileStructure, nil, inventory.datedHeaders.contains(box) ? .setting(.dateAndTime) : .alwaysSaved)
            }
        }
        return entries
    }

    /// The switch that controls a field.
    ///
    /// - Parameter field: The field, or `nil` for an item of no field.
    /// - Returns: The first of its details in the order Settings lists them; ``PhotoDetails/TagEntry/Control/alwaysSaved``
    ///   for one a codec needs.
    private static func control(of field: MovieMetadataField?) -> PhotoDetails.TagEntry.Control {
        guard case .optional(let items) = field?.group, let item = MetadataItem.allCases.first(where: items.contains)
        else { return .alwaysSaved }
        return .setting(item)
    }
}

extension MovieInventory {
    /// The text of a field.
    ///
    /// - Parameter field: The field.
    /// - Returns: The text, or `nil` when the file doesn't hold the field or its value isn't text.
    fileprivate func text(of field: MovieMetadataField) -> String? {
        items.first { $0.key == field.inventoryKey }?.text
    }
}
