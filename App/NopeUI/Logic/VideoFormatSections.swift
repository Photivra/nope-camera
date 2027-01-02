import Foundation
import NopeCore

// How Settings › Video › Format lists the formats: one group for each picture, with a row for each
// codec the lens records it in (the maintainer's decision of 2026-12-28 to offer every ProRes codec
// the device has). App logic under the coverage gate (App/NopeUI/Logic/).

/// One group of the list of formats: a picture, and the formats that hold it, in the package's order.
struct VideoFormatSection: Equatable, Identifiable {
    /// What the picture is: the group's heading.
    let picture: VideoFormat.Picture

    /// The formats, from the codec that keeps the most to the one that keeps the least.
    let choices: [VideoChoices.FormatChoice]

    /// The picture, which no two groups share.
    var id: VideoFormat.Picture { picture }

    /// Creates a group.
    ///
    /// - Parameters:
    ///   - picture: See ``picture``.
    ///   - choices: See ``choices``.
    init(picture: VideoFormat.Picture, choices: [VideoChoices.FormatChoice]) {
        self.picture = picture
        self.choices = choices
    }
}

/// The groups of the list of formats, and what a row says about its files' size.
enum VideoFormatSections {
    /// The seconds in a minute, the time a row's size is given for.
    static let secondsPerMinute = 60.0

    /// Groups the formats a lens offers by their picture, the least processed first. A picture the
    /// lens has no format for has no group.
    ///
    /// - Parameter formats: The formats (`VideoChoices/formats`).
    /// - Returns: The groups.
    static func sections(of formats: [VideoChoices.FormatChoice]) -> [VideoFormatSection] {
        VideoFormat.Picture.allCases.compactMap { picture in
            let choices = formats.filter { $0.format.picture == picture }
            return choices.isEmpty ? nil : VideoFormatSection(picture: picture, choices: choices)
        }
    }

    /// About how many bytes a minute of a format takes, with the person's other choices.
    ///
    /// - Parameter choice: The format.
    /// - Returns: The bytes, or `nil` where nothing says (`VideoChoices/FormatChoice/estimatedBytesPerSecond`).
    static func bytesPerMinute(of choice: VideoChoices.FormatChoice) -> Int64? {
        choice.estimatedBytesPerSecond.map { Int64(($0 * secondsPerMinute).rounded()) }
    }
}
