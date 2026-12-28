import Foundation
import NopeCore

// The words and places of the frame guide (issue #22; docs/design/release-1.3.md, section 4a). What
// draws it is `FrameGuideLayer`; where it goes is worked out by the package (`FrameGuideGeometry`).
// App logic under the coverage gate (App/NopeUI/Logic/).

/// The words of Frame Guides.
enum FrameGuideText {
    /// The two numbers of a guide's ratio, such as 2.39 and 1, as people write it.
    ///
    /// - Parameter guide: The guide.
    /// - Returns: The width and the height, or `nil` for no guide.
    static func ratioParts(of guide: VideoSettings.FrameGuide) -> (width: Double, height: Double)? {
        switch guide {
        case .off: nil
        case .scope: (2.39, 1)
        case .scope235: (2.35, 1)
        case .twoToOne: (2, 1)
        case .flat: (1.85, 1)
        case .widescreen: (16, 9)
        case .fourByThree: (4, 3)
        case .square: (1, 1)
        case .portrait: (4, 5)
        case .vertical: (9, 16)
        }
    }

    /// A guide's name in the list of choices.
    ///
    /// - Parameters:
    ///   - guide: The guide.
    ///   - locale: The locale its numbers are written for.
    /// - Returns: "Off", or the ratio, such as "2.39:1".
    static func name(of guide: VideoSettings.FrameGuide, locale: Locale = .current) -> String {
        guard let parts = ratioParts(of: guide) else {
            return String(localized: "Frame Guides: Off", defaultValue: "Off", bundle: .module, comment: "Choice of Frame Guides on the Video page in Settings and in Manual Tools: no guide is drawn on the picture (issue #22).")
        }
        let style = FloatingPointFormatStyle<Double>.number.precision(.fractionLength(0...2)).locale(locale)
        let (width, height) = (parts.width.formatted(style), parts.height.formatted(style))
        return String(localized: "Frame guide ratio: %1$@, %2$@", defaultValue: "\(width):\(height)", bundle: .module, comment: "The shape of a frame guide, its width and its height, such as 2.39:1 or 16:9 (issue #22). The numbers are written by the system.")
    }

    /// The guide on the format line and on its pill, such as "Guide 2.39:1" (string VT57).
    ///
    /// - Parameters:
    ///   - guide: The guide.
    ///   - locale: The locale its numbers are written for.
    /// - Returns: The words, or `nil` for no guide.
    static func lineValue(_ guide: VideoSettings.FrameGuide, locale: Locale = .current) -> String? {
        guard guide != .off else { return nil }
        return String(localized: "Guide \(name(of: guide, locale: locale))", bundle: .module, comment: "On the camera's video format line, and on its pill, while a frame guide is drawn on the picture (issue #22, string VT57). The value is the guide's shape, such as 2.39:1. A guide is thin lines on the screen that show another picture shape; it is never recorded. Keep it short.")
    }

    /// What Safe Area shows. Its 90% is the app's `ViewfinderConfig.safeAreaShare`; a test holds the two
    /// together.
    static var safeAreaExplanation: String {
        String(localized: "Draws a box at 90% of the picture's width and height, or of the frame guide's while one is on.", bundle: .module, comment: "Explains the Safe Area switch on the Video page in Settings: a thin line on the camera's picture, for keeping titles and faces clear of the edges. It is never recorded. A frame guide is the choice in Frame Guides, the row above.")
    }
}

extension GuideRectangle {
    /// The rectangle in points.
    ///
    /// - Parameter size: The size its area is drawn at.
    /// - Returns: The frame in that area.
    func frame(in size: CGSize) -> CGRect {
        CGRect(x: x * size.width, y: y * size.height, width: width * size.width, height: height * size.height)
    }
}

extension CGSize {
    /// The width divided by the height, or 0 for a size without height, as before the first layout.
    var aspectRatio: Double {
        height > 0 ? width / height : 0
    }
}
