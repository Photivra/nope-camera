import Foundation

/// The identifier of a topic of the user manual, Help in the app (`docs/design/manual-1.1.md`,
/// section 8.2): the topic file's name in `manual/en-US/`, such as `shoot-raw`.
///
/// Stability: stable since 1.2.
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
