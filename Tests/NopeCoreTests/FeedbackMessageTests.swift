import Foundation
import Testing

@testable import NopeCore

/// Send Feedback's draft (issue #144; `docs/design/release-1.1.md`, section 14): the mail link
/// for each version, build and system version, percent-encoded by RFC 6068, and holding nothing
/// but the address, the subject and the two lines.
struct FeedbackMessageTests {
    /// The draft of the design's figure, panel B.
    static let figure = FeedbackMessage(
        address: "hello@photivra.com", subject: "Photivra Nope Camera feedback", appLine: "Photivra Nope Camera 1.1.0 (57)", systemLine: "iOS 27.2")

    @Test func theAddressIsTheAppsOwn() {
        #expect(Self.figure.address == "hello@photivra.com")
        #expect(FeedbackMessage.urlScheme == "mailto")
        let other = FeedbackMessage(address: "feedback@example.org", subject: "S", appLine: "A", systemLine: "B")
        #expect(other.link == "mailto:feedback@example.org?subject=S&body=A%0D%0AB")
    }

    /// An address part that would break the link is encoded; the "@" between the parts stays.
    @Test func theAddressIsEncodedAroundItsAtSign() {
        #expect(FeedbackMessage.encodedAddress("a b?c@example.org") == "a%20b%3Fc@example.org")
        #expect(FeedbackMessage.encodedAddress("no-at-sign") == "no-at-sign")
    }

    @Test func theLinkOfTheFigure() {
        let message = Self.figure
        #expect(message.lines == ["Photivra Nope Camera 1.1.0 (57)", "iOS 27.2"])
        #expect(message.body == "Photivra Nope Camera 1.1.0 (57)\r\niOS 27.2")
        #expect(
            message.link
                == "mailto:hello@photivra.com?subject=Photivra%20Nope%20Camera%20feedback&body=Photivra%20Nope%20Camera%201.1.0%20%2857%29%0D%0AiOS%2027.2")
        #expect(message.url.absoluteString == message.link)
        #expect(message.url.scheme == "mailto")
    }

    @Test(arguments: [
        ("1.1.0", "57", "iOS 27.2"),
        ("1.0.0", "1", "iPadOS 26.5.1"),
        ("2.0.0-beta.1", "1234", "iOS 26.0"),
    ])
    func eachVersionBuildAndSystemReadsBack(version: String, build: String, system: String) throws {
        let appLine = "Photivra Nope Camera \(version) (\(build))"
        let message = FeedbackMessage(address: "hello@photivra.com", subject: "Photivra Nope Camera feedback", appLine: appLine, systemLine: system)
        let parts = try #require(URLComponents(url: message.url, resolvingAgainstBaseURL: false))
        #expect(parts.scheme == "mailto")
        #expect(parts.path == "hello@photivra.com")
        #expect(parts.queryItems?.map(\.name) == ["subject", "body"])
        #expect(parts.queryItems?.first(where: { $0.name == "subject" })?.value == "Photivra Nope Camera feedback")
        #expect(parts.queryItems?.first(where: { $0.name == "body" })?.value == "\(appLine)\r\n\(system)")
    }

    /// Characters that would end a field or start another (`&`, `=`, `?`, `#`, `+`, `%`), a line
    /// break, and letters outside ASCII are all encoded, so each field reads back unchanged.
    @Test func charactersThatNeedEncodingAreEncoded() throws {
        let subject = "Feedback & more = 100% #1? a+b"
        let appLine = "Photivra Nope Camera 1.1.0 (57&body=x)"
        let systemLine = "iPadOS 27.2 é ü 日本"
        let message = FeedbackMessage(address: "hello@photivra.com", subject: subject, appLine: appLine, systemLine: systemLine)
        let link = message.link
        let query = try #require(link.split(separator: "?", maxSplits: 1).last)
        // Exactly the two fields: nothing in a value breaks the query apart.
        #expect(query.split(separator: "&").count == 2)
        #expect(!query.contains("#"))
        #expect(!query.contains("+"))
        #expect(!query.contains(" "))
        #expect(link.allSatisfy { $0.isASCII })
        #expect(link.contains("%26"))
        #expect(link.contains("%3D"))
        #expect(link.contains("%25"))
        #expect(link.contains("%23"))
        #expect(link.contains("%2B"))
        #expect(link.contains("%C3%A9"))
        #expect(link.contains("%0D%0A"))
        let parts = try #require(URLComponents(url: message.url, resolvingAgainstBaseURL: false))
        #expect(parts.queryItems?.first(where: { $0.name == "subject" })?.value == subject)
        #expect(parts.queryItems?.first(where: { $0.name == "body" })?.value == "\(appLine)\r\n\(systemLine)")
    }

    /// The draft holds nothing but the address, the subject and the two lines: the link is made
    /// of exactly those, and the value has no other stored property.
    @Test func theDraftHoldsNothingElse() {
        let message = Self.figure
        let expected =
            "mailto:" + message.address + "?subject=" + FeedbackMessage.encoded(message.subject) + "&body="
            + FeedbackMessage.encoded(message.lines.joined(separator: "\r\n"))
        #expect(message.link == expected)
        #expect(message.lines.count == 2)
        let stored = Mirror(reflecting: message).children.compactMap(\.label)
        #expect(stored == ["address", "subject", "lines"])
    }

    @Test func onlyUnreservedCharactersStayAsTheyAre() {
        #expect(FeedbackMessage.encoded("AZaz09-._~") == "AZaz09-._~")
        #expect(FeedbackMessage.encoded("!*'();:@&=+$,/?#[] ") == "%21%2A%27%28%29%3B%3A%40%26%3D%2B%24%2C%2F%3F%23%5B%5D%20")
        #expect(FeedbackMessage.encoded("") == "")
    }

    @Test func theAppVersionComesFromTheInfoPlist() {
        let both = FeedbackMessage.appVersion(from: ["CFBundleShortVersionString": "1.1.0", "CFBundleVersion": "57"])
        #expect(both.version == "1.1.0")
        #expect(both.build == "57")
        let none = FeedbackMessage.appVersion(from: [:])
        #expect(none.version == "")
        #expect(none.build == "")
        let wrongType = FeedbackMessage.appVersion(from: ["CFBundleShortVersionString": 1, "CFBundleVersion": 57])
        #expect(wrongType.version == "")
        #expect(wrongType.build == "")
    }

    @Test func theSystemVersionAsPeopleReadIt() {
        #expect(FeedbackMessage.systemVersion(OperatingSystemVersion(majorVersion: 27, minorVersion: 2, patchVersion: 0)) == "27.2")
        #expect(FeedbackMessage.systemVersion(OperatingSystemVersion(majorVersion: 26, minorVersion: 5, patchVersion: 1)) == "26.5.1")
        #expect(FeedbackMessage.systemVersion(OperatingSystemVersion(majorVersion: 26, minorVersion: 0, patchVersion: 0)) == "26.0")
    }
}
