import Foundation

/// The draft that About's Send Feedback hands to the mail app (issue #144;
/// `docs/design/release-1.1.md`, section 14): the app's address, a subject and two lines,
/// the app's version and build and the system's version, and nothing else.
///
/// Stability: stable since 1.2.
///
/// Privacy: the draft holds no device model, identifier, setting, log, photo or attachment
/// (AGENTS.md, "Nothing in the app or its files can track the user"). The two lines are shown in
/// the draft, where the person can edit or delete them, and the person decides whether to send.
/// The app sends nothing itself: it hands ``url`` to the system when the person taps the row, and
/// links no mail framework or network code (AGENTS.md, "No network, no analytics").
///
/// The interface localizes the subject and the two lines and passes them in; this value only
/// joins them into one mail link with percent-encoding, by RFC 6068
/// (<https://www.rfc-editor.org/rfc/rfc6068>). It is the only app code that builds a mail link;
/// `scripts/check-security.sh` is to fail on a mail address link anywhere else in app code.
///
/// ```swift
/// let message = FeedbackMessage(
///     address: "feedback@example.org",
///     subject: "Example Camera feedback",
///     appLine: "Example Camera 1.1.0 (57)",
///     systemLine: "iOS 27.2")
/// openURL(message.url)
/// ```
public struct FeedbackMessage: Equatable, Sendable {
    /// The scheme of the mail link, without its colon, so that other code can recognize the link
    /// without spelling it out.
    public static let urlScheme = "mailto"

    /// The characters left as they are in a field of the link: RFC 3986's unreserved
    /// characters (letters, digits, "-", ".", "_" and "~"). Every other character, a space and a
    /// line break included, is percent-encoded as UTF-8, which RFC 6068, section 2, allows for
    /// any character of a header field or the body.
    static let unencoded = CharacterSet(
        charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")

    /// The line break between the body's two lines: CRLF, which RFC 6068, section 5, asks for in
    /// a body (it is encoded as `%0D%0A`).
    static let lineBreak = "\r\n"

    /// The draft's only recipient: the app's own address, which the app passes (the package names
    /// no address; decision 209).
    public let address: String

    /// The draft's subject.
    public let subject: String

    /// The body's two lines, in order: the app's version and build, then the system's version.
    public let lines: [String]

    /// Creates the draft.
    ///
    /// - Parameters:
    ///   - address: The recipient, the app's own address, such as `feedback@example.org`. It is
    ///     percent-encoded like the other fields.
    ///   - subject: The subject, localized by the interface.
    ///   - appLine: The first line: the app's name, version and build.
    ///   - systemLine: The second line: the system's name and version.
    public init(address: String, subject: String, appLine: String, systemLine: String) {
        self.address = address
        self.subject = subject
        lines = [appLine, systemLine]
    }

    /// The body: the two lines, one per line.
    public var body: String { lines.joined(separator: Self.lineBreak) }

    /// The mail link as text: the scheme, the address, then the subject and the body,
    /// percent-encoded.
    public var link: String {
        "\(Self.urlScheme):\(Self.encodedAddress(address))?subject=\(Self.encoded(subject))&body=\(Self.encoded(body))"
    }

    /// The mail link, handed to the system when the person taps Send Feedback.
    ///
    /// ``link`` is ASCII only and every field is percent-encoded, so it is always a valid URL.
    public var url: URL { URL(string: link)! }

    /// Percent-encodes a field of the link.
    ///
    /// - Parameter text: The subject or the body.
    /// - Returns: The text with every character outside ``unencoded`` percent-encoded as UTF-8.
    static func encoded(_ text: String) -> String {
        // Every Swift string is valid Unicode, so the encoding can't fail.
        text.addingPercentEncoding(withAllowedCharacters: unencoded)!
    }

    /// Percent-encodes the address, keeping the "@" that separates its two parts (RFC 6068,
    /// section 2, `addr-spec`).
    ///
    /// - Parameter address: The recipient.
    /// - Returns: Each part encoded as ``encoded(_:)`` encodes a field, joined by "@".
    static func encodedAddress(_ address: String) -> String {
        address.split(separator: "@", omittingEmptySubsequences: false).map { encoded(String($0)) }.joined(separator: "@")
    }

    /// The app's version and build from an Info.plist dictionary, for the first line.
    ///
    /// - Parameter info: The app's Info.plist values.
    /// - Returns: `CFBundleShortVersionString` and `CFBundleVersion`, each empty when missing.
    public static func appVersion(from info: [String: Any]) -> (version: String, build: String) {
        (info["CFBundleShortVersionString"] as? String ?? "", info["CFBundleVersion"] as? String ?? "")
    }

    /// The system's version as people read it, for the second line: "27.2", or "27.2.1" with a
    /// patch number.
    ///
    /// - Parameter version: The version, such as `ProcessInfo.processInfo.operatingSystemVersion`.
    /// - Returns: The major and minor versions, and the patch version when it isn't zero.
    public static func systemVersion(_ version: OperatingSystemVersion) -> String {
        let majorMinor = "\(version.majorVersion).\(version.minorVersion)"
        return version.patchVersion == 0 ? majorMinor : "\(majorMinor).\(version.patchVersion)"
    }
}
