import Foundation
import NopeCore
import SwiftUI
import UIKit
import Testing

@testable import NopeUI

/// About's Feedback section (issue #144; `docs/design/release-1.1.md`, section 14): the draft
/// Send Feedback builds from the app's version and the system's version, and the issues link.
@MainActor
struct FeedbackDraftTests {
    /// The system's name in the draft: the catalog's device variant says iPadOS on iPad.
    static var systemName: String { UIDevice.current.userInterfaceIdiom == .pad ? "iPadOS" : "iOS" }

    @Test func theDraftHasTheSubjectAndTheTwoLines() {
        let message = AboutScreen.feedbackMessage(
            info: ["CFBundleShortVersionString": "1.1.0", "CFBundleVersion": "57"],
            system: OperatingSystemVersion(majorVersion: 27, minorVersion: 2, patchVersion: 0))
        #expect(message.subject == "Photivra Nope Camera feedback")
        #expect(message.lines == ["Photivra Nope Camera 1.1.0 (57)", "\(Self.systemName) 27.2"])
        #expect(message.url.scheme == FeedbackMessage.urlScheme)
    }

    @Test func aVersionWithCharactersThatNeedEncoding() throws {
        let message = AboutScreen.feedbackMessage(
            info: ["CFBundleShortVersionString": "1.1.0 beta&1", "CFBundleVersion": "57#2"],
            system: OperatingSystemVersion(majorVersion: 26, minorVersion: 5, patchVersion: 1))
        #expect(message.lines == ["Photivra Nope Camera 1.1.0 beta&1 (57#2)", "\(Self.systemName) 26.5.1"])
        let parts = try #require(URLComponents(url: message.url, resolvingAgainstBaseURL: false))
        #expect(parts.path == "hello@photivra.com")
        #expect(message.address == AboutScreen.feedbackAddress)
        #expect(
            parts.queryItems?.first(where: { $0.name == "body" })?.value
                == "Photivra Nope Camera 1.1.0 beta&1 (57#2)\r\n\(Self.systemName) 26.5.1")
    }

    @Test func theDefaultsAreThisAppAndThisSystem() {
        let message = AboutScreen.feedbackMessage()
        let system = FeedbackMessage.systemVersion(ProcessInfo.processInfo.operatingSystemVersion)
        #expect(message.lines.count == 2)
        #expect(message.lines[1].hasSuffix(" " + system))
    }

    @Test func theIssuesLinkIsHTTPS() {
        #expect(AboutScreen.issuesURL.scheme == "https")
        #expect(AboutScreen.issuesURL.absoluteString == "https://github.com/Photivra/nope-camera/issues")
        #expect(AboutScreen.issuesValue == "github.com/Photivra/nope-camera/issues")
        #expect("https://" + AboutScreen.issuesValue == AboutScreen.issuesAddress)
    }

    @Test func theSentenceWhenMailDidNotOpen() {
        #expect(
            String(localized: AboutScreen.mailDidNotOpenSentence)
                == "Mail didn't open. You can write to this address from any mail app. Touch and hold the address to copy it.")
    }
}
