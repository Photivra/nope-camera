import Foundation

/// A metadata item the app writes into a recording.
///
/// Stability: stable since 1.3.
public struct MovieMetadataItem: Hashable, Sendable {
    /// The key in QuickTime's `mdta` namespace, such as `com.apple.quicktime.creationdate`.
    public let key: String
    /// The value: text, or a whole number's digits.
    public let text: String
    /// The value as a whole number, for an item whose key holds a number and not text, or `nil`.
    public let number: Int?

    /// Creates an item that holds text.
    ///
    /// - Parameters:
    ///   - key: See ``key``.
    ///   - text: See ``text``.
    public init(key: String, text: String) {
        self.key = key
        self.text = text
        number = nil
    }

    /// Creates an item that holds a whole number.
    ///
    /// - Parameters:
    ///   - key: See ``key``.
    ///   - number: See ``number``.
    public init(key: String, number: Int) {
        self.key = key
        text = String(number)
        self.number = number
    }
}

/// Turns the person's ``MetadataSettings`` into one recording's metadata: the items the app writes,
/// and the allowlist the finished file is read back against.
///
/// Stability: stable since 1.3.
///
/// The video counterpart of ``MetadataPlan``. Privacy rule (AGENTS.md, "Metadata is allowlisted and
/// verified"): with every optional detail off, the file may hold only what it needs to play. The
/// items whose values only iOS knows, such as the device's model, are kept where their switch is on
/// and removed otherwise; the app never makes one up.
public struct MovieMetadataPlan: Equatable, Sendable {
    /// The person's choices when the recording started.
    public let settings: MetadataSettings
    /// The app's choices.
    public let options: MovieMetadataOptions
    /// The codec recorded.
    public let codec: VideoFormat.Codec
    /// The log curve recorded, or `nil` for RAW and standard video. The file names it
    /// (``MovieInventory/SampleEntry/logCurveName``), and is refused when it names one the recording doesn't have.
    public let logCurve: VideoFormat.LogCurve?
    /// When the recording started.
    public let startedAt: Date
    /// The time zone it started in.
    public let timeZone: TimeZone
    /// Where it started, or `nil` when unknown.
    public let location: PhotoLocation?
    /// How a recording of a high frame rate is meant to be played, or `nil` for one that every player
    /// shows at the speed it was recorded.
    public let playback: VideoSettings.SlowMotionPlayback?
    /// The first frame's timecode, or `nil` for a recording without one. The camera model sets it
    /// once the camera says that it records.
    public internal(set) var timecode: MovieTimecode?
    /// Whether ``timecode`` goes on from the recording before (``RecordRun``), rather than being a time of
    /// day or counting from zero.
    public internal(set) var countsRecordRun = false

    /// Creates a plan without a timecode.
    ///
    /// - Parameters:
    ///   - settings: See ``settings``.
    ///   - options: See ``options``.
    ///   - codec: See ``codec``.
    ///   - startedAt: See ``startedAt``.
    ///   - timeZone: See ``timeZone``.
    ///   - location: See ``location``. Written only while its switch is on.
    ///   - playback: See ``playback``.
    ///   - logCurve: See ``logCurve``. A Log recording needs it to be saved.
    public init(
        settings: MetadataSettings, options: MovieMetadataOptions, codec: VideoFormat.Codec, startedAt: Date,
        timeZone: TimeZone, location: PhotoLocation?, playback: VideoSettings.SlowMotionPlayback? = nil,
        logCurve: VideoFormat.LogCurve? = nil
    ) {
        self.settings = settings
        self.options = options
        self.codec = codec
        self.startedAt = startedAt
        self.timeZone = timeZone
        self.location = location
        self.playback = playback
        self.logCurve = logCurve
    }

    /// The fields this recording may carry.
    var fields: [MovieMetadataField] {
        options.policy.fields.filter { field in
            switch field.group {
            case .optional(let items): !items.isDisjoint(with: settings.enabledItems)
            case .needed(let codecs): codecs.contains(codec)
            case .highFrameRate: playback != nil
            }
        }
    }

