import C2PA
import CryptoKit
import Foundation
import NopeCore
import Testing
import X509

@_spi(NopeInternals) @testable import NopeSigning

// A hang fails the test with its name instead of stalling the whole run.
@Suite(.timeLimit(.minutes(1)))
struct KeyProviderTests {
    @Test func simulatorUsesTheSoftwareKeyOnly() {
        // On a device, platformKeyProvider() returns SecureEnclaveKeyProvider and the software
        // key isn't compiled at all (#if targetEnvironment(simulator)).
        #expect(platformKeyProvider() is SimulatorSoftwareKeyProvider)
    }

    @Test func softwareKeySignsVerifiably() throws {
        let key = try SimulatorSoftwareKeyProvider().makeKey()
        let message = Data("claim".utf8)
        let signature = try P256.Signing.ECDSASignature(derRepresentation: key.signatureDER(for: message))
        let software = try #require(key as? SimulatorSoftwareSigningKey)
        #expect(software.key.publicKey.isValidSignature(signature, for: message))
        #expect(key.certificateKey.publicKey == Certificate.PublicKey(software.key.publicKey))
    }

    @Test func everyKeyIsNew() throws {
        let provider = SimulatorSoftwareKeyProvider()
        let first = try provider.makeKey().certificateKey.publicKey
        let second = try provider.makeKey().certificateKey.publicKey
        #expect(first != second)
    }
}

