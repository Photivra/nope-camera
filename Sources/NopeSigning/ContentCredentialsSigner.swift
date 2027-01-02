import C2PA
import CryptoKit
import Foundation
import NopeCore

/// Signs each file with C2PA Content Credentials, using a new key for every file, fully offline.
///
/// Stability: stable since 1.2.
///
/// For each call to ``sign(_:)``:
/// 1. the key provider creates a new P-256 key (the Secure Enclave on a device);
/// 2. the key signs an anonymous, self-issued certificate for itself (``SelfIssuedCertificate``);
/// 3. the C2PA library embeds a manifest (``ContentCredentialsManifest``) and the key signs the
///    claim (ES256), with no timestamp authority and no network (``OfflineC2PAContext``);
/// 4. the key is released and never used again.
///
/// Privacy rule: nothing in the signature identifies the person or the device, and no two files
/// share a key, certificate or instance ID (docs/PRIVACY.md, "Content Credentials"). The
/// certificate isn't chained to a trusted certificate authority, so validators show the signer
/// as untrusted; the signature proves the file is unchanged, not who took it.
///
/// Threading: the work is synchronous and CPU-bound (it hashes the whole file); call it off the
/// main actor. The type holds no mutable state, so one signer can serve concurrent calls.
public struct ContentCredentialsSigner: PhotoSigning {
    /// Creates each file's key.
    let keyProvider: any SigningKeyProvider

    /// The app's name and version, written into every manifest.
    let generator: ClaimGenerator

    /// The common name of every file's certificate, the app's `NopeBrand.certificateName`.
    let certificateName: String

    /// Creates a signer.
    ///
    /// - Parameters:
    ///   - keyProvider: Creates one key per file. Pass ``platformKeyProvider()`` in the app.
    ///   - generator: The app's name (`NopeBrand.signerName`) and version, written into every
    ///     manifest.
    ///   - certificateName: The common name of every file's anonymous certificate, the app's
    ///     `NopeBrand.certificateName`. It is the same for every file, so it links no two.
    public init(keyProvider: any SigningKeyProvider, generator: ClaimGenerator, certificateName: String) {
        self.keyProvider = keyProvider
        self.generator = generator
        self.certificateName = certificateName
    }

    /// Signs one file.
    ///
    /// - Parameter file: The complete file, with its final metadata.
    /// - Returns: The same file with a Content Credentials manifest embedded in the one place
    ///   its format allows (see `SignableFile.mediaType`); nothing else in the file changes. Its
    ///   `contentCredentials` summarizes the manifest for the "What's in this photo" details.
    /// - Throws: ``PhotoSigningError/keyCreationFailed`` if no key could be created, or
    ///   ``PhotoSigningError/signingFailed`` if the certificate, the claim signature or the
    ///   C2PA library failed, for example because the bytes aren't a valid file of that kind.
    public func sign(_ file: PhotoFile) async throws(PhotoSigningError) -> PhotoFile {
        let kind = SignableFile(file)
        let key: any PerPhotoSigningKey
        do {
            key = try keyProvider.makeKey()
        } catch {
            throw .keyCreationFailed
        }
        do {
            let manifest = ContentCredentialsManifest(
                file: kind, sourceType: DigitalSourceType(file), generator: generator, instanceID: UUID(),
                pictureStyle: file.pictureStyle, storesPictureStyle: file.storesPictureStyle,
                storedPictureStyleName: file.storedPictureStyleName)
            let signed = try Self.embed(
                file.data, as: kind, manifest: manifest, key: key, certificateName: certificateName)
            let result = PhotoFile(
                format: file.format, data: signed.file, isProcessedByDevice: file.isProcessedByDevice,
                isProcessedByChoice: file.isProcessedByChoice, mayMergeFrames: file.mayMergeFrames,
                contentCredentials: summary(
                    of: kind, manifestStore: signed.manifestStore, storesPictureStyle: file.storesPictureStyle),
                pictureStyle: file.pictureStyle
            ).inAddedFormat(file.addedFormat)
            return file.storesPictureStyle ? result.storingPictureStyle(name: file.storedPictureStyleName) : result
        } catch {
            throw .signingFailed
        }
    }

    /// What the details show about a file's manifest: the claim generator, the manifest's
    /// description, and the SHA-256 hash of the manifest store the C2PA library returned.
    ///
    /// - Parameters:
    ///   - file: What the file is.
    ///   - manifestStore: The signed manifest store's bytes.
    ///   - storesPictureStyle: Whether the DNG holds a picture style as develop settings, as its
    ///     manifest says. Defaults to `false`.
    /// - Returns: The summary.
    func summary(
        of file: SignableFile, manifestStore: Data, storesPictureStyle: Bool = false
    ) -> ContentCredentialsSummary {
        let hash = SHA256.hash(data: manifestStore).map { String(format: "%02x", $0) }.joined()
        return ContentCredentialsSummary(
            generatorName: generator.name, generatorVersion: generator.version,
            actionDescription: ContentCredentialsManifest.description(
                of: file, by: generator.name, storesPictureStyle: storesPictureStyle),
            manifestSHA256: hash)
    }

