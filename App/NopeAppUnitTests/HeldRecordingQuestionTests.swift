import Testing

@testable import NopeUI

/// When the "Keep This Video?" alert shows: for each held video, and again after iOS closed it without an
/// answer.
struct HeldRecordingQuestionTests {
    @Test func theAlertFollowsTheHeldVideo() {
        var question = HeldRecordingQuestion()
        #expect(!question.isShown && !question.isAnswered && !question.showsAgain(isHeld: false))
        question.follow(isHeld: true)
        #expect(question.isShown && !question.showsAgain(isHeld: true))
        question.follow(isHeld: false)
        #expect(!question.isShown && !question.showsAgain(isHeld: false))
    }

    @Test func anAlertClosedWithoutAPressShowsAgain() {
        var question = HeldRecordingQuestion()
        question.follow(isHeld: true)
        question.isShown = false
        #expect(question.showsAgain(isHeld: true))
        #expect(!question.showsAgain(isHeld: false))
        question.isShown = true
        #expect(!question.showsAgain(isHeld: true))
    }

    @Test func anAnsweredAlertStaysClosedUntilTheNextVideo() {
        var question = HeldRecordingQuestion()
        question.follow(isHeld: true)
        question.answer()
        question.isShown = false
        #expect(!question.showsAgain(isHeld: true))
        // The next one, also the second file of the same recording, shows after the pause: iOS may still be
        // closing the alert.
        question.follow(isHeld: false)
        #expect(!question.showsAgain(isHeld: false))
        question.follow(isHeld: true)
        #expect(!question.isShown && !question.isAnswered && question.showsAgain(isHeld: true))
        // Also when both changes come as one.
        question.isShown = true
        question.answer()
        question.follow(isHeld: true)
        #expect(!question.isShown && question.showsAgain(isHeld: true))
        #expect(HeldRecordingQuestion.pauseBeforeShowingAgain == .milliseconds(500))
    }
}
