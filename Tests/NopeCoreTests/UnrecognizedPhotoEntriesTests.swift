import Foundation
import Testing

@_spi(NopeInternals) @testable import NopeCore

/// A photo with an entry no list names: refused by the package's own policy, kept and marked by a
/// policy that keeps such entries. What a policy knows and blocks is never kept.
struct UnrecognizedPhotoEntriesTests {
    typealias TagID = MetadataAllowlist.TagID

    static func plan(_ entries: UnrecognizedEntries) -> MetadataPlan {
        MetadataPlan(
            policy: MetadataPolicy(fields: MetadataField.catalog, unrecognizedEntries: entries),
            metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview)
    }

    static func readBack(_ data: Data, keys: [ImageIOKey] = []) -> MetadataReadBack {
        MetadataReadBack(file: MetadataFileReader.read(data, format: .raw), imageIOKeys: keys)
    }

    static func blocking(_ data: Data, _ list: MetadataAllowlist, keys: [ImageIOKey] = []) -> [MetadataViolation] {
        MetadataVerifier.blocking(in: readBack(data, keys: keys), allowlist: list, expectedRawImageData: Data(CleanFiles.rawImageData))
    }

    @Test func thePackagesOwnPolicyRefuses() {
        #expect(MetadataPolicy.documented.unrecognizedEntries == .refused)
        #expect(MetadataPolicy(fields: []).blockedTags == MetadataField.knownIdentifiers)
        let list = Self.plan(.refused).allowlist(for: .raw, signed: false)
        let data = CleanFiles.dng(for: list, extra: [(.primary, 0xEEEE)])
        #expect(Self.blocking(data, list) == [.unexpectedTag(TagID(.primary, 0xEEEE))])
    }

    @Test func aPolicyKnowsItsFieldsAndTheBlockedTags() {
        let policy = MetadataPolicy(fields: [.makerNote], blockedTags: [TagID(.primary, 0xC62F)])
        #expect(policy.knownTags == [TagID(.exif, 0x927C), TagID(.primary, 0xC62F)])
        let list = Self.plan(.kept).allowlist(for: .raw, signed: false)
        #expect(list.unrecognizedEntries == .kept && list.knownTags.contains(TagID(.exif, 0xA431)))
        #expect(list.knownImageIOKeys == Set(MetadataField.catalog.flatMap(\.imageIOKeys)))
    }

    @Test func aTagNoListNamesIsKept() {
        let list = Self.plan(.kept).allowlist(for: .raw, signed: false)
        let data = CleanFiles.dng(for: list, extra: [(.primary, 0xEEEE)])
        #expect(Self.blocking(data, list).isEmpty)
        #expect(Self.blocking(data, list, keys: [ImageIOKey("{New}", "A"), ImageIOKey(nil, "New")]).isEmpty)
    }

