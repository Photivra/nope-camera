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
        question.follow(isHeld: false)
        question.follow(isHeld: true)
        #expect(question.isShown && !question.isAnswered)
        #expect(HeldRecordingQuestion.pauseBeforeShowingAgain == .milliseconds(500))
    }
}