    /// The items the app writes, in the policy's order.
    public var items: [MovieMetadataItem] {
        fields.compactMap { field in
            if field == .fullFrameRatePlaybackIntent {
                return playback.map { MovieMetadataItem(key: field.key, number: $0 == .atRateRecorded ? 1 : 0) }
            }
            return text(of: field).map { MovieMetadataItem(key: field.key, text: $0) }
        }
    }

    /// The keys of every item the file may keep: ``items`` and iOS's own.
    public var keptKeys: Set<String> {
        // A field the app writes but has no value for (an unknown location) isn't iOS's to fill in.
        Set(fields.filter { !MovieMetadataField.writtenByTheApp.contains($0) }.map(\.key) + items.map(\.key))
    }

    /// The text the app writes for a field.
    ///
    /// - Parameter field: A field of ``fields``.
    /// - Returns: The text, or `nil` when the value is iOS's own or there is none.
    private func text(of field: MovieMetadataField) -> String? {
        switch field {
        case .location: location.map(Self.iso6709)
        case .creationDate: Self.dateText(startedAt, in: timeZone, showsZone: settings.isOn(.timeZone))
        case .software: softwareText
        case .author: settings.ownerName.isEmpty ? nil : settings.ownerName
        case .copyright: settings.copyrightNotice.isEmpty ? nil : settings.copyrightNotice
        default: nil
        }
    }

    /// The app's name and version, the system's version, or both, as a photo's `Software` tag:
    /// `Example Camera 1.3.0 (27.2.1)`.
    private var softwareText: String? {
        let version = options.appVersion.isEmpty ? "" : " \(options.appVersion)"
        let app =
            settings.isOn(.appNameAndVersion) && !options.softwareName.isEmpty ? options.softwareName + version : nil
        let system = settings.isOn(.systemVersion) && !options.systemVersion.isEmpty ? options.systemVersion : nil
        guard let app else { return system }
        return system.map { "\(app) (\($0))" } ?? app
    }

    /// Names what a recording holds against its plan, for the person who decides whether to keep
    /// it, or `nil` when the recording can't be kept at all.
    ///
    /// - Parameter violations: What the read-back found that isn't allowed.
    /// - Returns: The details, each once, in file order; `nil` when there is nothing to name or a
    ///   violation is not an entry: a part that can't be read, a file without a picture, or a
    ///   picture in another codec than the plan's.
    @_spi(NopeInternals) public func heldDetails(for violations: [MovieViolation]) -> [HeldDetail]? {
        var details: [HeldDetail] = []
        for violation in violations {
            let detail: HeldDetail
            switch violation {
            case .unreadable, .noPicture, .unexpectedCodec: return nil
            case .unexpectedItem(let key), .unexpectedText(let key): detail = heldDetail(forKey: key)
            case .unexpectedDate: detail = .setting(.dateAndTime)
            case .unexpectedTimecode: detail = .entry("tmcd")
            // The one box with a value rule is the viewing environment, which has a switch.
            case .unexpectedValue: detail = .setting(.viewingEnvironment)
            case .unexpectedBox(let name), .unexpectedTrack(let name), .unexpectedName(let name): detail = .entry(name)
            }
            if !details.contains(detail) { details.append(detail) }
        }
        // The boxes that only hold metadata items say nothing more once an item is named.
        let named = details.filter { !Self.metadataContainers.contains($0) }
        return details.isEmpty ? nil : named.isEmpty ? details : named
    }

    /// The boxes whose only content is metadata items: the metadata box with its handler, key list
    /// and item list, at the movie's and a track's level (QuickTime File Format, "Metadata").
    private static let metadataContainers: Set<HeldDetail> = Set(
        ["moov/meta", "moov/trak/meta"].flatMap { box in [box, "\(box)/hdlr", "\(box)/keys", "\(box)/ilst"] }
            .map(HeldDetail.entry))

    /// The switch of a metadata key the policy has a field for, or the key itself.
    ///
    /// - Parameter key: The key as the read-back names it, such as `mdta:com.apple.quicktime.make`.
    /// - Returns: The detail.
    private func heldDetail(forKey key: String) -> HeldDetail {
        guard let field = options.policy.fields.first(where: { $0.inventoryKey == key }), case .optional(let items) = field.group,
            let item = MetadataItem.allCases.first(where: items.contains)
        else { return .entry(key.hasPrefix("mdta:") ? String(key.dropFirst(5)) : key) }
        return .setting(item)
    }