// A hang fails the test with its name instead of stalling the whole run.
@Suite(.timeLimit(.minutes(1)))
struct ManifestTests {
    @Test func jsonIsExactlyTheManifest() {
        let manifest = ContentCredentialsManifest(
            file: .singleFrameRAW, sourceType: .digitalCapture, generator: ClaimGenerator(name: TestBrand.signerName, version: "1.2.3"),
            instanceID: UUID(uuidString: "00000000-0000-4000-8000-000000000001")!)
        #expect(
            manifest.json()
                == #"{"assertions":[{"data":{"actions":[{"action":"c2pa.created","description":"Captured by Photivra Nope Camera as a single frame of RAW sensor data, with as little processing as the device allows.","digitalSourceType":"http://cv.iptc.org/newscodes/digitalsourcetype/digitalCapture"}]},"label":"c2pa.actions.v2"}],"claim_generator_info":[{"name":"Photivra Nope Camera","version":"1.2.3"}],"claim_version":2,"format":"image/x-adobe-dng","instance_id":"xmp:iid:00000000-0000-4000-8000-000000000001"}"#
        )
    }

    @Test func aComputationalCaptureManifestNamesItsSourceType() {
        let manifest = ContentCredentialsManifest(
            file: .chosenProcessedHEIF, sourceType: .computationalCapture,
            generator: ClaimGenerator(name: TestBrand.signerName, version: "1.2.3"),
            instanceID: UUID(uuidString: "00000000-0000-4000-8000-000000000001")!)
        #expect(
            manifest.json()
                == #"{"assertions":[{"data":{"actions":[{"action":"c2pa.created","description":"Captured by Photivra Nope Camera and processed by the device's camera.","digitalSourceType":"http://cv.iptc.org/newscodes/digitalsourcetype/computationalCapture"}]},"label":"c2pa.actions.v2"}],"claim_generator_info":[{"name":"Photivra Nope Camera","version":"1.2.3"}],"claim_version":2,"format":"image/heic","instance_id":"xmp:iid:00000000-0000-4000-8000-000000000001"}"#
        )
    }

    /// A DNG that holds a picture style as develop settings says so after its own sentence, in the
    /// one action, with the wording the maintainer approved on 2026-12-23, with "picture
    /// style" where it now says "LUT". Without the settings
    /// the manifest is as before (``jsonIsExactlyTheManifest()``), and a copy's never changes.
    @Test func aDNGThatStoresAStyleSaysSo() {
        func json(_ file: SignableFile, storesPictureStyle: Bool) -> String {
            ContentCredentialsManifest(
                file: file, sourceType: .digitalCapture, generator: ClaimGenerator(name: TestBrand.signerName, version: "1.2.3"),
                instanceID: UUID(uuidString: "00000000-0000-4000-8000-000000000001")!, storesPictureStyle: storesPictureStyle
            ).json()
        }
        #expect(
            json(.singleFrameRAW, storesPictureStyle: true)
                == #"{"assertions":[{"data":{"actions":[{"action":"c2pa.created","description":"Captured by Photivra Nope Camera as a single frame of RAW sensor data, with as little processing as the device allows. The file also holds a LUT the person chose, as settings a RAW editor can apply. The RAW data is unchanged.","digitalSourceType":"http://cv.iptc.org/newscodes/digitalsourcetype/digitalCapture"}]},"label":"c2pa.actions.v2"}],"claim_generator_info":[{"name":"Photivra Nope Camera","version":"1.2.3"}],"claim_version":2,"format":"image/x-adobe-dng","instance_id":"xmp:iid:00000000-0000-4000-8000-000000000001"}"#
        )
        // With LUT Name on, the name is the action's parameter, never in the sentence.
        #expect(
            ContentCredentialsManifest(
                file: .singleFrameRAW, sourceType: .digitalCapture, generator: ClaimGenerator(name: TestBrand.signerName, version: "1.2.3"),
                instanceID: UUID(uuidString: "00000000-0000-4000-8000-000000000001")!, storesPictureStyle: true,
                storedPictureStyleName: #"Warm "Film""#
            ).json()
                == json(.singleFrameRAW, storesPictureStyle: true).replacingOccurrences(
                    of: #"digitalCapture"}"#, with: #"digitalCapture","parameters":{"name":"Warm \"Film\""}}"#))
        for file in SignableFile.allCases where file != .singleFrameRAW {
            #expect(json(file, storesPictureStyle: true) == json(file, storesPictureStyle: false))
        }
    }

    /// Plan decisions PS8 and PS9: a styled copy's manifest records a color adjustment after the
    /// creation, with no source type, naming the style only when the file carries its name.
    @Test func aStyledCopyRecordsAColorAdjustment() {
        func json(_ style: AppliedPictureStyle) -> String {
            ContentCredentialsManifest(
                file: .developedHEIF, sourceType: .digitalCapture,
                generator: ClaimGenerator(name: TestBrand.signerName, version: "1.2.3"),
                instanceID: UUID(uuidString: "00000000-0000-4000-8000-000000000001")!, pictureStyle: style
            ).json()
        }
        let created = #"{"action":"c2pa.created","description":"Developed by Photivra Nope Camera on the device from a single frame of RAW sensor data.","digitalSourceType":"http://cv.iptc.org/newscodes/digitalsourcetype/digitalCapture"}"#
        let tail = #"]},"label":"c2pa.actions.v2"}],"claim_generator_info":[{"name":"Photivra Nope Camera","version":"1.2.3"}],"claim_version":2,"format":"image/heic","instance_id":"xmp:iid:00000000-0000-4000-8000-000000000001"}"#
        #expect(
            json(AppliedPictureStyle(name: nil))
                == #"{"assertions":[{"data":{"actions":["# + created
                + #",{"action":"c2pa.color_adjustments","description":"A LUT the person chose was applied to this copy."}"#
                + tail)
        #expect(
            json(AppliedPictureStyle(name: #"Warm "Film""#))
                == #"{"assertions":[{"data":{"actions":["# + created
                + #",{"action":"c2pa.color_adjustments","description":"A LUT the person chose was applied to this copy.","parameters":{"name":"Warm \"Film\""}}"#
                + tail)
    }

    @Test(arguments: SignableFile.allCases)
    func formatFollowsTheContainer(file: SignableFile) {
        let manifest = ContentCredentialsManifest(file: file, sourceType: .digitalCapture, generator: ClaimGenerator(name: TestBrand.signerName, version: "1"), instanceID: UUID())
        #expect(manifest.format == file.mediaType)
    }

    @Test func descriptionsClaimNoMoreThanIsTrue() {
        #expect(
            ContentCredentialsManifest.description(of: .singleFrameRAW, by: TestBrand.signerName)
                == "Captured by Photivra Nope Camera as a single frame of RAW sensor data, with as little processing as the device allows.")
        for file in [SignableFile.developedHEIF, .developedJPEG] {
            #expect(
                ContentCredentialsManifest.description(of: file, by: TestBrand.signerName)
                    == "Developed by Photivra Nope Camera on the device from a single frame of RAW sensor data.")
        }
        for file in [SignableFile.deviceProcessedHEIF, .deviceProcessedJPEG] {
            #expect(
                ContentCredentialsManifest.description(of: file, by: TestBrand.signerName)
                    == "Captured by Photivra Nope Camera and processed by the device's camera, because this lens can't save RAW.")
        }
        for file in [SignableFile.chosenProcessedHEIF, .chosenProcessedJPEG] {
            #expect(
                ContentCredentialsManifest.description(of: file, by: TestBrand.signerName)
                    == "Captured by Photivra Nope Camera and processed by the device's camera.")
        }
        for file in SignableFile.allCases {
            #expect(!ContentCredentialsManifest.description(of: file, by: TestBrand.signerName).localizedCaseInsensitiveContains("zero processing"))
        }
    }

    /// Decision 211, question 9: the four cases each give their own sentence, and only a file
    /// processed by the app's choice on a lens that can save RAW gives the fourth.
    @Test func eachOfTheFourCasesHasItsOwnSentence() {
        let raw = ContentCredentialsManifest.description(of: .singleFrameRAW, by: TestBrand.signerName)
        let developed = ContentCredentialsManifest.description(of: .developedHEIF, by: TestBrand.signerName)
        let noRAW = ContentCredentialsManifest.description(of: .deviceProcessedHEIF, by: TestBrand.signerName)
        let chosen = ContentCredentialsManifest.description(of: .chosenProcessedHEIF, by: TestBrand.signerName)
        #expect(Set([raw, developed, noRAW, chosen]).count == 4)
        #expect(!chosen.contains("can't save RAW"))
        for file in SignableFile.allCases {
            let sentence = ContentCredentialsManifest.description(of: file, by: TestBrand.signerName)
            #expect((sentence == chosen) == file.isProcessedByChoice)
        }
        #expect(ContentCredentialsManifest.description(of: .chosenProcessedJPEG, by: TestBrand.signerName) == chosen)
    }

    @Test func claimGeneratorIsTheBrandsSigner() {
        let generator = ClaimGenerator(name: TestBrand.signerName, version: "0.1.0")
        #expect(generator.name == "Photivra Nope Camera")
        #expect(generator.version == "0.1.0")
        #expect(ClaimGenerator(name: "Example Camera", version: "2.0.0").name == "Example Camera")
    }

    /// Issue #206, part 2: the recorded sentences take the app's name, and only the name changes.
    @Test(arguments: SignableFile.allCases)
    func descriptionsTakeTheAppsName(file: SignableFile) {
        let photivra = ContentCredentialsManifest.description(of: file, by: TestBrand.signerName)
        let example = ContentCredentialsManifest.description(of: file, by: "Example Camera")
        #expect(example == photivra.replacingOccurrences(of: "Photivra Nope Camera", with: "Example Camera"))
        #expect(!example.contains("Photivra"))
    }
}

