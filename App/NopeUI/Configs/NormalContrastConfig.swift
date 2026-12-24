import Foundation
import NopeCore

// Viewfinder Look's Normal Contrast (issues #22 and #393; decisions V6 and V25): the tables that
// show Apple Log and Apple Log 2 video as ordinary video. The app sets one on the viewfinder only
// while the person has chosen it; it is never recorded.
//
// The tables are two files of luts-from-aces 1.0.0 (the maintainer's decision of 2026-12-24), the
// project's library of tables made from ACES 2.0 with OpenColorIO:
// https://github.com/Photivra/luts-from-aces/releases/tag/v1.0.0
// - aces-2.1/apple-log/apple-log_to_srgb_aces2-sdr-100nit-rec709_65.cube
// - aces-2.1/apple-log-2/apple-log-2_to_srgb_aces2-sdr-100nit-rec709_65.cube
// They aren't an official ACES product. Their licenses are in THIRD_PARTY.md and on Notices and
// Trademarks. scripts/build_log_preview_tables.py checks the release's checksums and packs them.

/// Photivra Nope Camera's Normal Contrast tables, one for each log curve: the ACES 2.0 view "SDR 100
/// nits (Rec.709)", for an sRGB screen.
///
/// Why these files, of the library's:
///
/// - **For an sRGB screen,** because the viewfinder draws sRGB. The view's colors are the same as in
///   the library's Rec. 709 file, whose values are meant for a television's curve (ITU-R BT.1886)
///   and which is less exact, on dark grays most of all.
/// - **65 points,** the library's largest. Its measured error on ordinary colors and grays
///   is about a third of the 33-point file's.
///
/// A table is an approximation between its points. The library measured these two, looked up as the
/// viewfinder does (tetrahedral), against the exact ACES view, in steps of 10-bit video: grays are
/// within 0.5, 99 in 100 ordinary colors within 2.4, and 99 in 100 fully saturated ones within 12.2.
/// Four such steps are one step of an 8-bit picture.
enum NormalContrastConfig {
    /// The tables' size along each axis.
    static let size = 65

    /// The table for a log format, read the first time it is asked for. It is `nil` only if the app's
    /// own file were missing or damaged, which the unit tests show it isn't.
    ///
    /// - Parameter curve: The log format.
    /// - Returns: The table.
    static func table(for curve: VideoFormat.LogCurve) -> ColorLookupTable? {
        switch curve {
        case .appleLog: appleLog
        case .appleLog2: appleLog2
        }
    }

    /// The table for Apple Log.
    private static let appleLog = PreviewTableFile.table(named: "AppleLog", size: size)

    /// The table for Apple Log 2.
    private static let appleLog2 = PreviewTableFile.table(named: "AppleLog2", size: size)
}
