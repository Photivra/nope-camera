import Foundation
import SwiftUI
import Testing
import UIKit

@testable import NopeCore
@testable import NopeUI

/// The camera's notices moved to the shared forms (issue #221, part 2;
/// docs/design/release-1.1-final.md, 3.3 and 3.4; docs/design/NOTICES.md): the failure banner's
/// title and sentence for every error, its one action, the warning chips' severity, and the
/// assistant's hint.
@MainActor
struct CameraNoticeTests {
    /// Every capture error.
    static let errors: [CaptureError] = [
        .notRunning, .configurationFailed, .captureFailed, .blankPicture, .developmentFailed, .metadataNotAllowed,
        .photosAccessDenied, .saveFailed, .bracketNotReady, .savingUnavailable,
    ]

    /// Design 3.4: the title says what happened, the sentence why. The facts are those of 1.1.0's
    /// one-sentence messages.
    @Test func everyErrorHasTheTitleAndSentenceOfTheDesign() {
        let expected: [CaptureError: (String, String)] = [
            .notRunning: ("No Photo Taken", "The camera is paused."),
            .configurationFailed: ("No Photo Taken", "Try again."),
            .captureFailed: ("No Photo Taken", "Try again."),
            .blankPicture: ("No Photo Taken", "The camera sent a blank picture."),
            .developmentFailed: ("Photo Not Saved", "It couldn't be developed. Try again."),
            .metadataNotAllowed: (
                "Photo Not Saved", "Photivra Nope Camera couldn't confirm that the photo holds only the details you chose."
            ),
            .photosAccessDenied: (
                "Photo Not Saved", "Photivra Nope Camera isn't allowed to add photos. You can allow it in the Settings app."
            ),
            .saveFailed: ("Photo Not Saved", "The photo library couldn't add it. Try again."),
            .bracketNotReady: ("No Photos Taken", "The camera wasn't ready for the bracket. Try again."),
            .savingUnavailable: ("Photo Not Saved", "This version of the app can't save photos."),
        ]
        for error in Self.errors {
            #expect(CaptureMessages.title(for: error) == expected[error]?.0, "\(error)")
            #expect(CaptureMessages.sentence(for: error) == expected[error]?.1, "\(error)")
        }
    }

    /// The title is title case with no period; the sentence is whole, with its period, and never
    /// repeats the title's "not saved" or "not taken".
    @Test func titlesAreTitlesAndSentencesAreSentences() {
        for error in Self.errors {
            let title = CaptureMessages.title(for: error)
            let sentence = CaptureMessages.sentence(for: error)
            #expect(!title.hasSuffix("."), "\(error)")
            #expect(title.split(separator: " ").allSatisfy { $0.first?.isUppercase == true || $0.first?.isNumber == true }, "\(error)")
            #expect(sentence.hasSuffix("."), "\(error)")
            #expect(sentence.first?.isUppercase == true, "\(error)")
            #expect(!sentence.lowercased().contains("not saved") && !sentence.contains("No photo"), "\(error)")
        }
    }

    /// A photo that was not taken or not saved is a failure; the banner offers Try Again or Open
    /// Settings as before, and nothing after a stopped bracket.
    @Test func theBannerIsAFailureWithItsOneAction() {
        let banner = FailureBanner(error: .captureFailed, canCapture: true, tryAgain: {}, dismiss: {})
        #expect(banner.title == "No Photo Taken")
        #expect(banner.sentence == "Try again.")
        #expect(banner.action == .tryAgain)
        #expect(FailureBanner(error: .photosAccessDenied, canCapture: true, tryAgain: {}, dismiss: {}).action == .openSettings)
        #expect(FailureBanner(error: .notRunning, canCapture: true, tryAgain: {}, dismiss: {}).action == nil)
    }

    /// A bracket that stopped keeps "Bracket stopped:" at the start of the sentence, under the
    /// error's title, and offers only Dismiss.
    @Test func aStoppedBracketStartsTheSentenceAndOffersNoAction() {
        let banner = FailureBanner(
            error: .saveFailed, canCapture: true, tryAgain: {}, dismiss: {},
            failedBracket: BracketProgress(taken: 3, saved: 1, total: 3))
        #expect(banner.title == "Photo Not Saved")
        #expect(banner.sentence == "Bracket stopped: 1 of 3 photos saved. The photo library couldn't add it. Try again.")
        #expect(banner.action == nil)
    }

    /// Photos couldn't be opened: the camera banner's title (string 411), and the viewer's line
    /// and the announcement keep the sentence.
    @Test func photosNotOpenedHasATitleAndKeepsItsSentence() {
        #expect(PhotosNotOpenedMessage.title == "Photos Couldn't Be Opened")
        #expect(PhotosNotOpenedMessage.text == "Photos couldn't be opened.")
    }

    /// Every warning chip is a warning: a condition that may matter for the coming photos.
    @Test func everyWarningChipIsAWarning() {
        let store = MemoryDefaults(name: "CameraNoticeTests.chips")
        store.removePersistentDomain(forName: "CameraNoticeTests.chips")
        let model = CameraModel(driveOptions: DriveConfig.options, timingOptions: TimingConfig.options, backend: SimulatedCaptureBackend(permission: .authorized, capturePreference: .bayerRAWWhereAvailable))
        let settings = NopeSettings(defaults: store)
        settings.setSignsPhotos(true)
        let context = CameraControlContext(model: model, settings: settings)
        let warnings = CameraWarnings.current(context, lastSignature: .unsigned(.failed))
        #expect(warnings.map(\.id) == ["signing"])
        #expect(warnings.allSatisfy { $0.severity == .warning })
        #expect(warnings.first?.title == "Not Signed")
        #expect(warnings.first?.explanation == "Saved. Not signed: the signature couldn't be created.")
        #expect(CameraWarning(id: "test", title: "T", explanation: "E").severity == .warning)
        #expect(CameraWarning(id: "test", title: "T", explanation: "E", severity: .information).severity == .information)
    }

    /// The assistant's hint leads with who ran the action, in the words VoiceOver already used.
    @Test func theAssistantHintSaysWhoRanTheAction() {
        let hint = AssistantNoticeHint(sentence: "Now using the ultra wide camera.", close: {})
        #expect(AssistantAccessText.hintText(hint.sentence) == "Siri or Shortcuts. Now using the ultra wide camera.")
        #expect(UIImage(systemName: AssistantNoticeHint.systemImage) != nil, "the symbol exists")
    }

    /// The lines of This Session on the Assistant Access page: the action, then what happened. What is
    /// recorded for each answer and each Ask First choice is in `AssistantAccessTests`.
    @Test func aSessionLineSaysTheActionAndWhatHappened() {
        let lines: [(AssistantRequestResult, String)] = [
            (.askedAllowed, "Switch Lens. Asked, allowed."), (.askedCancelled, "Switch Lens. Asked, canceled."),
            (.ranWithoutAsking, "Switch Lens. Ran without asking."), (.refused, "Switch Lens. Refused."),
        ]
        for (result, line) in lines {
            #expect(AssistantAccessText.line(for: AssistantRequestRecord(id: 1, action: .switchLens, result: result)) == line)
        }
    }

    /// The symbols the camera's notices name exist on this system.
    @Test func theHintSymbolsExist() {
        for name in ["hand.raised", "camera.macro", "rectangle.split.2x1", NoticeSeverity.warning.systemImage] {
            #expect(UIImage(systemName: name) != nil, "\(name)")
        }
    }
}
