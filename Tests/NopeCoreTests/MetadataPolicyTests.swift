import Foundation
import Testing

@_spi(NopeInternals) @testable import NopeCore

/// The metadata policy (issue #206, part 4; decision 201): the documented policy is the 1.1.0
/// catalog, and a second policy changes what is written, what the read-back accepts and what a
/// photo's details name, the same way.
struct MetadataPolicyTests {
    /// A field outside the catalog: the EXIF `Contrast` tag (Exif 3.0, 0xA408), with the exposure
    /// settings.
    static let contrast = MetadataField(
        "Contrast", .exif, 0xA408, [ImageIOKey(MetadataField.exif, "Contrast")], .optional([.exposureSettings]),
        [.raw, .heif, .jpeg])

    /// A second policy: the documented one and `Contrast`.
    static let withContrast = MetadataPolicy(fields: MetadataPolicy.documented.fields + [contrast])

    /// The contrast tag's identifier.
    static let contrastTag = MetadataAllowlist.TagID(.exif, 0xA408)

    /// Settings with the exposure settings on, and the name and copyright entered.
    static var customSettings: MetadataSettings {
        var settings = MetadataSettings()
        settings.set(.exposureSettings, isOn: true)
        settings.set(.nameAndCopyright, isOn: true)
        settings.set(.appNameAndVersion, isOn: true)
        settings.ownerName = "A. Person"
        settings.copyrightNotice = "© A. Person"
        return settings
    }

    @Test func theDocumentedPolicyIsTheCatalog() {
        #expect(MetadataPolicy.documented.fields == MetadataField.catalog)
        #expect(MetadataPolicy(fields: MetadataField.catalog) == .documented)
        #expect(Self.withContrast != .documented)
        #expect(MetadataPlan(policy: .documented, metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview).policy == .documented)
        #expect(MetadataPlan(policy: Self.withContrast, metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview).policy == Self.withContrast)
    }

    /// A request whose file is not kept, such as starting the camera, has the documented policy
    /// with every optional detail removed (decision 209: the package names no policy for a photo
    /// it saves).
    @Test func theUnkeptPlanRemovesEveryOptionalDetail() {
        let plan = CaptureRequest.unkeptPlan
        #expect(plan.policy == .documented)
        #expect(plan.settings == MetadataSettings())
        #expect(plan.settings.enabledItems.isEmpty)
        #expect(plan.softwareName.isEmpty && plan.appVersion.isEmpty)
        #expect(!plan.allowlist(for: .heif, signed: false).allows(Self.contrastTag))
    }

    @Test func anExtraFieldFollowsItsSwitch() {
        let on = MetadataPlan(settings: Self.customSettings, policy: Self.withContrast, metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview)
        let off = MetadataPlan(settings: MetadataSettings(), policy: Self.withContrast, metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview)
        let source: [String: Any] = [MetadataField.exif: ["Contrast": 1, "Saturation": 2]]
        for format in PhotoFormat.allCases {
            #expect(on.allowlist(for: format, signed: false).allows(Self.contrastTag), "\(format)")
            #expect(!off.allowlist(for: format, signed: false).allows(Self.contrastTag), "\(format)")
            let written = on.properties(for: format, from: source)[MetadataField.exif] as? [String: Any]
            #expect(written?["Contrast"] as? Int == 1, "\(format)")
            #expect(written?["Saturation"] == nil, "a field outside the policy is never copied")
            let notWritten = off.properties(for: format, from: source)[MetadataField.exif] as? [String: Any]
            #expect(notWritten?["Contrast"] == nil, "\(format)")
        }
    }

