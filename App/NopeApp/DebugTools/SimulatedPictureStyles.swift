#if DEBUG
// Debug-only: picture styles in the UI tests (issue #362). A style only comes in through the system
// Files picker, which belongs to iOS, so without this no test could have one. Release builds don't
// contain it.

import Foundation
import NopeCore

/// Reads `-NopeSimulatedPictureStyles <names>` from the launch arguments: a comma-separated list of
/// names, one style each, imported into the launch's own empty library as picked files are. Each
/// style's table changes no color, and is made here: the app bundles no picture style.
@MainActor
enum SimulatedPictureStyles {
    /// The launch argument: `-NopeSimulatedPictureStyles`.
    static let argument = "-NopeSimulatedPictureStyles"

    /// The smallest table, with every corner of the color cube left where it is.
    static let unchangedTable = """
        LUT_3D_SIZE 2
        0 0 0
        1 0 0
        0 1 0
        1 1 0
        0 0 1
        1 0 1
        0 1 1
        1 1 1
        """

    /// Imports the styles the launch arguments name; does nothing without the argument.
    ///
    /// - Parameter styles: The launch's library.
    static func add(to styles: PictureStyles) {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: argument), index + 1 < arguments.count else { return }
        let files = arguments[index + 1].split(separator: ",").map {
            PictureStyleFile(fileName: "\($0).cube", data: Data(unchangedTable.utf8))
        }
        _ = styles.importFiles(files)
    }
}
#endif
