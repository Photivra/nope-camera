import Foundation

/// One reason a read-back file fails the allowlist.
@_spi(NopeInternals) public enum MetadataViolation: Hashable, Sendable {
    /// Part of the file couldn't be read, so it can't be shown to be clean.
    case unreadable(String)
    /// A tag that isn't on the allowlist.
    case unexpectedTag(MetadataAllowlist.TagID)
    /// A tag the file can't be opened without is missing.
    case missingTag(MetadataAllowlist.TagID)
    /// An allowed tag with a value the app didn't write, such as an exact camera model when the
    /// generic one was asked for.
    case unexpectedValue(MetadataAllowlist.TagID)
    /// A container block that isn't on the allowlist, such as an XMP segment or a thumbnail.
    case unexpectedBlock(String)
    /// An XMP property that isn't on the allowlist.
    case unexpectedXMPProperty(MetadataAllowlist.XMPName)
    /// An allowed XMP property with a value that isn't, such as a date with a time zone when the
    /// time zone is off.
    case unexpectedXMPValue(MetadataAllowlist.XMPName)
    /// An ImageIO property that isn't on the allowlist.
    case unexpectedImageIOKey(ImageIOKey)
    /// The DNG's RAW image data isn't the data the camera returned.
    case rawImageDataChanged
    /// The DNG has no readable RAW image data, or there was no reference to compare it with.
    case rawImageDataMissing
    /// An embedded picture that isn't the one preview a DNG may hold (``DNGPreviewRules``): a
    /// preview in a HEIF or JPEG, a second one, or one that differs, with the reason.
    case unexpectedPreview(String)
}

/// Compares a read-back file with its allowlist (AGENTS.md, "Fail closed").
///
/// A file passes only with no violation at all. The save pipeline (``PhotoSaver``) never adds a
/// file that fails to Photos.
@_spi(NopeInternals) public enum MetadataVerifier {
    /// Lists every way a file breaks its allowlist.
    ///
    /// - Parameters:
    ///   - readBack: What the read-back found in the file.
    ///   - allowlist: What the file may carry.
    ///   - expectedRawImageData: For a DNG, the RAW image data the camera returned; ignored for
    ///     other formats.
    /// - Returns: The violations, in file order; empty means the file passes.
    public static func violations(
        in readBack: MetadataReadBack, allowlist: MetadataAllowlist, expectedRawImageData: Data?
    ) -> [MetadataViolation] {
        let inventory = readBack.file.inventory
        var violations = inventory.problems.map(MetadataViolation.unreadable)
        for tag in inventory.tags {
            let id = MetadataAllowlist.TagID(tag.directory, tag.tag)
            if !allowlist.allows(id) {
                violations.append(.unexpectedTag(id))
            } else if let rule = allowlist.textRules[id], !rule.accepts(tag.text) {
                violations.append(.unexpectedValue(id))
            } else if let expected = DNGPreviewRules.tagValues[id], tag.values != expected {
                violations.append(.unexpectedValue(id))
            } else if allowlist.unknownRationalTags.contains(id), !tag.isUnknownRational {
                // Privacy rule: with its switch off, this tag may only say "unknown".
                violations.append(.unexpectedValue(id))
            }
        }
        let present = Set(inventory.tags.map { MetadataAllowlist.TagID($0.directory, $0.tag) })
        violations += allowlist.requiredTags.subtracting(present).sorted { $0.tag < $1.tag }.map(MetadataViolation.missingTag)
        violations += inventory.blocks.filter { !allowlist.blocks.contains($0) }.map(MetadataViolation.unexpectedBlock)
        for property in inventory.xmpProperties {
            let name = MetadataAllowlist.XMPName(property.namespace, property.name)
            if !allowlist.xmpProperties.contains(name) {
                violations.append(.unexpectedXMPProperty(name))
            } else if !accepts(property, name: name, allowlist: allowlist) {
                violations.append(.unexpectedXMPValue(name))
            }
        }
        violations += previewViolations(inventory.previews, format: allowlist.format, dngPreview: allowlist.dngPreview)
        violations += readBack.imageIOKeys.filter { !allowlist.allows($0) }.map(MetadataViolation.unexpectedImageIOKey)
        // Privacy rule: tag 700 may hold only the develop settings the app made, byte for byte.
        if let expected = allowlist.developSettings, readBack.file.developSettings != [expected] {
            violations.append(.unexpectedValue(MetadataPlan.developSettingsTag))
        }
        if allowlist.format == .raw {
            if let saved = readBack.file.rawImageData, let expectedRawImageData {
                if saved != expectedRawImageData { violations.append(.rawImageDataChanged) }
            } else {
                violations.append(.rawImageDataMissing)
            }
        }
        return violations
    }