// A hang fails the test with its name instead of stalling the whole run.
@Suite(.timeLimit(.minutes(1)))
struct OfflineContextTests {
    @Test func everyNetworkPathIsOff() {
        let settings = OfflineC2PAContext.settings
        #expect(settings.core?.allowedNetworkHosts == [])
        #expect(settings.verify?.ocspFetch == false)
        #expect(settings.verify?.remoteManifestFetch == false)
        #expect(settings.verify?.verifyTrust == false)
        #expect(settings.verify?.verifyAfterSign == false)
        #expect(settings.builder?.thumbnail?.enabled == false)
        #expect(settings.builder?.autoTimestampAssertion?.enabled == false)
        #expect(settings.builder?.certificateStatusFetch == nil)
    }

    @Test func contextIsCreated() throws {
        _ = try OfflineC2PAContext.make()
    }

    /// Even when settings let the library fetch a remote manifest, it can't: the library the app
    /// links has no network code, so reading a file whose manifest is remote fails.
    @Test func remoteManifestIsNeverFetched() throws {
        let photo = SyntheticPhotos.data(for: .developedJPEG)
        let builder = try Builder(
            context: OfflineC2PAContext.make(),
            manifestJSON: ContentCredentialsManifest(
                file: .developedJPEG, sourceType: .digitalCapture, generator: ClaimGenerator(name: TestBrand.signerName, version: "1"), instanceID: UUID()
            ).json())
        try builder.setRemote(url: URL(string: "https://example.invalid/manifest.c2pa")!)
        builder.setNoEmbed()
        let key = SimulatorSoftwareSigningKey()
        let signer = try Signer(
            algorithm: .es256, certificateChainPEM: SelfIssuedCertificate.pem(for: key, commonName: TestBrand.certificateName), tsa: nil
        ) { try key.signatureDER(for: $0) }
        let destination = InMemoryFile()
        try builder.sign(
            format: "image/jpeg", source: InMemoryStream.make(InMemoryFile(photo)),
            destination: InMemoryStream.make(destination), signer: signer)

        var fetching = OfflineC2PAContext.settings
        fetching.core = CoreSettings()
        fetching.verify = VerifySettings(remoteManifestFetch: true)
        let context = try C2PAContext(settings: C2PASettings(definition: fetching))
        #expect(throws: (any Error).self) {
            try Reader(context: context, format: "image/jpeg", stream: InMemoryStream.make(destination)).json()
        }
    }
}

