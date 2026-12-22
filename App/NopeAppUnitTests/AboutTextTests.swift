import Foundation
import Testing

@testable import NopeUI

/// The About screen's statements that copy the site's words (issues #318 and #326): how mail to
/// the project is handled, and how the app was written. The site is the source
/// (`site/content/support.json`); each text here is its sentence, so one review covers both.
struct AboutTextTests {
    /// The support page's `emailNote`.
    static let feedbackHandling =
        "If you write, we use your message and email address only to answer you. We delete messages after 1 year, or sooner if you ask."

    /// The support page's answer to "Was the app built with AI?", without "Yes.", with straight
    /// apostrophes as the app's strings use.
    static let builtWithAI =
        "Most of the app's code and documentation was written with Claude, an AI model made by Anthropic, following the maintainer's planning direction and rules. Each change is checked by the project's automated tests before it is merged, and the history on GitHub shows which changes Claude helped write. The app itself adds no AI image processing to your photos."

    @Test func theFeedbackFooterIsTheSupportPagesSentence() {
        #expect(String(localized: AboutScreen.feedbackHandling) == Self.feedbackHandling)
        #expect(AboutScreen.feedbackHandling.table == "Honesty")
    }

    /// The footer names no service behind the address (the maintainer's request of 2026-12-16).
    @Test func theFeedbackFooterNamesNoService() {
        let text = String(localized: AboutScreen.feedbackHandling)
        #expect(!text.contains("Cloudflare"))
        #expect(!text.contains("provider"))
    }

    @Test func theAIStatementIsTheSitesAnswer() {
        #expect(String(localized: AboutScreen.builtWithAI) == Self.builtWithAI)
        #expect(AboutScreen.builtWithAI.table == "Honesty")
        #expect(AboutScreen.builtWithAIID == "settings.about.builtWithAI")
    }

    /// The statement keeps two facts apart, so it can't be read as AI in the camera: the code
    /// was written with an AI model's help, and the app adds no AI processing to photos.
    @Test func theAIStatementSaysTheAppAddsNoAIProcessing() {
        let text = String(localized: AboutScreen.builtWithAI)
        #expect(text.hasSuffix("The app itself adds no AI image processing to your photos."))
    }
}
