#if DEBUG
// Debug-only: opens Help over the camera for the UI tests, until Help has its entry points in
// Settings, the guide and About (group ML; docs/design/manual-1.1.md, 20.8). Release builds
// don't contain it.

import Foundation
import NopeCore
import NopeUI
import SwiftUI
import UIKit

/// Reads `-NopeSimulatedHelp <place>` and `-NopeSimulatedHelpFile <fixture>` from the launch arguments
/// (docs/TESTING.md, "The manual"):
///
/// - `-NopeSimulatedHelp` shows Help in a sheet over the camera when the app opens: `home`, `a-z`,
///   `search:<text>`, a topic id, `<topic id>#<anchor>`, or `link:<topic id>` (a topic opened as
///   a "?" on a page opens it, with All Help Topics at its foot).
/// - `-NopeSimulatedHelpFile` reads a fixture in place of the bundled file: `unreadable` (bytes that
///   aren't a manual), or `pictures` (one topic with a picture that shows and one that can't).
struct SimulatedHelp: ViewModifier {
    /// The launch argument that opens Help.
    static let openArgument = "-NopeSimulatedHelp"

    /// The launch argument that chooses a fixture file.
    static let fileArgument = "-NopeSimulatedHelpFile"

    /// The person's settings.
    let settings: NopeSettings

    /// The camera.
    let model: CameraModel

    /// The saved presets.
    let presets: SettingsPresets?

    /// Whether Help is shown.
    @State private var showsHelp = false

    /// The value after a launch argument, or `nil` without one.
    ///
    /// - Parameter argument: The argument.
    /// - Returns: Its value.
    static func value(of argument: String) -> String? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: argument), index + 1 < arguments.count else { return nil }
        return arguments[index + 1]
    }

    /// The content, with Help over it when the launch arguments ask for it.
    ///
    /// - Parameter content: The camera screen.
    func body(content: Content) -> some View {
        content
            .task { showsHelp = Self.value(of: Self.openArgument) != nil }
            .sheet(isPresented: $showsHelp) {
                ManualReader(
                    settings: settings, camera: model, presets: presets,
                    start: ReaderStart(argument: Self.value(of: Self.openArgument) ?? "home"),
                    file: Self.fixture(named: Self.value(of: Self.fileArgument)))
                .environment(\.manualImages, Self.images)
            }
    }

    /// The bytes of a fixture file, or `nil` for the bundled file.
    ///
    /// - Parameter name: The fixture's name, or `nil`.
    /// - Returns: Its bytes.
    static func fixture(named name: String?) -> Data? {
        switch name {
        case "unreadable": Data("This is not a manual.".utf8)
        case "pictures": Data(picturesManual.utf8)
        default: nil
        }
    }

    /// The picture of the `pictures` fixture that shows, drawn here (the bundle has no picture
    /// until they are captured); every other picture comes from the bundle.
    static let images = ManualImageProvider { name in
        guard name == shownPicture else { return ManualImageProvider.bundled.image(name) }
        return Image(uiImage: drawnPicture)
    }

    /// The fixture's picture that shows.
    static let shownPicture = "fixture-shown.heic"

    /// A 780 × 300 pixel picture: a white frame and bar on black, as the interface pictures are.
    static var drawnPicture: UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 2
        return UIGraphicsImageRenderer(size: CGSize(width: 390, height: 150), format: format).image { context in
            UIColor.black.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 390, height: 150))
            UIColor.white.setStroke()
            context.stroke(CGRect(x: 20, y: 20, width: 350, height: 110))
            UIColor.white.setFill()
            context.fill(CGRect(x: 150, y: 60, width: 90, height: 30))
        }
    }

    /// The `pictures` fixture: format 2, one group, one task topic with steps, one picture that
    /// shows and one whose file is missing.
    static let picturesManual = "{\"format\":2,\"language\":\"en\",\"groups\":[{\"id\":\"start-here\",\"title\":\"Start here\",\"subtitle\":\"\",\"topics\":[\"pictures\"]}],\"index\":[{\"entry\":\"Pictures\",\"topic\":\"pictures\"}],\"helpMap\":{},\"topics\":[{\"id\":\"pictures\",\"title\":\"Pictures in Help\",\"summary\":\"A topic with a picture that shows and a picture whose file is missing, for the tests.\",\"kind\":\"task\",\"group\":\"start-here\",\"keywords\":[],\"settings\":[],\"controls\":[],\"screens\":[],\"platforms\":[\"iphone\",\"ipad\"],\"needs\":null,\"since\":\"1.1.0\",\"related\":[],\"blocks\":[{\"type\":\"steps\",\"items\":[{\"blocks\":[{\"type\":\"paragraph\",\"spans\":[{\"text\":\"Look at the picture.\"}]},{\"type\":\"figure\",\"shot\":\"fixture-shown\",\"image\":\"fixture-shown.heic\",\"alt\":\"A white frame around a white bar, on black.\",\"caption\":\"The picture that shows.\"}]}]},{\"type\":\"heading\",\"text\":\"Missing\",\"anchor\":\"missing\"},{\"type\":\"figure\",\"shot\":\"fixture-missing\",\"image\":\"fixture-missing.heic\",\"alt\":\"A picture whose file is not in the app.\",\"caption\":\"The picture that can't be shown.\"}],\"hash\":\"\"}]}"
}
#endif
