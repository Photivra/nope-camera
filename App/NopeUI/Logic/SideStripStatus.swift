import CoreGraphics

/// The height the system's clock takes at the top of a side strip, kept while the clock is hidden, so that
/// the shutter stays where it is when the controls or the clock come back.
///
/// iOS lists the clock's area only while the status bar is shown. A report without it is therefore never a
/// measurement: the last measured height stays, or before one, the display's own default. At a start in
/// clean view the bar may be hidden before the first report or after it. With the closed iPhone Duo's
/// height as the only default, the open one held like a book started with its shutter 25 points too low
/// (iOS 27.2 Simulator, 2026-12-31).
struct SideStripStatus: Equatable {
    /// What one report of iOS says about the clock.
    struct Report: Equatable {
        /// The lower edge of the clock's area, in points, or `nil` while iOS lists none.
        let clockBottom: CGFloat?

        /// Whether the screen is an iPhone Duo's inner display, held like a book: wider than tall, and
        /// taller than an iPhone held sideways.
        let isOpenBook: Bool

        /// Reads the areas the system keeps for itself.
        ///
        /// - Parameters:
        ///   - regions: The areas, in the whole screen's coordinates.
        ///   - size: The whole screen's size, in points.
        init(regions: [CGRect], size: CGSize) {
            clockBottom = CameraLayout.sideStripClockBottom(regions: regions, width: size.width)
            isOpenBook = size.width > size.height && size.height >= 500
        }

        /// The clock's height while none was measured: 124 points on the open iPhone Duo held like a book,
        /// 174 on the closed one (both read in the iOS 27.2 Simulator).
        var defaultBottom: CGFloat { isOpenBook ? 124 : CameraLayout.sideStripDefaultClockBottom }
    }

    /// The height, in points, with the 8 points under the clock.
    private(set) var height = CameraLayout.sideStripDefaultClockBottom + NopeSpace.xs

    /// The display the height was measured on (``Report/isOpenBook``), or `nil` before the first measurement.
    private var measuredOnOpenBook: Bool?

    /// Creates the status with the closed iPhone Duo's height, before iOS reports anything.
    init() {}

    /// Takes a report.
    ///
    /// - Parameters:
    ///   - report: The report.
    ///   - showsControls: Whether the controls are shown. While they are hidden iOS may shorten the clock's
    ///     area before it leaves it out, so a height measured with them stays.
    mutating func update(_ report: Report, showsControls: Bool) {
        let isMeasuredHere = measuredOnOpenBook == report.isOpenBook
        if let bottom = report.clockBottom {
            guard showsControls || !isMeasuredHere else { return }
            height = bottom + NopeSpace.xs
            measuredOnOpenBook = report.isOpenBook
        } else if !isMeasuredHere {
            height = report.defaultBottom + NopeSpace.xs
            measuredOnOpenBook = nil
        }
    }
}
