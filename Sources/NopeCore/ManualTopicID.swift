import Foundation

/// The identifier of a topic of the user manual, Help in the app (`docs/design/manual-1.1.md`,
/// section 8.2): the topic file's name in `manual/en-US/`, such as `shoot-raw`.
///
/// It is coded as a plain string, as the manual's file writes it (`RawRepresentable`'s `Codable`).
/// It is also the topic's address on the site (`/help/shoot-raw/`), so an identifier that has
/// shipped never changes (`manual/released-ids.txt`).
///
/// ```swift
/// let id: ManualTopicID = "fast-shutter"
/// manual.topic(id)?.title  // "Fast Shutter"
/// ```
public struct ManualTopicID: RawRepresentable, Hashable, Comparable, Codable, Sendable, ExpressibleByStringLiteral,
    CustomStringConvertible
{
    /// The identifier, lowercase words with hyphens.
    public let rawValue: String

    /// Creates an identifier.
    ///
    /// - Parameter rawValue: The identifier, such as `shoot-raw`.
    public init(rawValue: String) {
        self.rawValue = rawValue
    }

    /// Creates an identifier from a literal.
    ///
    /// - Parameter value: The identifier, such as `"shoot-raw"`.
    public init(stringLiteral value: String) {
        self.init(rawValue: value)
    }

    /// Orders identifiers by their raw value.
    ///
    /// - Parameters:
    ///   - lhs: An identifier.
    ///   - rhs: Another identifier.
    public static func < (lhs: ManualTopicID, rhs: ManualTopicID) -> Bool {
        lhs.rawValue < rhs.rawValue
    }

    /// The identifier itself.
    public var description: String { rawValue }
}

/// A screen that is neither a Settings page nor a sheet but can open a Help topic: the `screen`
/// namespace of the manual's identifiers (`docs/design/manual-1.1.md`, section 20.4; the
/// namespaces are listed in `docs/TESTING.md`, "The manual").
///
/// A topic names the screens its "?" or Learn More serves in its header (`screens:
/// screen.comparison`). This is a fixed list: `scripts/manual_tool.py` reads its cases from this
/// file, so a topic can't name a screen that isn't here, and `ManualCoverageTests` fails when a
/// case is claimed by no topic. A screen that a later group adds is added here with that screen.
public enum HelpScreen: String, CaseIterable, Sendable {
    /// The Every Tag page of What's in This Photo.
    case everyTag = "screen.everyTag"

    /// The comparison view of Compare.
    case comparison = "screen.comparison"

    /// The camera-access screens: access not asked yet, and declined.
    case cameraAccess = "screen.cameraAccess"

    /// The explanation a warning chip opens.
    case warning = "screen.warning"

    /// The step of Share… with the two options, while When Sharing is Ask Each Time (issue #132).
    case shareStep = "screen.shareStep"

    /// The summary of Share…'s copy without optional details (issue #132).
    case shareSummary = "screen.shareSummary"

    /// The notice in Settings while the Lock Screen camera hasn't received a change (issue #134).
    case lockScreenNotice = "screen.lockScreenNotice"

    /// The last page of Quick Start, More in Help, whose Open Help button opens Help's home page,
    /// not a topic (issue #237).
    case guideLastPage = "screen.guideLastPage"

    /// Whether the screen's link opens Help's home page rather than a topic, so no topic claims
    /// it.
    public var opensHelpHome: Bool {
        self == .guideLastPage
    }
}