    @Test func whatThePolicyKnowsStillStopsTheSave() {
        let list = Self.plan(.kept).allowlist(for: .raw, signed: false)
        // A serial number, the maker note while its switch is off, and anything in the GPS directory.
        for tag in [TagID(.exif, 0xA431), TagID(.exif, 0x927C), TagID(.gps, 0x00FE)] {
            let data = CleanFiles.dng(for: list, extra: [(tag.directory, tag.tag), (.primary, 0xEEEE)])
            let found = Self.blocking(data, list)
            #expect(found.contains(.unexpectedTag(tag)) && !found.contains(.unexpectedTag(TagID(.primary, 0xEEEE))), "\(tag)")
        }
        let clean = CleanFiles.dng(for: list)
        let location = ImageIOKey("{GPS}", "Latitude")
        #expect(Self.blocking(clean, list, keys: [location]) == [.unexpectedImageIOKey(location)])
        let serial = MetadataField.catalog.flatMap(\.imageIOKeys).first { !list.allows($0) }
        if let serial { #expect(Self.blocking(clean, list, keys: [serial]) == [.unexpectedImageIOKey(serial)]) }
    }

    @Test func eachKindOfViolationIsSorted() {
        let list = Self.plan(.kept).allowlist(for: .heif, signed: false)
        let mirror = MetadataPlan.xmpMirrors[0].name
        let unrecognized: [MetadataViolation] = [
            .unexpectedTag(TagID(.exif, 0xEEEE)), .unexpectedBlock("heif:box:uuid:other"),
            .unexpectedXMPProperty(MetadataAllowlist.XMPName("http://example.com/", "New")),
            .unexpectedImageIOKey(ImageIOKey("{New}", "A")),
        ]
        let blocked: [MetadataViolation] = [
            .unreadable("a"), .missingTag(TagID(.primary, 0xC612)), .unexpectedValue(TagID(.primary, 0xC614)),
            .unexpectedBlock("jpeg:COM"), .unexpectedBlock("heif:reference:thmb"), .unexpectedXMPProperty(mirror),
            .unexpectedXMPProperty(MetadataAllowlist.XMPName(MetadataPlan.xmpNamespace, "CreateDate")),
            .unexpectedXMPValue(mirror), .rawImageDataChanged, .rawImageDataMissing, .unexpectedPreview("a"),
        ]
        for violation in unrecognized { #expect(MetadataVerifier.isUnrecognized(violation, allowlist: list), "\(violation)") }
        for violation in blocked { #expect(!MetadataVerifier.isUnrecognized(violation, allowlist: list), "\(violation)") }
    }

    /// Privacy: a detail the package knows is blocked in its XMP form too, as an element or as an
    /// attribute. Only a property no list names is kept.
    @Test func aKnownDetailWrittenAsXMPIsBlocked() {
        typealias Name = MetadataAllowlist.XMPName
        let exif = "http://ns.adobe.com/exif/1.0/", tiff = "http://ns.adobe.com/tiff/1.0/", exifEX = "http://cipa.jp/exif/1.0/"
        let known = [
            Name(exif, "GPSLatitude"), Name(exif, "GPSNewTag"), Name(exif, "DateTimeOriginal"), Name(exif, "UserComment"),
            Name(tiff, "Make"), Name(tiff, "Model"), Name(exifEX, "BodySerialNumber"), Name(exifEX, "LensModel"),
            Name("http://ns.adobe.com/exif/1.0/aux/", "SerialNumber"), Name("http://ns.adobe.com/xap/1.0/mm/", "DocumentID"),
            Name(MetadataPlan.xmpNamespace, "MetadataDate"), Name(MetadataPlan.dublinCoreNamespace, "title"),
            Name(MetadataPlan.photoshopNamespace, "City"), Name("http://ns.adobe.com/xap/1.0/rights/", "Owner"),
            Name("http://iptc.org/std/Iptc4xmpCore/1.0/xmlns/", "Location"),
            Name("http://iptc.org/std/Iptc4xmpExt/2008-02-29/", "PersonInImage"),
            Name("", "exif:GPSLongitude"), Name("", "tiff:Model"), Name("", "xmpMM:InstanceID"), Name("", "aux:OwnerName"),
        ]
        let unknown = [
            Name(exif, "PixelXDimension"), Name(tiff, "Orientation"), Name(exifEX, "Gamma"), Name("http://example.com/", "GPSLatitude"),
            Name("", "new:GPSLatitude"), Name("", "exif:PixelYDimension"), Name("", "NoPrefix"),
        ]
        let list = Self.plan(.kept).allowlist(for: .heif, signed: false)
        for name in known {
            #expect(MetadataVerifier.isKnownXMPProperty(name), "\(name)")
            #expect(!MetadataVerifier.isUnrecognized(.unexpectedXMPProperty(name), allowlist: list), "\(name)")
        }
        for name in unknown {
            #expect(!MetadataVerifier.isKnownXMPProperty(name), "\(name)")
            #expect(MetadataVerifier.isUnrecognized(.unexpectedXMPProperty(name), allowlist: list), "\(name)")
        }
        // The names are the tags' own: one with a switch, one that no switch turns on.
        #expect(MetadataVerifier.blockedXMPNames.contains("LensModel") && MetadataVerifier.blockedXMPNames.contains("ImageUniqueID"))
    }

    @Test func theDetailsMarkWhatIsNotRecognized() {
        let plan = Self.plan(.kept)
        let list = plan.allowlist(for: .raw, signed: false)
        let data = CleanFiles.dng(for: list, extra: [(.primary, 0xEEEE)])
        let checked = PhotoDetails.CheckedFile(file: PhotoFile(format: .raw, data: data), readBack: Self.readBack(data))
        #expect(PhotoDetails.unrecognizedEntries(in: checked, plan: plan) == ["tag:primary:61166"])
        let details = PhotoDetails.build(files: [checked], plan: plan, signature: .unsigned(.turnedOff), timings: SaveTimings())
        let marked = details.files[0].entries.filter { $0.control == .notRecognized }
        #expect(marked.map(\.tagNumber) == [0xEEEE])
        #expect(details.unrecognizedEntryNames == marked.map(\.name) && marked.count == 1)
        // A block and an XMP property are found by their identifiers too.
        var inventory = MetadataInventory()
        inventory.blocks = ["heif:box:ftyp", "heif:box:uuid:other", "heif:box:uuid:other"]
        inventory.xmpProperties = [.init(namespace: "http://example.com/", name: "New", value: "1")]
        let heif = PhotoDetailsTests.checked(.heif, inventory)
        #expect(
            PhotoDetails.unrecognizedEntries(in: heif, plan: plan).isSuperset(of: [
                "block:heif:box:uuid:other", "xmp:http://example.com/New",
            ]))
        // What only ImageIO reports has no entry of its own in the list.
        let reported = PhotoDetails.CheckedFile(
            file: heif.file, readBack: MetadataReadBack(file: heif.readBack.file, imageIOKeys: [ImageIOKey("{New}", "A")], image: nil))
        #expect(PhotoDetails.unrecognizedEntries(in: reported, plan: plan) == PhotoDetails.unrecognizedEntries(in: heif, plan: plan))
        let clean = PhotoDetails.CheckedFile(
            file: PhotoFile(format: .raw, data: CleanFiles.dng(for: list)), readBack: Self.readBack(CleanFiles.dng(for: list)))
        #expect(PhotoDetails.unrecognizedEntries(in: clean, plan: plan).isEmpty)
        #expect(PhotoDetails.unrecognizedEntries(in: checked, plan: Self.plan(.refused)) == ["tag:primary:61166"])
    }
}