struct SignableFileTests {
    @Test(arguments: SignableFile.allCases)
    func roundTripsThroughPhotoFile(file: SignableFile) {
        let photoFile = PhotoFile(format: file.format, data: Data(), isProcessedByDevice: file.isProcessedByDevice,
            isProcessedByChoice: file.isProcessedByChoice)
        #expect(SignableFile(photoFile) == file)
    }

    @Test func aDNGIsAlwaysSingleFrameRAW() {
        #expect(SignableFile(PhotoFile(format: .raw, data: Data(), isProcessedByDevice: true)) == .singleFrameRAW)
        #expect(
            SignableFile(PhotoFile(format: .raw, data: Data(), isProcessedByDevice: true, isProcessedByChoice: true))
                == .singleFrameRAW)
    }

    /// The fourth sentence's kinds come only from a file the camera processed by the app's choice
    /// (decision 211, question 9); a developed copy never carries the choice.
    @Test func onlyAFileProcessedByChoiceIsChosenProcessed() {
        #expect(SignableFile(PhotoFile(format: .heif, data: Data(), isProcessedByDevice: true, isProcessedByChoice: true)) == .chosenProcessedHEIF)
        #expect(SignableFile(PhotoFile(format: .jpeg, data: Data(), isProcessedByDevice: true, isProcessedByChoice: true)) == .chosenProcessedJPEG)
        #expect(SignableFile(PhotoFile(format: .heif, data: Data(), isProcessedByDevice: true)) == .deviceProcessedHEIF)
        #expect(SignableFile(PhotoFile(format: .jpeg, data: Data(), isProcessedByDevice: true)) == .deviceProcessedJPEG)
        #expect(SignableFile(PhotoFile(format: .heif, data: Data(), isProcessedByChoice: true)) == .developedHEIF)
        #expect(SignableFile(PhotoFile(format: .jpeg, data: Data(), isProcessedByChoice: true)) == .developedJPEG)
        for file in SignableFile.allCases {
            #expect(!file.isProcessedByChoice || file.isProcessedByDevice)
        }
        #expect(SignableFile.chosenProcessedHEIF.mediaType == "image/heic")
        #expect(SignableFile.chosenProcessedJPEG.mediaType == "image/jpeg")
    }

    @Test func mediaTypes() {
        #expect(SignableFile.singleFrameRAW.mediaType == "image/x-adobe-dng")
        #expect(SignableFile.developedHEIF.mediaType == "image/heic")
        #expect(SignableFile.deviceProcessedJPEG.mediaType == "image/jpeg")
    }
}

/// The IPTC digital source type of each file (decision 211, question 9, decided by the maintainer
/// on 2026-12-19): `computationalCapture` only for a file the camera processed from a capture
/// that let it merge frames; `digitalCapture` for every single-frame capture.
struct DigitalSourceTypeTests {
    @Test func theIdentifiersAreIPTCs() {
        #expect(DigitalSourceType.digitalCapture.uri == "http://cv.iptc.org/newscodes/digitalsourcetype/digitalCapture")
        #expect(
            DigitalSourceType.computationalCapture.uri
                == "http://cv.iptc.org/newscodes/digitalsourcetype/computationalCapture")
        #expect(ContentCredentialsManifest.digitalCapture == DigitalSourceType.digitalCapture.uri)
    }

    /// Every DNG and every copy developed from it is a single-frame capture, whatever the flag
    /// says: a PhotoFile drops it unless the camera processed the file.
    @Test(arguments: [PhotoFormat.raw, .heif, .jpeg], [false, true])
    func aFileTheAppMadeFromTheRAWIsADigitalCapture(format: PhotoFormat, mayMergeFrames: Bool) {
        let file = PhotoFile(format: format, data: Data(), mayMergeFrames: mayMergeFrames)
        #expect(!file.mayMergeFrames)
        #expect(DigitalSourceType(file) == .digitalCapture)
    }

    @Test(arguments: [PhotoFormat.heif, .jpeg], [false, true])
    func aProcessedFileFollowsWhatItsCaptureAskedFor(format: PhotoFormat, byChoice: Bool) {
        let single = PhotoFile(format: format, data: Data(), isProcessedByDevice: true, isProcessedByChoice: byChoice)
        #expect(DigitalSourceType(single) == .digitalCapture)
        let merged = PhotoFile(
            format: format, data: Data(), isProcessedByDevice: true, isProcessedByChoice: byChoice, mayMergeFrames: true)
        #expect(DigitalSourceType(merged) == .computationalCapture)
    }
}
