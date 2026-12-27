/// Photivra Nope Camera's names exactly as 1.1.0 wrote them into files, written out here so the
/// tests prove that passing them through `NopeBrand` changes no byte (issue #206, part 2).
enum TestBrand {
    /// The `Software` tag's name.
    static let softwareName = "Photivra Nope Camera"
    /// The claim generator's name in each Content Credentials manifest.
    static let signerName = "Photivra Nope Camera"
    /// The common name of each signed file's certificate.
    static let certificateName = "Photivra Nope Camera anonymous signer"
}