    /// A signed file and the manifest store embedded in it.
    struct SignedData {
        /// The signed file's bytes.
        let file: Data
        /// The manifest store's bytes, as the C2PA library returned them.
        let manifestStore: Data

        /// Pairs a signed file with its manifest store.
        ///
        /// - Parameters:
        ///   - file: The signed file's bytes.
        ///   - manifestStore: The manifest store's bytes.
        init(file: Data, manifestStore: Data) {
            self.file = file
            self.manifestStore = manifestStore
        }
    }

    /// Embeds and signs a manifest with one key.
    ///
    /// HEIF and JPEG go through the C2PA library's own writer. A DNG goes through
    /// ``embedInDNG(_:manifest:signer:)`` instead, because the library's DNG writer moves IFD0
    /// and ImageIO can't open the result (issue #66).
    ///
    /// - Parameters:
    ///   - data: The file.
    ///   - file: What the file is.
    ///   - manifest: The manifest to embed.
    ///   - key: The file's one-use key.
    ///   - certificateName: The certificate's common name.
    /// - Returns: The signed file and its manifest store.
    /// - Throws: Any error from the certificate, the key or the C2PA library.
    static func embed(
        _ data: Data, as file: SignableFile, manifest: ContentCredentialsManifest, key: any PerPhotoSigningKey,
        certificateName: String
    ) throws -> SignedData {
        let signer = try makeSigner(key: key, certificateName: certificateName)
        if file.format == .raw { return try embedInDNG(data, manifest: manifest, signer: signer) }
        let builder = try Builder(context: OfflineC2PAContext.make(), manifestJSON: manifest.json())
        let source = InMemoryFile(data)
        let destination = InMemoryFile()
        let store = try builder.sign(
            format: file.mediaType, source: InMemoryStream.make(source),
            destination: InMemoryStream.make(destination), signer: signer)
        return SignedData(file: destination.data, manifestStore: store)
    }

    /// Makes the library's signer for one key, with the key's own certificate and no timestamp.
    ///
    /// - Parameters:
    ///   - key: The file's one-use key.
    ///   - certificateName: The certificate's common name.
    /// - Returns: The signer.
    /// - Throws: Any error from the certificate or the library.
    static func makeSigner(key: any PerPhotoSigningKey, certificateName: String) throws -> sending Signer {
        let certificatePEM = try SelfIssuedCertificate.pem(for: key, commonName: certificateName)
        return try Signer(algorithm: .es256, certificateChainPEM: certificatePEM, tsa: nil) { claim in
            try key.signatureDER(for: claim)
        }
    }

    /// Signs a DNG with the C2PA data-hash workflow, keeping IFD0 in place.
    ///
    /// 1. The library makes a placeholder store of the final size.
    /// 2. ``DNGManifestSlot`` inserts tag 52545 into IFD0 and puts the placeholder at the end.
    /// 3. The library hashes the file with the store excluded (`c2pa.hash.data`, C2PA 2.2,
    ///    section 9.2) and signs the claim.
    /// 4. The signed store, the same size as the placeholder, replaces it, so the hash still holds.
    ///
    /// - Parameters:
    ///   - data: The DNG.
    ///   - manifest: The manifest to embed.
    ///   - signer: The file's one-use signer; the context takes it.
    /// - Returns: The signed DNG and its manifest store.
    /// - Throws: Any error from the library, or a ``DNGManifestSlot/Failure``, for example if
    ///   the signed store isn't the placeholder's size.
    static func embedInDNG(
        _ data: Data, manifest: ContentCredentialsManifest, signer: sending Signer
    ) throws -> SignedData {
        let format = SignableFile.singleFrameRAW.mediaType
        let builder = try Builder(context: OfflineC2PAContext.make(signer: signer), manifestJSON: manifest.json())
        let placeholder = try builder.placeholder(format: format)
        let bound = try DNGManifestSlot.insert(storeLength: placeholder.count, into: data)
        let withPlaceholder = try bound.replacingStore(with: placeholder)
        try builder.setDataHashExclusions([
            (start: UInt64(bound.storeRange.lowerBound), length: UInt64(bound.storeRange.count))
        ])
        try builder.updateHashFromStream(format: format, stream: InMemoryStream.make(InMemoryFile(withPlaceholder)))
        let store = try builder.signEmbeddable(format: format)
        return SignedData(file: try bound.replacingStore(with: store), manifestStore: store)
    }
}
