import NopeCore
import SwiftUI

/// The "Keep This Video?" alert (the maintainer's decisions of 2026-12-30): shown while the video
/// being saved still holds a detail the app normally leaves out and couldn't remove
/// (`VideoModel.heldDetails`). The video stays where it was recorded until the person answers:
/// Keep Video saves it as it is, Delete Video deletes it. Escape is Keep Video, the answer that loses
/// nothing. If iOS closes the alert without a press, it shows again (``HeldRecordingQuestion``). The alert
/// is the system's. While it waits, the camera shows its picture without its controls.
struct HeldRecordingAlert: ViewModifier {
    /// The camera model.
    let model: CameraModel

    /// Whether the alert is shown, and answered.
    @State private var question = HeldRecordingQuestion()

    /// Creates the modifier.
    ///
    /// - Parameter model: The camera model.
    init(model: CameraModel) {
        self.model = model
    }

    /// The content with the alert.
    ///
    /// - Parameter content: The camera screen.
    /// - Returns: The view.
    func body(content: Content) -> some View {
        let isHeld = model.video.heldDetails != nil
        // Behind the alert only the live picture stays: the controls can't be used while it waits, and
        // Apple's audit reported their dimmed texts, which nothing can reach, as inaccessible
        // (docs/TESTING.md, "The camera's texts behind Keep This Video?"). They keep their places.
        content.opacity(isHeld ? 0 : 1).alert(
            Text(verbatim: HeldRecordingText.title),
            isPresented: $question.isShown,
            presenting: model.video.heldDetails
        ) { _ in
            Button(role: .destructive) {
                answer(keep: false)
            } label: {
                Text(verbatim: HeldRecordingText.delete)
            }
            // The cancel role: without one, iOS adds a Cancel button of its own, which answers nothing.
            Button(role: .cancel) {
                answer(keep: true)
            } label: {
                Text(verbatim: HeldRecordingText.keep)
            }
        } message: { details in
            Text(verbatim: HeldRecordingText.message(for: details))
        }
        // The details, not whether there are any: the second file of a recording can be held in the same
        // update in which the first was answered.
        .onChange(of: model.video.heldDetails, initial: true) { _, details in question.follow(isHeld: details != nil) }
        .task(id: Wait(question: question, details: model.video.heldDetails)) {
            guard question.showsAgain(isHeld: isHeld) else { return }
            try? await Task.sleep(for: HeldRecordingQuestion.pauseBeforeShowingAgain)
            guard !Task.isCancelled, question.showsAgain(isHeld: model.video.heldDetails != nil) else { return }
            question.isShown = true
        }
    }

    /// What the pause before the alert shows again belongs to: it starts anew when either changes.
    private struct Wait: Equatable {
        /// Whether the alert is shown, and answered.
        let question: HeldRecordingQuestion
        /// What the video that waits holds, or `nil` while none waits.
        let details: [HeldDetail]?
    }

    /// Sends the person's answer.
    ///
    /// - Parameter keep: Whether to save the video as it is, rather than delete it.
    private func answer(keep: Bool) {
        question.answer()
        Task { await model.send(.video(.answerHeldRecording(keep: keep))) }
    }
}
