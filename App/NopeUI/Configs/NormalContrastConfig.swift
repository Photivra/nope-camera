import Foundation
import NopeCore

// Viewfinder Look's Normal Contrast (issues #22 and #393; decisions V6 and V25): the tables that
// show Apple Log and Apple Log 2 video with the contrast and colors of Rec. 709 video. The app
// sets one on the viewfinder only while the person has chosen it; it is never recorded.
//
// The tables hold OpenColorIO 2.6.0's own conversion, from its built-in config
// studio-config-v5.0.0_aces-v2.1_ocio-v2.6: "Apple Log" or "Apple Log 2" through the view
// "ACES 2.0 - SDR 100 nits (Rec.709)" on the display "Rec.1886 Rec.709 - Display". They are in
// App/NopeUIResources/NormalContrast.json, which scripts/build-normal-contrast.py makes and checks.

/// Photivra Nope Camera's Normal Contrast tables, one for each log curve.
///
/// ACES 2.0 maps all the light Log holds, 12 times a white card, into Rec. 709, and keeps each
/// color's hue as it gets brighter. A gray card shows at 0.38 of the signal and a white card at
/// 0.72. Another app or an editor may show the video otherwise.
enum NormalContrastConfig {
    /// The tables' size along each axis. Measured against the exact conversion, in steps of 8-bit
    /// video: for 20,000 colors of Rec. 709 scenes, from 4 stops under to 4 over, the mean error is
    /// 0.3 and 99 in 100 are within 2.0; for 20,000 random signals, 0.5 and 8.3.
    static let size = 33

    /// The bundled file: each table is `size³` colors, red changing fastest, then green, then blue
    /// (the `.cube` order), each color three 16-bit little-endian integers, 65,535 for a signal of 1.
    struct File: Decodable {
        /// The tables' size along each axis.
        let size: Int
        /// The table for Apple Log.
        let appleLog: Data
        /// The table for Apple Log 2.
        let appleLog2: Data
    }

    /// The table for a log format, read the first time one is asked for. It is `nil` only if the
    /// bundled file couldn't be read, which the unit tests show it can.
    ///
    /// - Parameter curve: The log format.
    /// - Returns: The table.
    static func table(for curve: VideoFormat.LogCurve) -> ColorLookupTable? {
        bundled?[curve]
    }

    /// The bundled tables, or `nil` when the file is missing. `NopeUIResources.bundle` is looked for
    /// beside the running program and then beside this code, which in the unhosted unit tests is the
    /// test bundle, as the interface's own accessor does (`App/NopeUI/ModuleBundle.swift`): each
    /// target compiles this folder, and that accessor is internal to the interface.
    private static let bundled = [Bundle.main, Bundle(for: BundleToken.self)]
        .compactMap { $0.url(forResource: "NopeUIResources", withExtension: "bundle") }
        .compactMap { Bundle(url: $0)?.url(forResource: "NormalContrast", withExtension: "json") }
        .first
        .flatMap { try? Data(contentsOf: $0) }
        .map { tables(from: $0) }

    /// A class of the target that compiles this file, so that `Bundle(for:)` names its bundle.
    private final class BundleToken {}

    /// Reads the file's tables.
    ///
    /// - Parameter data: The file's bytes.
    /// - Returns: The tables, without one that isn't valid.
    static func tables(from data: Data) -> [VideoFormat.LogCurve: ColorLookupTable] {
        guard let file = try? JSONDecoder().decode(File.self, from: data) else { return [:] }
        return [.appleLog: file.appleLog, .appleLog2: file.appleLog2]
            .compactMapValues { try? ColorLookupTable(size: file.size, entries: entries(from: $0)) }
    }

    /// A table's colors.
    ///
    /// - Parameter data: The colors as the file holds them (``File``).
    /// - Returns: The colors; an incomplete last one is left out.
    static func entries(from data: Data) -> [ColorLookupTable.Color] {
        let bytes = [UInt8](data)
        let signal = { (index: Int) in Float(UInt16(bytes[index]) | UInt16(bytes[index + 1]) << 8) / 65_535 }
        return (0..<bytes.count / 6).map { color in
            ColorLookupTable.Color(red: signal(color * 6), green: signal(color * 6 + 2), blue: signal(color * 6 + 4))  // not-a-color: a table entry
        }
    }
}
