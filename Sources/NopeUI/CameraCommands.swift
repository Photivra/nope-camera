import NopeCore
import SwiftUI

/// The Camera menu: "Take Photo" with the Space bar, for a hardware keyboard on iPad or iPhone;
/// and in the system's Help menu, "Photivra Nope Camera Help" (decision M9, string R30 of
/// `docs/design/manual-1.1.md`), which opens Help's home page in Settings.
///
/// Command-? reaches it through the system: in the iOS 27.2 iPad Simulator, Command-? opens the
/// menu bar's Help menu with its search field and this command under it, and a Command-? of the
/// app's own is not given to the command (the menu shows it with no shortcut, and the key did
/// nothing), so the command has none. iPhone has no menu bar, so the command is iPad's.
///
/// Menu commands appear in the iPadOS menu bar and in the keyboard shortcuts overlay (hold
/// Command), so the shortcut can be discovered there. Return is not a shortcut: a bare Return
/// key command, in the menu or on the shutter button, didn't fire in the iOS 27.2 Simulator's
/// UI tests, so only Space is offered until a device check shows otherwise. The command sends `CameraIntent.capture`, which the model
/// ignores when a photo can't be taken, and it is disabled whenever the shutter is. While the
/// Last Photo viewer is open it closes the viewer instead and takes no photo (decision V1).
///
/// Full Keyboard Access keeps the Space bar for the focused control: a key command without
/// `wantsPriorityOverSystemBehavior` yields to system behavior (UIKit, `UIKeyCommand`).
///
/// The Help command asks the camera screen to open Help (``HelpMenuRequest``), which does so
/// only where it offers Help, not in the Lock Screen camera. A focused scene value was not used:
/// with `@FocusedValue` in this type, none of the app's commands fired in the iOS 27.2
/// Simulator, Space included. The app has one scene (`UIApplicationSupportsMultipleScenes` is
/// false), so one shared request reaches the one camera screen.
///
/// Add it to the app's scene:
///
/// ```swift
/// WindowGroup { CameraScreen(model: model) }
///     .commands { CameraCommands(model: model) }
/// ```
public struct CameraCommands: Commands {
    /// The model that takes the photo.
    private let model: CameraModel

    /// Creates the Camera menu.
    ///
    /// - Parameter model: The model that takes the photo; the same one the camera screen shows.
    public init(model: CameraModel) {
        self.model = model
    }

    /// The Camera menu with its one command, and the Help command in the system's Help menu.
    public var body: some Commands {
        CommandMenu(Text("Camera", bundle: .module, comment: "Name of the menu with camera commands, in the iPad menu bar and keyboard shortcuts overlay.")) {
            Button {
                // While the Last Photo viewer is open, Take Photo closes it and takes no photo, as
                // the hardware shutter does (docs/design/BUILD-SPEC.md, 3.14, decision V1).
                let intent: CameraIntent = model.isViewerOpen ? .setViewerOpen(false) : .capture
                Task { await model.send(intent) }
            } label: {
                Text("Take Photo", bundle: .module, comment: "VoiceOver and Voice Control name of the shutter button.")
            }
            .keyboardShortcut(.space, modifiers: [])
            .disabled(!model.canPressShutter && !model.isViewerOpen)
        }
        CommandGroup(replacing: .help) {
            Button {
                HelpMenuRequest.shared.request()
            } label: {
                Text("Photivra Nope Camera Help", bundle: .module, comment: "Command in the iPad menu bar's Help menu, which Command-? opens: opens the app's Help, its manual (string R30). Photivra Nope Camera is the app's full name.")
            }
        }
    }
}

/// The Help menu's request to open Help, which the camera screen follows (``CameraCommands``).
@MainActor @Observable
final class HelpMenuRequest {
    /// The one request of the app's one scene.
    static let shared = HelpMenuRequest()

    /// How many times Help was asked for: the camera screen opens Help each time it grows.
    private(set) var count = 0

    /// Creates a request; the app uses ``shared``.
    init() {}

    /// Asks the camera screen to open Help's home page.
    func request() {
        count += 1
    }
}