    /// What stops a file from being saved: every violation, or with ``UnrecognizedEntries/kept``
    /// only those that aren't an entry the allowlist has never heard of.
    ///
    /// Privacy rule (AGENTS.md, "Metadata"): what the policy knows and the person turned off is
    /// never kept. Only an entry no list names passes, and the photo's details mark it.
    ///
    /// - Parameters:
    ///   - readBack: What the read-back found in the file.
    ///   - allowlist: What the file may carry.
    ///   - expectedRawImageData: For a DNG, the RAW image data the camera returned.
    /// - Returns: The violations that stop the save; empty means the file is saved.
    public static func blocking(
        in readBack: MetadataReadBack, allowlist: MetadataAllowlist, expectedRawImageData: Data?
    ) -> [MetadataViolation] {
        let all = violations(in: readBack, allowlist: allowlist, expectedRawImageData: expectedRawImageData)
        guard allowlist.unrecognizedEntries == .kept else { return all }
        return all.filter { !isUnrecognized($0, allowlist: allowlist) }
    }

    /// The blocks the package knows and never allows beyond a format's own: a JPEG comment, an XMP
    /// packet where none is written, a HEIF thumbnail or auxiliary image (depth, disparity, an HDR
    /// gain map and the mattes of Apple's "Individual image properties"), and a JPEG's second
    /// application segment that isn't the color profile, where a multi-picture file keeps its
    /// index of further pictures such as a gain map (CIPA DC-007, Multi-Picture Format).
    static let blockedBlocks: Set<String> = [
        "jpeg:COM", "jpeg:APP1:XMP", MetadataPlan.heifXMPBlock, "heif:reference:thmb", "heif:reference:auxl", "jpeg:APP2",
    ]

    /// The ImageIO dictionaries whose every property is known and blocked unless allowed: the
    /// location, Apple's maker note, IPTC and the auxiliary Exif dictionary, which holds serial
    /// numbers, an owner's name, a firmware name and an image number
    /// (`kCGImagePropertyExifAuxDictionary`).
    static let blockedImageIODictionaries: Set<String> = ["{GPS}", MetadataField.makerApple, "{IPTC}", "{ExifAux}"]

    /// Whether a violation is an entry the allowlist doesn't know, and not one it knows and blocks.
    ///
    /// - Parameters:
    ///   - violation: The violation.
    ///   - allowlist: The file's allowlist.
    /// - Returns: `true` for a tag, a block, an XMP property or an ImageIO property no list names.
    ///   A tag of the GPS directory, a known tag, block, dictionary or XMP property
    ///   (``isKnownXMPProperty(_:)``), a value that isn't the
    ///   app's, a missing tag, a preview, changed RAW data and a part that can't be read are never
    ///   unrecognized.
    static func isUnrecognized(_ violation: MetadataViolation, allowlist: MetadataAllowlist) -> Bool {
        switch violation {
        case .unexpectedTag(let id): id.directory != .gps && !allowlist.knownTags.contains(id)
        case .unexpectedBlock(let block): !blockedBlocks.contains(block)
        case .unexpectedXMPProperty(let name): !isKnownXMPProperty(name)
        case .unexpectedImageIOKey(let key):
            !allowlist.knownImageIOKeys.contains(key) && key.dictionary.map(blockedImageIODictionaries.contains) != true
        case .unreadable, .missingTag, .unexpectedValue, .unexpectedXMPValue, .rawImageDataChanged, .rawImageDataMissing,
            .unexpectedPreview:
            false
        }
    }

