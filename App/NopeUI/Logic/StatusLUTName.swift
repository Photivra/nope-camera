import Foundation

// How the camera shows a LUT's name beside the format (the maintainer's question of 2026-12-28 about
// long names). App logic under the coverage gate (App/NopeUI/Logic/).

/// The LUT's name as the camera's format status shows it, in Photo and in Video.
///
/// Many `.cube` files are named after the picture their look was made from, such as
/// "Sunset.jpg". The camera leaves such an ending off, for the room. Settings, VoiceOver and the
/// saved files keep the name as it is.
enum StatusLUTName {
    /// The file name endings left off: pictures' and the LUT's own.
    static let hiddenEndings: Set<String> = ["cube", "dng", "heic", "heif", "jpeg", "jpg", "png", "tif", "tiff"]

    /// The name without a file name ending.
    ///
    /// - Parameter name: The LUT's name (`PictureStyle.name`), such as "Sunset.jpg".
    /// - Returns: "Sunset"; the name itself when it has none of ``hiddenEndings`` or is nothing else.
    static func shown(_ name: String) -> String {
        guard let dot = name.lastIndex(of: "."), hiddenEndings.contains(name[name.index(after: dot)...].lowercased()) else { return name }
        let rest = name[..<dot].trimmingCharacters(in: .whitespaces)
        return rest.isEmpty ? name : rest
    }
}
