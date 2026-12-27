import Foundation

// Whether the watch's last-result chip shows its words whole (issue #316): the decision behind
// the chip's accessibility value in Debug builds, which the watch UI tests read. The watch app
// measures the widths (`ChipWords` in App/NopeWatch/RemoteShutterView.swift); this file decides
// from them. Like DesignTokens.swift, it is compiled into the NopeUI framework and into the watch
// app, and it imports only Foundation. It is app logic under the coverage gate
// (App/NopeUI/Logic/).

/// The width a chip's drawn words take, and the options the chip chose from when it was measured.
///
/// The chip draws the first option that fits on one line, or the last one cut short when none
/// does, so this width is the drawn option's own width, or the width the chip was given.
struct ChipSpace: Equatable {
    /// The words the chip chose from, most preferred first.
    let options: [String]

    /// The width of the drawn words, in points.
    let width: Double

    /// A measured width.
    ///
    /// - Parameters:
    ///   - options: The words the chip chose from, most preferred first.
    ///   - width: The width of the drawn words, in points.
    init(options: [String], width: Double) {
        self.options = options
        self.width = width
    }
}

/// Whether a chip's words are whole, cut short, or not measured yet. The raw value is the chip's
/// accessibility value in Debug builds of the watch app, which the watch UI tests read.
enum ChipFit: String {
    /// Every width is measured, and some option fits the width the words take.
    case whole

    /// A width isn't measured yet, or was measured for other words.
    case measuring

    /// No option fits: the last is drawn cut short.
    case cut

    /// The slack, in points, within which an option still fits: measured widths can differ by a
    /// rounding of half a point.
    static let tolerance = 0.5

    /// The fit of a chip's words, from its measured widths.
    ///
    /// It is measuring until each option's needed width and the width the drawn words take are
    /// measured for these options; then whole when some option needs no more than
    /// ``tolerance`` beyond the width taken (the option drawn), and cut when none does.
    ///
    /// - Parameters:
    ///   - options: The words the chip chooses from, most preferred first.
    ///   - needed: The width each option's words need on one line, in points, by their words.
    ///   - given: The width the drawn words take, and the options it was measured for; nil
    ///     before it is measured.
    init(options: [String], needed: [String: Double], given: ChipSpace?) {
        let widths = options.compactMap { needed[$0] }
        guard let given, given.options == options, widths.count == options.count else {
            self = .measuring
            return
        }
        self = widths.contains { $0 <= given.width + Self.tolerance } ? .whole : .cut
    }
}