    /// A field in the policy that the system didn't write is allowed and absent: the file passes.
    @Test func anAllowedFieldTheFileDoesNotHoldPasses() {
        let plan = MetadataPlan(settings: Self.customSettings, policy: Self.withContrast, metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview)
        let standard = MetadataPlan(settings: Self.customSettings, policy: .documented, metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview).allowlist(for: .raw, signed: false)
        let allowlist = plan.allowlist(for: .raw, signed: false)
        #expect(violations(CleanFiles.dng(for: standard), .raw, allowlist).isEmpty)
        #expect(
            violations(CleanFiles.dng(for: standard, extra: [(.exif, 0xA408)]), .raw, allowlist).isEmpty,
            "the second policy accepts the tag")
        #expect(
            violations(CleanFiles.dng(for: standard, extra: [(.exif, 0xA408)]), .raw, standard)
                == [.unexpectedTag(Self.contrastTag)],
            "the standard policy rejects it")
    }

    /// Fail closed: a policy without a standard field rejects a file that carries it.
    @Test func aPolicyWithoutAFieldRejectsAFileThatCarriesIt() throws {
        let exposureTime = try #require(MetadataField.catalog.first { $0.name == "ExposureTime" })
        let policy = MetadataPolicy(fields: MetadataField.catalog.filter { $0 != exposureTime })
        let standard = MetadataPlan(settings: Self.customSettings, policy: .documented, metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview).allowlist(for: .jpeg, signed: false)
        let reduced = MetadataPlan(settings: Self.customSettings, policy: policy, metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview).allowlist(for: .jpeg, signed: false)
        let tag = MetadataAllowlist.TagID(exposureTime.directory, exposureTime.tag)
        #expect(!reduced.allows(tag))
        #expect(violations(CleanFiles.jpeg(for: standard), .jpeg, reduced) == [.unexpectedTag(tag)])
    }

    /// A policy without a field the DNG standard requires makes every DNG fail the read-back.
    @Test func aPolicyWithoutARequiredDNGFieldSavesNoDNG() {
        let policy = MetadataPolicy(fields: MetadataField.catalog.filter { $0 != .uniqueCameraModel })
        let standard = MetadataPlan(policy: .documented, metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview).allowlist(for: .raw, signed: false)
        let reduced = MetadataPlan(policy: policy, metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview).allowlist(for: .raw, signed: false)
        #expect(!violations(CleanFiles.dng(for: standard), .raw, reduced).isEmpty)
        #expect(!violations(CleanFiles.dng(for: reduced), .raw, reduced).isEmpty)
    }

    /// A policy without `Software`, `Artist` or `Copyright` writes none of them, whatever the
    /// switches; a DNG keeps its required empty `Software`.
    @Test func aPolicyWithoutTheSpecialFieldsWritesNoneOfThem() {
        let policy = MetadataPolicy(fields: MetadataField.catalog.filter { ![.software, .artist, .copyright].contains($0) })
        let plan = MetadataPlan(
            settings: Self.customSettings, appVersion: "1.1.0", softwareName: TestBrand.softwareName, policy: policy, metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview)
        let standard = MetadataPlan(settings: Self.customSettings, appVersion: "1.1.0", softwareName: TestBrand.softwareName, policy: .documented, metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview)
        let software = MetadataAllowlist.TagID(.primary, MetadataField.software.tag)
        let artist = MetadataAllowlist.TagID(.primary, MetadataField.artist.tag)
        let copyright = MetadataAllowlist.TagID(.primary, MetadataField.copyright.tag)
        for format in [PhotoFormat.heif, .jpeg] {
            #expect(standard.writes(.artist, in: format))
            #expect(standard.writes(.copyright, in: format))
            #expect(!plan.writes(.artist, in: format))
            #expect(!plan.writes(.copyright, in: format))
            let allowlist = plan.allowlist(for: format, signed: false)
            #expect(!allowlist.allows(software) && !allowlist.allows(artist) && !allowlist.allows(copyright))
            let tiff = plan.properties(for: format, from: [:])[MetadataField.tiff] as? [String: Any]
            #expect(tiff?["Software"] == nil, "\(format)")
            #expect(tiff?["Artist"] == nil, "\(format)")
            let standardTIFF = standard.properties(for: format, from: [:])[MetadataField.tiff] as? [String: Any]
            #expect(standardTIFF?["Software"] != nil, "\(format)")
        }
        #expect(plan.allowlist(for: .raw, signed: false).allows(software), "a DNG always carries Software")
        #expect(plan.allowlist(for: .raw, signed: false).textRules[software] == .exactly(""))
    }

    /// A photo's details name a tag and say which item it belongs to from the policy.
    @Test func theDetailsFollowThePolicy() {
        let tag = MetadataInventory.Tag(directory: .exif, tag: 0xA408, values: [1])
        #expect(PhotoDetails.name(of: tag, fields: Self.withContrast.fields) == "Contrast")
        #expect(PhotoDetails.name(of: tag) != "Contrast")
        #expect(PhotoDetails.holds(.exposureSettings, tag, appName: "", genericCameraModel: TestConfiguration.metadataText.genericCameraModel, fields: Self.withContrast.fields))
        #expect(!PhotoDetails.holds(.exposureSettings, tag, appName: "", genericCameraModel: TestConfiguration.metadataText.genericCameraModel))
        let inventory = MetadataInventory(tags: [tag])
        #expect(
            PhotoDetails.state(
                of: .exposureSettings, settings: Self.customSettings, inventories: [inventory], appName: "", genericCameraModel: TestConfiguration.metadataText.genericCameraModel,
                fields: Self.withContrast.fields) == .written)
        #expect(
            PhotoDetails.state(of: .exposureSettings, settings: Self.customSettings, inventories: [inventory], appName: "", genericCameraModel: TestConfiguration.metadataText.genericCameraModel)
                == .nothingToWrite)
        #expect(PhotoDetails.contents(of: inventory, fields: Self.withContrast.fields) == ["Contrast"])
    }

    /// The saver carries its policy into the plan: a developed file holds the extra field, its
    /// read-back passes, and its details name it.
    @Test func theSaverWritesAndChecksWithItsPolicy() async throws {
        let library = FakeLibrary()
        var settings = SaveSettings.rawPlusHEIFSigned
        settings.metadata.signsPhotos = false
        settings.metadata.set(.exposureSettings, isOn: true)
        let saver = PhotoSaver(
            developer: FakeDeveloper(), signer: nil, reader: BytesReader(), library: library, appVersion: "0.2.0",
            softwareName: TestBrand.softwareName, metadataPolicy: Self.withContrast, metadataText: TestConfiguration.metadataText, dngPreview: TestConfiguration.dngPreview, viewer: TestConfiguration.viewer)
        #expect(saver.metadataPolicy == Self.withContrast)
        #expect(PhotoSaverTests.saver(library: FakeLibrary()).metadataPolicy == .documented)
        let saved = try await saver.save(PhotoSaverTests.rawPhoto(settings.metadata), settings: settings)
        #expect(saved.formats == [.raw, .heif])
        let heif = try #require(await library.added.first?.first?.alternate)
        let inventory = MetadataFileReader.read(heif.data, format: .heif).inventory
        #expect(inventory.tags.contains { $0.directory == .exif && $0.tag == 0xA408 })
        let files = try #require(saved.details?.files)
        #expect(files.contains { $0.contents.contains("Contrast") })
    }
}