    /// The XMP properties the package writes for a detail, which are known whether or not they are
    /// allowed: the mirrors of the fields and the three dates.
    static let knownXMPProperties: Set<MetadataAllowlist.XMPName> = Set(
        MetadataPlan.xmpMirrors.map(\.name)
            + ["DateCreated"].map { MetadataAllowlist.XMPName(MetadataPlan.photoshopNamespace, $0) }
            + ["CreateDate", "ModifyDate"].map { MetadataAllowlist.XMPName(MetadataPlan.xmpNamespace, $0) })

    /// The XMP namespaces whose every property is known and blocked unless allowed, by the prefix
    /// they are usually written with: each holds what a blocked tag or dictionary holds in another
    /// form. Adobe's auxiliary Exif namespace (serial numbers, an owner's name, a firmware name, an
    /// image number), media management (document and instance identifiers and a file's history),
    /// the basic namespace (dates, a program's name, a rating and a label), rights, Dublin Core and
    /// Photoshop (a title, a description, keywords, a place and credits, as IPTC holds them), and
    /// the two IPTC namespaces (XMP specification, parts 1 and 2; IPTC Photo Metadata Standard).
    ///
    /// **Assumption:** the list holds what the specifications name. ImageIO wrote none of them
    /// outside the allowlist in any file checked up to 1.3.0, where every such property stopped
    /// the save.
    static let blockedXMPNamespaces: [String: String] = [
        "aux": "http://ns.adobe.com/exif/1.0/aux/",
        "xmpMM": "http://ns.adobe.com/xap/1.0/mm/",
        "xmp": MetadataPlan.xmpNamespace,
        "xmpRights": "http://ns.adobe.com/xap/1.0/rights/",
        "dc": MetadataPlan.dublinCoreNamespace,
        "photoshop": MetadataPlan.photoshopNamespace,
        "Iptc4xmpCore": "http://iptc.org/std/Iptc4xmpCore/1.0/xmlns/",
        "Iptc4xmpExt": "http://iptc.org/std/Iptc4xmpExt/2008-02-29/",
    ]

    /// The XMP namespaces that hold Exif and TIFF tags under the tags' own names, by prefix (XMP
    /// specification, part 2, "Exif schemas"; CIPA DC-010, Exif 2.3 metadata for XMP). A property
    /// there is known when its tag is: ``blockedXMPNames`` and every name that starts with `GPS`.
    static let exifXMPNamespaces: [String: String] = [
        "exif": "http://ns.adobe.com/exif/1.0/",
        "tiff": "http://ns.adobe.com/tiff/1.0/",
        "exifEX": "http://cipa.jp/exif/1.0/",
    ]

    /// The names of the tags a switch controls and of the tags no switch turns on
    /// (``MetadataField/knownIdentifierNames``): the same detail written as an XMP property is no
    /// entry the package has never heard of.
    static let blockedXMPNames: Set<String> = Set(
        MetadataField.catalog.filter { if case .optional = $0.group { true } else { false } }.map(\.name)
    ).union(MetadataField.knownIdentifierNames.values)

    /// Whether an XMP property is one the package knows: its own mirrors and dates, a property of
    /// a blocked namespace, or an Exif or TIFF tag the package knows, written as XMP.
    ///
    /// Privacy rule (AGENTS.md, "Metadata"): what the policy knows and the person turned off is
    /// never kept, in whichever form a file holds it.
    ///
    /// - Parameter name: The property. One written as an attribute has no namespace and its
    ///   prefix in the name (``XMPReader``); the usual prefix then stands for the namespace.
    /// - Returns: `true` for a known property, which is blocked unless the allowlist holds it.
    static func isKnownXMPProperty(_ name: MetadataAllowlist.XMPName) -> Bool {
        if knownXMPProperties.contains(name) { return true }
        var namespace = name.namespace
        var local = name.name
        if namespace.isEmpty, let colon = local.firstIndex(of: ":") {
            let prefix = String(local[..<colon])
            namespace = blockedXMPNamespaces[prefix] ?? exifXMPNamespaces[prefix] ?? ""
            local = String(local[local.index(after: colon)...])
        }
        if blockedXMPNamespaces.values.contains(namespace) { return true }
        return exifXMPNamespaces.values.contains(namespace) && (local.hasPrefix("GPS") || blockedXMPNames.contains(local))
    }

