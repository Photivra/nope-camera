import Foundation

// When the "Keep This Video?" alert is on screen (the maintainer's decisions of 2026-12-30). App logic
// under the coverage gate (App/NopeUI/Logic/).
//
// Privacy rule (AGENTS.md, "Fail closed"): a video that still holds a detail is never saved, and never
// left waiting unseen, without the person's answer.

/// The state of the "Keep This Video?" alert. iOS can close an alert without a press, for example when
/// the text size changes the camera's layout; the question must then come back, or the camera would wait
/// for an answer nobody can give.
struct HeldRecordingQuestion: Equatable {
    /// How long the alert has been closed, without an answer, before it shows again: long enough for iOS
    /// to finish closing it and to run the action of a button that closed it.
    static let pauseBeforeShowingAgain = Duration.milliseconds(500)

    /// Whether the alert is on screen. The system sets it to `false` when it closes the alert.
    var isShown = false

    /// Whether the person pressed one of the buttons for the video held now, or for the last one while none
    /// is held.
    private(set) var isAnswered = false

    /// Creates the state: nothing is held and nothing shown.
    init() {}

    /// Shows the alert for a video that is held now, or ends it.
    ///
    /// Right after an answer iOS is still closing the alert, and one shown in that moment never appears: the
    /// state says it is shown and nothing asks (measured in the iOS 27.2 Simulator on 2026-12-31, with the
    /// second file of a recording held up to 3 ms after the first answer). A question after an answer
    /// therefore stays closed here and shows after ``pauseBeforeShowingAgain``, as one iOS closed.
    ///
    /// - Parameter isHeld: Whether a video waits for an answer.
    mutating func follow(isHeld: Bool) {
        isShown = isHeld && !isAnswered
        if isHeld { isAnswered = false }
    }

    /// Records that the person pressed one of the buttons.
    mutating func answer() {
        isAnswered = true
    }

    /// Whether the alert shows again: it closed, the video still waits and no button was pressed.
    ///
    /// - Parameter isHeld: Whether a video waits for an answer.
    /// - Returns: Whether to show it.
    func showsAgain(isHeld: Bool) -> Bool {
        isHeld && !isShown && !isAnswered
    }
}
