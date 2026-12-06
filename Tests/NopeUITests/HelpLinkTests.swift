import Foundation
import NopeCore
import SwiftUI
import Testing

@testable import NopeUI

/// The "?" and Learn More (`docs/design/manual-1.1.md`, 5.2, 20.4 and 20.7): the lookup of a
/// screen's topic, the push-or-sheet choice, and the words.
@MainActor
struct HelpLinkTests {
    /// The bundled manual.
    static func manual() throws -> Manual {
        try #require(ManualLibrary.bundled, "the bundled manual.json loads")
    }

    /// The screens this group draws a control on, with the topic each opens.
    static let screens: [(HelpScreen, ManualTopicID)] = [
        (.everyTag, "whats-in-this-photo"), (.shareStep, "share-a-copy"), (.shareSummary, "share-a-copy"),
        (.cameraAccess, "camera-access"), (.warning, "warnings"), (.lockScreenNotice, "lock-screen-settings"),
    ]

    @Test func eachScreenOpensItsTopic() throws {
        let manual = try Self.manual()
        for (screen, topic) in Self.screens {
            #expect(HelpLink.topic(forScreen: screen.rawValue, in: manual, offersHelp: true)?.id == topic, "\(screen)")
        }
    }

    @Test func noControlWhereHelpIsNotOfferedOrTheTopicIsNotInTheFile() throws {
        let manual = try Self.manual()
        // The Lock Screen camera has no Help.
        for (screen, _) in Self.screens {
            #expect(HelpLink.topic(forScreen: screen.rawValue, in: manual, offersHelp: false) == nil, "\(screen)")
        }
        // A screen the file has no topic for, and a file that can't be read.
        #expect(HelpLink.topic(forScreen: "screen.none", in: manual, offersHelp: true) == nil)
        #expect(HelpLink.topic(forScreen: HelpScreen.guideLastPage.rawValue, in: manual, offersHelp: true) == nil)
        #expect(HelpLink.topic(forScreen: HelpScreen.everyTag.rawValue, in: nil, offersHelp: true) == nil)
        // Help isn't offered unless the app turns it on.
        #expect(EnvironmentValues().offersHelp == false)
        #expect(EnvironmentValues().pushHelpTopic == nil)
    }

    @Test func pushedInsideSettingsAndASheetElsewhere() {
        #expect(HelpLink.presentation(canPush: true) == .push)
        #expect(HelpLink.presentation(canPush: false) == .sheet)
        let pushed = Pushed()
        let push = PushHelpTopicAction { topic, screen in pushed.items.append("\(topic.rawValue) from \(screen)") }
        push("warnings", from: HelpScreen.warning.rawValue)
        #expect(pushed.items == ["warnings from screen.warning"])
    }

    /// The topics a push action was given.
    @MainActor final class Pushed {
        /// Each push, as "topic from screen".
        var items: [String] = []
    }

    @Test func theWords() {
        #expect(String(localized: HelpText.learnMore) == "Learn More")
        #expect(String(localized: HelpText.learnMoreAbout("Share a copy")) == "Learn more about Share a copy")
        #expect(String(localized: HelpText.helpWithTopic("Warnings")) == "Help: Warnings")
        #expect(String(localized: HelpText.opensTopic) == "Opens Help at this topic.")
    }

    /// Draws a view off screen.
    ///
    /// - Parameter view: The view.
    /// - Returns: Whether it drew something.
    func draws(_ view: some View) -> Bool {
        ImageRenderer(content: view.frame(width: 390)).cgImage != nil
    }

    @Test func theControlsAndTheReaderDraw() throws {
        let manual = try Self.manual()
        for offersHelp in [true, false] {
            #expect(draws(LearnMoreLink(screen: .warning).environment(\.offersHelp, offersHelp)))
            #expect(draws(HelpButton(screen: .everyTag).environment(\.offersHelp, offersHelp)))
        }
        let topic = try #require(manual.topic("warnings"))
        #expect(draws(HelpTopicReader(manual: manual, topic: topic, screen: HelpScreen.warning.rawValue)))
    }
}
