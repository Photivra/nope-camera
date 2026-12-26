import Foundation

/// The names of the app built on this package that the libraries write or log: the one place they
/// come from (issue #206, part 2; `docs/plans/1.2.0-developer-base.md`, section 5.2).
///
/// Stability: stable since 1.2.
///
/// The libraries name no app. Every name a file, a signature or a log carries is read from the
/// brand the app makes at launch and passes in. The app's interface keeps its own names and
/// addresses; the brand holds only what the package itself writes. There is deliberately no default
/// value: a library can't fall back to a name, so an app that forgets its brand fails to compile
/// instead of shipping another app's name.
///
/// Privacy rule: every value is the same for everyone who runs the app. Nothing here may hold a
/// device, person or install detail, because the signer, certificate and software names are
/// written into each photo (docs/PRIVACY.md, "Content Credentials").
///
/// ```swift
/// let brand = NopeBrand(
///     fullName: "Example Camera",
///     signerName: "Example Camera",
///     certificateName: "Example Camera anonymous signer",
///     softwareName: "Example Camera",
///     logSubsystem: "org.example.camera")
/// ```
public struct NopeBrand: Equatable, Sendable {
    /// The app's full name. The signer, certificate and software names are formed from it unless
    /// the app passes its own.
    public var fullName: String

    /// The name each Content Credentials manifest gives as its claim generator, and the name in
    /// the manifest's recorded sentences (C2PA 2.2, §10.2, `claim_generator_info.name`).
    public var signerName: String

    /// The common name of the anonymous certificate made for each signed photo: its subject and
    /// issuer. The same for every photo, so it links no two files.
    public var certificateName: String

    /// The name written into each photo's `Software` tag (EXIF 3.0, tag 0x0131) when the person's
    /// App Name and Version switch is on, followed by the version.
    public var softwareName: String

    /// The subsystem of the libraries' logs and signposts, in reverse-DNS form. The libraries'
    /// own categories and queue labels are formed under it (``label(_:)``).
    public var logSubsystem: String

    /// Creates a brand.
    ///
    /// Every name is required: the package forms no name of its own, so what a file, a signature
    /// or a log carries is exactly what the app passes (decision 211, "no package default").
    ///
    /// - Parameters:
    ///   - fullName: The full name.
    ///   - signerName: The claim generator's name.
    ///   - certificateName: The certificate's common name.
    ///   - softwareName: The `Software` tag's name.
    ///   - logSubsystem: The subsystem of logs and signposts, such as `org.example.camera`.
    public init(fullName: String, signerName: String, certificateName: String, softwareName: String, logSubsystem: String) {
        self.fullName = fullName
        self.signerName = signerName
        self.certificateName = certificateName
        self.softwareName = softwareName
        self.logSubsystem = logSubsystem
    }

    /// A label under the brand's subsystem, for a log category, signposter or dispatch queue.
    ///
    /// - Parameter suffix: The part after the subsystem, such as `capture`. Empty returns the
    ///   subsystem itself.
    /// - Returns: `<logSubsystem>.<suffix>`, or the subsystem when the suffix is empty.
    public func label(_ suffix: String) -> String {
        suffix.isEmpty ? logSubsystem : "\(logSubsystem).\(suffix)"
    }
}
