import Foundation

/// The names and addresses of the app built on this package: the one place they come from
/// (issue #206, part 2; `docs/plans/1.2.0-developer-base.md`, section 5.2).
///
/// The libraries name no app. Every name a file, a signature, a log or the interface carries is
/// read from the brand the app makes at launch and passes in. There is deliberately no default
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
///     shortName: "Example",
///     logSubsystem: "org.example.camera")
/// ```
public struct NopeBrand: Equatable, Sendable {
    /// The app's web addresses. A `nil` address hides the row or link that would show it.
    public struct Addresses: Equatable, Sendable {
        /// Where the app's source code is published. With a build's commit, About links to that
        /// commit under this address (`<source>/commit/<hash>`).
        public var source: URL?

        /// Where people report problems.
        public var issues: URL?

        /// The app's privacy policy.
        public var privacyPolicy: URL?

        /// The app's help pages on the web.
        public var helpSite: URL?

        /// Creates the addresses.
        ///
        /// - Parameters:
        ///   - source: Where the source code is published, or `nil`.
        ///   - issues: Where problems are reported, or `nil`.
        ///   - privacyPolicy: The privacy policy, or `nil`.
        ///   - helpSite: The help pages, or `nil`.
        public init(source: URL? = nil, issues: URL? = nil, privacyPolicy: URL? = nil, helpSite: URL? = nil) {
            self.source = source
            self.issues = issues
            self.privacyPolicy = privacyPolicy
            self.helpSite = helpSite
        }
    }

    /// Optional sentences About shows under the app's name. A `nil` sentence is not shown.
    public struct Notices: Equatable, Sendable {
        /// A short summary of the app's licence.
        public var licenceSummary: String?

        /// The sentence that names the app's trademarks.
        public var trademark: String?

        /// How to say the app's short name, for a name that isn't read as written.
        public var pronunciation: String?

        /// Creates the notices.
        ///
        /// - Parameters:
        ///   - licenceSummary: The licence summary, or `nil`.
        ///   - trademark: The trademark sentence, or `nil`.
        ///   - pronunciation: How to say the short name, or `nil`.
        public init(licenceSummary: String? = nil, trademark: String? = nil, pronunciation: String? = nil) {
            self.licenceSummary = licenceSummary
            self.trademark = trademark
            self.pronunciation = pronunciation
        }
    }

    /// The app's full name, as documentation, About and Settings show it.
    public var fullName: String

    /// The name used alone, as the camera screen and the wordmark show it.
    public var shortName: String

    /// The name each Content Credentials manifest gives as its claim generator, and the name in
    /// the manifest's recorded sentences (C2PA 2.2, §10.2, `claim_generator_info.name`).
    public var signerName: String

    /// The common name of the anonymous certificate made for each signed photo: its subject and
    /// issuer. The same for every photo, so it links no two files.
    public var certificateName: String

    /// The name written into each photo's `Software` tag (EXIF 3.0, tag 0x0131) when the person's
    /// App Name and Version switch is on, followed by the version.
    public var softwareName: String

    /// The app's web addresses.
    public var addresses: Addresses

    /// The address About's Send Feedback writes to, or `nil` to not offer Send Feedback.
    public var feedbackAddress: String?

    /// The subsystem of the libraries' logs and signposts, in reverse-DNS form. The libraries'
    /// own categories and queue labels are formed under it (``label(_:)``).
    public var logSubsystem: String

    /// The optional sentences of About.
    public var notices: Notices

    /// Creates a brand.
    ///
    /// The signer, certificate and software names default to forms of the full name, so a brand
    /// can be made from three values; pass them to write something else into files.
    ///
    /// - Parameters:
    ///   - fullName: The full name.
    ///   - shortName: The name used alone.
    ///   - signerName: The claim generator's name. Defaults to `fullName`.
    ///   - certificateName: The certificate's common name. Defaults to `fullName` followed by
    ///     " anonymous signer".
    ///   - softwareName: The `Software` tag's name. Defaults to `fullName`.
    ///   - addresses: The web addresses. Defaults to none.
    ///   - feedbackAddress: The feedback address. Defaults to none.
    ///   - logSubsystem: The subsystem of logs and signposts, such as `org.example.camera`.
    ///   - notices: About's optional sentences. Defaults to none.
    public init(
        fullName: String, shortName: String, signerName: String? = nil, certificateName: String? = nil,
        softwareName: String? = nil, addresses: Addresses = Addresses(), feedbackAddress: String? = nil,
        logSubsystem: String, notices: Notices = Notices()
    ) {
        self.fullName = fullName
        self.shortName = shortName
        self.signerName = signerName ?? fullName
        self.certificateName = certificateName ?? "\(fullName) anonymous signer"
        self.softwareName = softwareName ?? fullName
        self.addresses = addresses
        self.feedbackAddress = feedbackAddress
        self.logSubsystem = logSubsystem
        self.notices = notices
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