    /// The allowlist the finished file is read back against.
    ///
    /// - Parameter withTimecode: `false` to accept the file only without a timecode, for a
    ///   recording it couldn't be added to.
    /// - Returns: The allowlist.
    @_spi(NopeInternals) public func allowlist(withTimecode: Bool = true) -> MovieAllowlist {
        var list = MovieAllowlist.playable(codec)
        if let logCurve { list.allowLogCurve(logCurve) }
        let kept = fields.filter { keptKeys.contains($0.key) }
        if !kept.isEmpty { list.allowMetadata(Set(kept.map(\.inventoryKey))) }
        for item in items { list.textRules["mdta:\(item.key)"] = .exactly(item.text) }
        // A header's time is in UTC: beside a local date without its zone, it would give the zone away.
        list.allowsHeaderDates = settings.isOn(.dateAndTime) && settings.isOn(.timeZone)
            && options.policy.fields.contains(.creationDate)
        if withTimecode, let timecode { list.allowTimecode(timecode) }
        if settings.isOn(.viewingEnvironment) { list.allowViewingEnvironment() }
        list.knownKeys = options.policy.knownKeys
        list.unrecognizedEntries = options.policy.unrecognizedEntries
        return list
    }

    // MARK: - Values

    /// A location as ISO 6709 text, such as `+27.59160+086.56400+8850.000/` (Apple's QuickTime
    /// File Format, "QuickTime metadata keys").
    ///
    /// Five decimals of a degree are about a meter.
    ///
    /// - Parameter location: The location.
    /// - Returns: The text.
    static func iso6709(_ location: PhotoLocation) -> String {
        let point = String(format: "%+09.5f%+010.5f", location.latitude, location.longitude)
        return point + (location.altitude.map { String(format: "%+08.3f", $0) } ?? "") + "/"
    }

    /// A date as ISO 8601 text, `2026-12-23T14:03:07`, with the zone's offset from UTC only when
    /// the person keeps it: `-0500`.
    ///
    /// - Parameters:
    ///   - date: The date.
    ///   - timeZone: The time zone it is written in.
    ///   - showsZone: Whether the offset follows.
    /// - Returns: The text.
    static func dateText(_ date: Date, in timeZone: TimeZone, showsZone: Bool) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let part = { (component: Calendar.Component) in calendar.component(component, from: date) }
        let text = String(
            format: "%04d-%02d-%02dT%02d:%02d:%02d", part(.year), part(.month), part(.day), part(.hour), part(.minute),
            part(.second))
        guard showsZone else { return text }
        let minutes = timeZone.secondsFromGMT(for: date) / 60
        return text + String(format: "%@%02d%02d", minutes < 0 ? "-" : "+", abs(minutes) / 60, abs(minutes) % 60)
    }

    // MARK: - Timecode

    /// The timecode of a recording whose first frame is taken now (decision V15).
    ///
    /// Privacy rule (docs/plans/1.3.0.md, 3.2): the time of day is written only while the person's
    /// Date and Time detail is on; otherwise the app's
    /// ``MovieMetadataOptions/timecodeWithoutDate-swift.property`` decides.
    ///
    /// - Parameters:
    ///   - source: The person's choice. A MIDI source isn't read yet (device check VS10), so it
    ///     counts as the time of day.
    ///   - frameRate: The recording's frame rate.
    ///   - date: When the first frame is taken.
    ///   - recordRun: Where Record Run goes on from.
    /// - Returns: The timecode, or `nil` for none.
    func timecode(
        _ source: VideoSettings.TimecodeSource, frameRate: VideoFrameRate, at date: Date, recordRun: RecordRun = .zero
    ) -> MovieTimecode? {
        let zero = MovieTimecode(frameNumber: 0, frameRate: frameRate)
        guard source != .fromZero else { return zero }
        if options.countsRecordRun(source, settings: settings) { return recordRun.start(at: frameRate) }
        if !settings.isOn(.dateAndTime) {
            switch options.timecodeWithoutDate {
            case .fromZero: return zero
            case .omitted: return nil
            case .timeOfDay: break
            }
        }
        return MovieTimecode(timeOfDay: date, in: timeZone, frameRate: frameRate)
    }
}
