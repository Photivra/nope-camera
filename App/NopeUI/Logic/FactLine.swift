import Foundation

/// Separate facts on one line, such as "Apple Log · ProRes 422 HQ · 4K · 30 fps" or "2 of 5 · 1× · 2:41 PM".
/// Where the line wraps, the dot stays at the end of the line with the fact before it: the space
/// before it doesn't break.
enum FactLine {
    /// What is between two facts: a no-break space, the dot and a space.
    static let separator = "\u{00A0}· "

    /// Facts on one line.
    ///
    /// - Parameter facts: The facts, in order.
    /// - Returns: The line.
    static func joined(_ facts: [String]) -> String {
        facts.joined(separator: separator)
    }

    /// A line whose dots have ordinary spaces, such as a translated name, with each dot kept beside
    /// the fact before it.
    ///
    /// - Parameter line: The line.
    /// - Returns: The line with no-break spaces before its dots.
    static func keepingDots(_ line: String) -> String {
        line.replacing(" · ", with: separator)
    }
}
