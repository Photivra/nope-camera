import NopeCore
import SwiftUI

/// The "Keep This Video?" alert (the maintainer's decisions of 2026-12-30): shown while the video
/// being saved still holds a detail the app normally leaves out and couldn't remove
/// (`VideoModel.heldDetails`). The video stays where it was recorded until the person answers:
/// Keep Video saves it as it is, Delete Video deletes it. The alert is the system's.
struct HeldRecordingAlert: ViewModifier {
    /// The camera model.
    let model: CameraModel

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
        content.alert(
            Text(verbatim: HeldRecordingText.title),
            isPresented: Binding(
                get: { model.video.heldDetails != nil },
                // The system closes an alert only through one of its buttons, which answer.
                set: { _ in }),
            presenting: model.video.heldDetails
        ) { _ in
            Button(role: .destructive) {
                Task { await model.send(.video(.answerHeldRecording(keep: false))) }
            } label: {
                Text(verbatim: HeldRecordingText.delete)
            }
            Button {
                Task { await model.send(.video(.answerHeldRecording(keep: true))) }
            } label: {
                Text(verbatim: HeldRecordingText.keep)
            }
        } message: { details in
            Text(verbatim: HeldRecordingText.message(for: details))
        }
    }
}
