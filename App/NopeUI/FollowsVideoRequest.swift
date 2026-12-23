import NopeCore
import SwiftUI

/// Follows a request to open the camera in Video, from the Open nope. in Video control (issue #22;
/// docs/design/release-1.3-ux.md, section 10). It changes the mode and never starts a recording.
/// While the camera is set to Photo Only it says so and changes nothing.
struct FollowsVideoRequest: ViewModifier {
    /// The camera's video.
    let video: VideoModel

    /// The person's settings, whose camera mode the camera follows.
    let settings: NopeSettings

    /// Closes what is open over the camera and wakes it.
    let showCamera: () -> Void

    /// Creates the modifier.
    ///
    /// - Parameters:
    ///   - video: The camera's video.
    ///   - settings: The person's settings.
    ///   - showCamera: Closes what is open over the camera and wakes it.
    init(video: VideoModel, settings: NopeSettings, showCamera: @escaping () -> Void) {
        self.video = video
        self.settings = settings
        self.showCamera = showCamera
    }

    /// Whether the message about Photo Only is shown.
    @State private var saysPhotoOnly = false

    /// The camera, following the request, also one made before the camera was ready.
    ///
    /// - Parameter content: The camera.
    func body(content: Content) -> some View {
        content
            .onChange(of: ScreenRequest.shared.wantsVideo, initial: true) { follow() }
            .alert(
                Text("Video Is Off", bundle: .module, comment: "Title of the alert after the person pressed the Open nope. in Video control while the camera is set to take only photos (issue #22)."),
                isPresented: $saysPhotoOnly
            ) {
                Button(role: .cancel) {} label: {
                    Text("OK", bundle: .module, comment: "Closes the alert that says the camera is set to Photo Only.")
                }
            } message: {
                Text("The camera is set to Photo Only. Change Camera in Settings, Shooting Modes.", bundle: .module, comment: "The app's message after its Video control was pressed while the camera is set to take only photos (issue #22, string VT92). Photo Only, Camera, Settings and Shooting Modes are names in the app: use their translations.")
            }
    }

    /// Takes the request and does what it asks.
    private func follow() {
        switch ScreenRequest.shared.takeVideoRequest(isAvailable: video.isAvailable, offer: settings.cameraModeOffer) {
        case .open:
            showCamera()
            settings.setCameraMode(.video)
        case .isPhotoOnly:
            showCamera()
            saysPhotoOnly = true
        case .none: break
        }
    }
}