    /// Every way a file's embedded pictures differ from the one preview a DNG may hold
    /// (issue #131). The RAW itself is checked apart: its image data must be the camera's, byte
    /// for byte, preview or not.
    ///
    /// - Parameters:
    ///   - previews: The pictures the read-back found.
    ///   - format: The file's format; only a DNG may hold a preview.
    ///   - dngPreview: The app's preview options: with ``DNGPreviewOptions/none`` a DNG may hold
    ///     none either.
    /// - Returns: The violations; empty with no picture, or with exactly one that follows the
    ///   rules within the options' size.
    static func previewViolations(
        _ previews: [MetadataInventory.EmbeddedPreview], format: PhotoFormat, dngPreview: DNGPreviewOptions
    ) -> [MetadataViolation] {
        guard !previews.isEmpty else { return [] }
        guard format == .raw else { return [.unexpectedPreview("a preview in a file that may hold none")] }
        guard let jpeg = dngPreview.jpeg else { return [.unexpectedPreview("a preview the app's options turn off")] }
        guard previews.count == 1 else { return [.unexpectedPreview("more than one embedded picture")] }
        return DNGPreviewRules.problems(in: previews[0], jpeg: jpeg).map(MetadataViolation.unexpectedPreview)
    }

    /// Whether an allowed XMP property's value is allowed: a property that mirrors a tag follows
    /// that tag's rule, and a date carries a fraction of a second or a time zone only when those
    /// switches are on.
    ///
    /// - Parameters:
    ///   - property: The property.
    ///   - name: Its name.
    ///   - allowlist: The allowlist.
    /// - Returns: `true` if the value is allowed.
    static func accepts(
        _ property: MetadataInventory.XMPProperty, name: MetadataAllowlist.XMPName, allowlist: MetadataAllowlist
    ) -> Bool {
        if let rule = allowlist.xmpTextRules[name] { return rule.accepts(property.value) }
        let date = XMPDate(property.value)
        // Privacy rule: a date property holds a date and nothing else.
        guard date.isDate else { return false }
        return (allowlist.allowsSubSecondDates || !date.hasFraction) && (allowlist.allowsTimeZoneDates || !date.hasZone)
    }
}

/// What an XMP date (ISO 8601, XMP part 1, 8.2.1.1) carries beyond the date and time.
struct XMPDate: Equatable {
    /// Whether the seconds have a fraction, such as `.473`.
    let hasFraction: Bool
    /// Whether a time zone follows the time: `Z`, or `+hh:mm` / `-hh:mm`.
    let hasZone: Bool
    /// Whether the text can be a date: not empty, at most ``maximumLength`` characters, and only
    /// the characters a date is written with (``characters``). Not a check of the calendar.
    let isDate: Bool

    /// The longest date text: `2026-11-12T00:11:51.473000000-05:00` is 35 characters.
    static let maximumLength = 35
    /// The characters of an XMP date: digits, the separators of the date, the time, the fraction
    /// and the zone, `T` and `Z`.
    static let characters = Set("0123456789-:.+TZ")

    /// Reads a date such as `2026-11-12T00:11:51.473-05:00`.
    ///
    /// - Parameter text: The date text.
    init(_ text: String) {
        isDate = !text.isEmpty && text.count <= Self.maximumLength && text.allSatisfy(Self.characters.contains)
        guard let timeStart = text.firstIndex(of: "T") else {
            hasFraction = false
            hasZone = false
            return
        }
        let time = text[timeStart...]
        hasFraction = time.contains(".")
        hasZone = time.contains("Z") || time.contains("+") || time.contains("-")
    }
}
